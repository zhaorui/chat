package main

import (
	"log"
	"net/http"
	"os"
	"os/signal"
	"syscall"

	"github.com/gorilla/mux"
)

const (
	defaultPort = "8080"
)

// Server represents the main server
type Server struct {
	store   *DeviceStore
	webSwitch *WebSwitch
}

func NewServer() *Server {
	store := NewDeviceStore()
	server := &Server{
		store: store,
	}
	server.webSwitch = NewWebSwitch(server)
	return server
}

func main() {
	// Get port from environment or use default
	port := getEnv("PORT", defaultPort)

	server := NewServer()
	router := server.setupRouter()

	// Start server
	log.Printf("Starting SecureDeviceChat server on port %s", port)
	log.Printf("Health check: http://localhost:%s/api/health", port)

	// Graceful shutdown
	go func() {
		if err := http.ListenAndServe(":"+port, router); err != nil {
			log.Fatalf("Server error: %v", err)
		}
	}()

	// Wait for interrupt signal
	quit := make(chan os.Signal, 1)
	signal.Notify(quit, syscall.SIGINT, syscall.SIGTERM)
	<-quit

	log.Println("Shutting down server...")
}

func (s *Server) setupRouter() *mux.Router {
	router := mux.NewRouter()

	// API routes
	api := router.PathPrefix("/api").Subrouter()
	api.HandleFunc("/health", s.HealthCheck).Methods("GET")
	api.HandleFunc("/devices/register", s.RegisterDevice).Methods("POST", "OPTIONS")
	api.HandleFunc("/devices", s.GetDevices).Methods("GET", "OPTIONS")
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
