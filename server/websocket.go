package main

import (
	"encoding/json"
	"log"
	"net/http"
	"sync"
	"time"

	"github.com/gorilla/mux"
	"github.com/gorilla/websocket"
)

// Client represents a WebSocket client
type Client struct {
	ID        string
	DeviceID  string
	Conn      *websocket.Conn
	Send      chan []byte
	Hub       *WebSocketHub
}

// WebSocketHub manages WebSocket connections
type WebSocketHub struct {
	clients         map[string]*Client
	fingerprintToID map[string]string  // Map fingerprint to device ID
	register        chan *Client
	unregister      chan *Client
	broadcast       chan []byte
	mutex           sync.RWMutex
}

func NewWebSocketHub() *WebSocketHub {
	return &WebSocketHub{
		clients:         make(map[string]*Client),
		fingerprintToID: make(map[string]string),
		register:        make(chan *Client),
		unregister:      make(chan *Client),
		broadcast:       make(chan []byte, 256),
	}
}

func (h *WebSocketHub) Run() {
	for {
		select {
		case client := <-h.register:
			h.mutex.Lock()
			oldClient, wasOverwritten := h.clients[client.DeviceID]
			h.clients[client.DeviceID] = client
			// Also store by fingerprint if available
			if client.ID != "" {
				h.fingerprintToID[client.ID] = client.DeviceID
			}
			h.mutex.Unlock()
			if wasOverwritten {
				log.Printf("Client connected (REPLACED): deviceID=%s, fingerprint=%s, oldFingerprint=%s", client.DeviceID, client.ID, oldClient.ID)
			} else {
				log.Printf("Client connected: deviceID=%s, fingerprint=%s", client.DeviceID, client.ID)
			}

		case client := <-h.unregister:
			h.mutex.Lock()
			if _, ok := h.clients[client.DeviceID]; ok {
				delete(h.clients, client.DeviceID)
				// Remove fingerprint mapping
				if client.ID != "" {
					delete(h.fingerprintToID, client.ID)
				}
				close(client.Send)
			}
			h.mutex.Unlock()
			log.Printf("Client disconnected: %s", client.DeviceID)

		case message := <-h.broadcast:
			h.mutex.RLock()
			for _, client := range h.clients {
				select {
				case client.Send <- message:
				default:
					close(client.Send)
					delete(h.clients, client.DeviceID)
				}
			}
			h.mutex.RUnlock()
		}
	}
}

func (h *WebSocketHub) GetClient(deviceID string) (*Client, bool) {
	h.mutex.RLock()
	defer h.mutex.RUnlock()
	client, exists := h.clients[deviceID]
	return client, exists
}

// GetClientByFingerprint looks up a client by their certificate fingerprint
func (h *WebSocketHub) GetClientByFingerprint(fingerprint string) (*Client, bool) {
	h.mutex.RLock()
	defer h.mutex.RUnlock()

	log.Printf("GetClientByFingerprint: looking for fingerprint=%s", fingerprint)
	log.Printf("GetClientByFingerprint: fingerprintToID map contents: %v", h.fingerprintToID)
	log.Printf("GetClientByFingerprint: clients map contents: %v", h.clients)

	// First try direct fingerprint lookup
	if deviceID, exists := h.fingerprintToID[fingerprint]; exists {
		log.Printf("GetClientByFingerprint: found deviceID=%s for fingerprint=%s", deviceID, fingerprint)
		if client, ok := h.clients[deviceID]; ok {
			log.Printf("GetClientByFingerprint: found client for deviceID=%s", deviceID)
			return client, true
		}
		log.Printf("GetClientByFingerprint: client not found for deviceID=%s", deviceID)
	}
	log.Printf("GetClientByFingerprint: fingerprint not found in map")
	return nil, false
}

func (h *WebSocketHub) GetOnlineClientIDs() []string {
	h.mutex.RLock()
	defer h.mutex.RUnlock()

	ids := make([]string, 0, len(h.clients))
	for id := range h.clients {
		ids = append(ids, id)
	}
	return ids
}

func (h *WebSwitch) ServeHTTP(w http.ResponseWriter, r *http.Request) {
	vars := mux.Vars(r)
	deviceID := vars["deviceId"]

	// Verify device exists and get fingerprint
	device, exists := h.server.store.Get(deviceID)
	if !exists {
		http.Error(w, "Device not found", http.StatusNotFound)
		return
	}

	upgrader := websocket.Upgrader{
		CheckOrigin: func(r *http.Request) bool { return true },
	}

	conn, err := upgrader.Upgrade(w, r, nil)
	if err != nil {
		log.Printf("WebSocket upgrade error: %v", err)
		return
	}

	client := &Client{
		ID:       device.Fingerprint,  // Store fingerprint for lookup
		DeviceID: deviceID,
		Conn:     conn,
		Send:     make(chan []byte, 256),
		Hub:      h.hub,
	}

	// Register client
	h.hub.register <- client
	log.Printf("Client connected with fingerprint: %s (deviceID: %s)", device.Fingerprint, deviceID)

	// Allow collection of memory garbage by starting goroutines
	go client.writePump()
	go client.readPump()
}

func (c *Client) readPump() {
	defer func() {
		c.Hub.unregister <- c
		c.Conn.Close()
	}()

	c.Conn.SetReadLimit(512 * 1024)
	c.Conn.SetReadDeadline(time.Now().Add(60 * time.Second))
	c.Conn.SetPongHandler(func(string) error {
		c.Conn.SetReadDeadline(time.Now().Add(60 * time.Second))
		return nil
	})

	for {
		_, message, err := c.Conn.ReadMessage()
		if err != nil {
			if websocket.IsUnexpectedCloseError(err, websocket.CloseGoingAway, websocket.CloseAbnormalClosure) {
				log.Printf("WebSocket error: %v", err)
			}
			break
		}

		var wsMsg WebSocketMessage
		if err := json.Unmarshal(message, &wsMsg); err != nil {
			continue
		}

		// Handle different message types
		switch wsMsg.Type {
		case "chat":
			c.handleChatMessage(wsMsg)
		case "ping":
			// Send pong only to the sender, not broadcast to everyone
			pongMsg, _ := json.Marshal(map[string]interface{}{
				"type": "pong",
			})
			c.Send <- pongMsg
		}
	}
}

func (c *Client) writePump() {
	ticker := time.NewTicker(54 * time.Second)
	defer func() {
		ticker.Stop()
		c.Conn.Close()
	}()

	for {
		select {
		case message, ok := <-c.Send:
			c.Conn.SetWriteDeadline(time.Now().Add(10 * time.Second))
			if !ok {
				c.Conn.WriteMessage(websocket.CloseMessage, []byte{})
				return
			}

			if err := c.Conn.WriteMessage(websocket.TextMessage, message); err != nil {
				return
			}

		case <-ticker.C:
			c.Conn.SetWriteDeadline(time.Now().Add(10 * time.Second))
			if err := c.Conn.WriteMessage(websocket.PingMessage, nil); err != nil {
				return
			}
		}
	}
}

func (c *Client) handleChatMessage(msg WebSocketMessage) {
	log.Printf("handleChatMessage: from=%s, to=%s", msg.From, msg.To)

	// Try to send directly to recipient by fingerprint
	recipient, exists := c.Hub.GetClientByFingerprint(msg.To)
	log.Printf("handleChatMessage: lookup result exists=%v, recipient=%v", exists, recipient)

	if exists && recipient != nil {
		msgData, _ := json.Marshal(map[string]interface{}{
			"type":      "chat",
			"from":      msg.From,
			"content":   msg.Content,
			"timestamp": time.Now().UnixMilli(),
		})
		recipient.Send <- msgData

		// Also send confirmation to sender
		confirmation, _ := json.Marshal(map[string]interface{}{
			"type":      "delivered",
			"to":        msg.To,
			"timestamp": time.Now().UnixMilli(),
		})
		c.Send <- confirmation
		log.Printf("Message sent from %s to %s", msg.From, msg.To)
	} else {
		// Recipient not connected, send error
		errorMsg, _ := json.Marshal(map[string]interface{}{
			"type":    "error",
			"message": "Recipient not connected",
			"to":      msg.To,
		})
		c.Send <- errorMsg
		log.Printf("Recipient not connected: %s", msg.To)
	}
}

// WebSwitch is the WebSocket handler
type WebSwitch struct {
	server *Server
	hub    *WebSocketHub
}

func NewWebSwitch(server *Server, hub *WebSocketHub) *WebSwitch {
	go hub.Run()

	return &WebSwitch{
		server: server,
		hub:    hub,
	}
}
