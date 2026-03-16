package main

import (
	"encoding/json"
	"net/http"
	"os"
	"time"

	"github.com/gorilla/mux"
)

// RegisterDevice handles POST /api/devices/register
func (s *Server) RegisterDevice(w http.ResponseWriter, r *http.Request) {
	var req DeviceRegistrationRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		respondWithError(w, http.StatusBadRequest, "Invalid request body")
		return
	}

	if req.Fingerprint == "" || req.Name == "" {
		respondWithError(w, http.StatusBadRequest, "Missing required fields")
		return
	}

	// Check if device with this fingerprint already exists
	if existing, exists := s.store.GetByFingerprint(req.Fingerprint); exists {
		respondWithJSON(w, http.StatusOK, DeviceRegistrationResponse{
			ID:      existing.ID,  // Return existing device ID
			Success: true,         // Return success since device is already registered
			Message: "Device already registered",
		})
		return
	}

	device := &Device{
		ID:           GenerateDeviceID(),
		Fingerprint:  req.Fingerprint,
		Name:         req.Name,
		Certificate:  req.Certificate,
		RegisteredAt: time.Now(),
		LastSeen:     time.Now(),
	}

	if err := s.store.Add(device); err != nil {
		respondWithError(w, http.StatusInternalServerError, "Failed to register device")
		return
	}

	respondWithJSON(w, http.StatusCreated, DeviceRegistrationResponse{
		ID:      device.ID,
		Success: true,
	})
}

// GetDevices handles GET /api/devices
func (s *Server) GetDevices(w http.ResponseWriter, r *http.Request) {
	devices := s.store.GetAll()
	respondWithJSON(w, http.StatusOK, DeviceListResponse{
		Devices: devices,
	})
}

// GetDeviceByFingerprint handles GET /api/devices/by-fingerprint/{fingerprint}
func (s *Server) GetDeviceByFingerprint(w http.ResponseWriter, r *http.Request) {
	vars := mux.Vars(r)
	fingerprint := vars["fingerprint"]

	device, exists := s.store.GetByFingerprint(fingerprint)
	if !exists {
		respondWithError(w, http.StatusNotFound, "Device not found")
		return
	}

	respondWithJSON(w, http.StatusOK, DeviceDTO{
		ID:          device.ID,
		Fingerprint: device.Fingerprint,
		Name:        device.Name,
		LastSeen:    device.LastSeen.Format(time.RFC3339),
	})
}

// DeleteDevice handles DELETE /api/devices/{id}
func (s *Server) DeleteDevice(w http.ResponseWriter, r *http.Request) {
	vars := mux.Vars(r)
	id := vars["id"]

	device, exists := s.store.Get(id)
	if !exists {
		respondWithError(w, http.StatusNotFound, "Device not found")
		return
	}

	// Notify device via WebSocket if connected and close connection
	if client, exists := s.hub.GetClient(id); exists {
		notification, _ := json.Marshal(map[string]interface{}{
			"type":    "device_deleted",
			"message": "Your device has been removed from the server",
		})
		client.Send <- notification

		// Close the WebSocket connection
		go func() {
			s.hub.unregister <- client
		}()
	}

	s.store.Remove(id)

	respondWithJSON(w, http.StatusOK, map[string]string{
		"message": "Device deleted",
		"id":      device.ID,
	})
}

// DeleteAllDevices handles DELETE /api/devices (clears all devices for testing)
func (s *Server) DeleteAllDevices(w http.ResponseWriter, r *http.Request) {
	s.store.ClearAll()

	respondWithJSON(w, http.StatusOK, map[string]string{
		"message": "All devices deleted",
	})
}

// GetDeviceCertificate handles GET /api/devices/{id}/certificate
func (s *Server) GetDeviceCertificate(w http.ResponseWriter, r *http.Request) {
	vars := mux.Vars(r)
	id := vars["id"]

	device, exists := s.store.Get(id)
	if !exists {
		respondWithError(w, http.StatusNotFound, "Device not found")
		return
	}

	if device.Certificate == "" {
		respondWithError(w, http.StatusNotFound, "Certificate not available")
		return
	}

	// Update last seen
	s.store.UpdateLastSeen(id)

	respondWithJSON(w, http.StatusOK, CertificateResponse{
		Certificate: device.Certificate,
	})
}

// HealthCheck handles GET /api/health
func (s *Server) HealthCheck(w http.ResponseWriter, r *http.Request) {
	respondWithJSON(w, http.StatusOK, HealthResponse{
		Status: "ok",
	})
}

// respondWithJSON writes a JSON response
func respondWithJSON(w http.ResponseWriter, status int, data interface{}) {
	w.Header().Set("Content-Type", "application/json")
	w.Header().Set("Access-Control-Allow-Origin", "*")
	w.Header().Set("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
	w.Header().Set("Access-Control-Allow-Headers", "Content-Type")
	w.WriteHeader(status)
	if data != nil {
		json.NewEncoder(w).Encode(data)
	}
}

// respondWithError writes an error response
func respondWithError(w http.ResponseWriter, status int, message string) {
	respondWithJSON(w, status, map[string]string{"error": message})
}

// Admin handlers

// adminIndexHandler serves the admin interface
func adminIndexHandler(w http.ResponseWriter, r *http.Request) {
	data, err := os.ReadFile("./admin/index.html")
	if err != nil {
		http.Error(w, "Admin interface not found", http.StatusNotFound)
		return
	}
	w.Header().Set("Content-Type", "text/html; charset=utf-8")
	w.Write(data)
}

// adminGetDevices returns all devices for admin (includes certificate and online status)
func (s *Server) adminGetDevices(w http.ResponseWriter, r *http.Request) {
	// Get online device IDs from WebSocket hub
	onlineIDs := s.hub.GetOnlineClientIDs()
	onlineSet := make(map[string]bool)
	for _, id := range onlineIDs {
		onlineSet[id] = true
	}

	devices := make([]Device, 0, len(s.store.devices))
	for _, d := range s.store.devices {
		devices = append(devices, *d)
	}

	// Convert to response with online status
	type DeviceWithOnline struct {
		ID          string `json:"id"`
		Fingerprint string `json:"fingerprint"`
		Name        string `json:"name"`
		RegisteredAt string `json:"registeredAt"`
		LastSeen    string `json:"lastSeen"`
		Online      bool   `json:"online"`
	}

	result := make([]DeviceWithOnline, 0, len(devices))
	for _, d := range devices {
		result = append(result, DeviceWithOnline{
			ID:          d.ID,
			Fingerprint: d.Fingerprint,
			Name:        d.Name,
			RegisteredAt: d.RegisteredAt.Format(time.RFC3339),
			LastSeen:    d.LastSeen.Format(time.RFC3339),
			Online:      onlineSet[d.ID],
		})
	}

	respondWithJSON(w, http.StatusOK, map[string]interface{}{
		"devices":      result,
		"onlineCount":  len(onlineIDs),
	})
}

// adminDeleteDevice handles DELETE /api/admin/devices/{id}
func (s *Server) adminDeleteDevice(w http.ResponseWriter, r *http.Request) {
	vars := mux.Vars(r)
	id := vars["id"]

	device, exists := s.store.Get(id)
	if !exists {
		respondWithError(w, http.StatusNotFound, "Device not found")
		return
	}

	// Notify device via WebSocket if connected and close connection
	if client, exists := s.hub.GetClient(id); exists {
		notification, _ := json.Marshal(map[string]interface{}{
			"type":    "device_deleted",
			"message": "Your device has been removed from the server",
		})
		client.Send <- notification

		// Close the WebSocket connection
		go func() {
			s.hub.unregister <- client
		}()
	}

	s.store.Remove(id)

	respondWithJSON(w, http.StatusOK, map[string]string{
		"message": "Device deleted",
		"name":    device.Name,
	})
}

// adminGetDeviceCertificate handles GET /api/admin/devices/{id}/certificate
func (s *Server) adminGetDeviceCertificate(w http.ResponseWriter, r *http.Request) {
	vars := mux.Vars(r)
	id := vars["id"]

	device, exists := s.store.Get(id)
	if !exists {
		respondWithError(w, http.StatusNotFound, "Device not found")
		return
	}

	respondWithJSON(w, http.StatusOK, map[string]interface{}{
		"id":          device.ID,
		"name":        device.Name,
		"fingerprint": device.Fingerprint,
		"certificate": device.Certificate,
		"registeredAt": device.RegisteredAt.Format(time.RFC3339),
		"lastSeen":    device.LastSeen.Format(time.RFC3339),
	})
}
