package main

import (
	"flag"
	"fmt"
	"log"
	"net/http"
	"os"
	"os/signal"
	"syscall"
	"time"

	"github.com/gorilla/mux"
)

const (
	defaultPort = "8080"
	defaultStoreFile = "device_store.json"
)

// Server represents the main server
type Server struct {
	store     *DeviceStore
	webSwitch *WebSwitch
	hub       *WebSocketHub
}

func NewServer() *Server {
	store := NewDeviceStore()
	// Try to load existing devices
	if err := store.LoadFromFile(defaultStoreFile); err != nil {
		log.Printf("No existing device store found, starting fresh")
	}

	hub := NewWebSocketHub()
	server := &Server{
		store: store,
		hub:   hub,
	}
	server.webSwitch = NewWebSwitch(server, hub)

	// Save store periodically
	go server.periodicSave()

	return server
}

func (s *Server) periodicSave() {
	ticker := time.NewTicker(30 * time.Second)
	for range ticker.C {
		if err := s.store.SaveToFile(defaultStoreFile); err != nil {
			log.Printf("Failed to save device store: %v", err)
		}
	}
}

func (s *Server) setupRouter() *mux.Router {
	router := mux.NewRouter()

	// API routes
	api := router.PathPrefix("/api").Subrouter()
	api.HandleFunc("/health", s.HealthCheck).Methods("GET")
	api.HandleFunc("/devices/register", s.RegisterDevice).Methods("POST", "OPTIONS")
	api.HandleFunc("/devices", s.GetDevices).Methods("GET", "OPTIONS")
	api.HandleFunc("/devices/all", s.DeleteAllDevices).Methods("DELETE", "OPTIONS")
	api.HandleFunc("/devices/by-fingerprint/{fingerprint}", s.GetDeviceByFingerprint).Methods("GET", "OPTIONS")
	api.HandleFunc("/devices/{id}", s.DeleteDevice).Methods("DELETE", "OPTIONS")
	api.HandleFunc("/devices/{id}/certificate", s.GetDeviceCertificate).Methods("GET", "OPTIONS")

	// WebSocket route
	router.Handle("/ws/connect/{deviceId}", s.webSwitch)

	// CORS middleware
	router.Use(corsMiddleware)

	return router
}

func corsMiddleware(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Access-Control-Allow-Origin", "*")
		w.Header().Set("Access-Control-Allow-Methods", "GET, POST, PUT, DELETE, OPTIONS")
		w.Header().Set("Access-Control-Allow-Headers", "Content-Type, Authorization")

		if r.Method == "OPTIONS" {
			w.WriteHeader(http.StatusOK)
			return
		}

		next.ServeHTTP(w, r)
	})
}

func getEnv(key, defaultValue string) string {
	if value, exists := os.LookupEnv(key); exists {
		return value
	}
	return defaultValue
}

func main() {
	// Parse command line flags
	isServer := flag.Bool("server", false, "Start the server")
	listCmd := flag.Bool("list", false, "List all registered devices")
	onlineCmd := flag.Bool("online", false, "List online devices")
	infoCmd := flag.String("info", "", "Show device details by ID or fingerprint")
	port := flag.String("port", defaultPort, "Server port")
	flag.Parse()

	// Load store for CLI commands
	store := NewDeviceStore()
	store.LoadFromFile(defaultStoreFile)

	// Handle CLI commands
	if *listCmd {
		listDevices(store)
		return
	}

	if *onlineCmd {
		listOnlineDevices()
		return
	}

	if *infoCmd != "" {
		showDeviceInfo(store, *infoCmd)
		return
	}

	// Default: start server if no command or -server flag
	if *isServer || (len(os.Args) == 1) {
		startServer(port)
		return
	}

	// Show usage if no valid command
	fmt.Println("Usage:")
	fmt.Println("  server              Start the server (default)")
	fmt.Println("  server -server      Start the server explicitly")
	fmt.Println("  server -list        List all registered devices")
	fmt.Println("  server -online      List online devices")
	fmt.Println("  server -info <id>   Show device details")
	fmt.Println("  server -port <port> Set server port (default: 8080)")
}

func startServer(port *string) {
	server := NewServer()
	router := server.setupRouter()

	log.Printf("Starting SecureDeviceChat server on port %s", *port)
	log.Printf("Health check: http://localhost:%s/api/health", *port)

	// Save store on exit
	defer server.store.SaveToFile(defaultStoreFile)

	// Start server
	go func() {
		if err := http.ListenAndServe(":"+*port, router); err != nil {
			log.Fatalf("Server error: %v", err)
		}
	}()

	// Wait for interrupt signal
	quit := make(chan os.Signal, 1)
	signal.Notify(quit, syscall.SIGINT, syscall.SIGTERM)
	<-quit

	log.Println("Shutting down server...")
}
