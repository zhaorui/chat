package main

import (
	"encoding/json"
	"os"
	"time"

	"github.com/google/uuid"
)

// Device represents a registered device
type Device struct {
	ID           string    `json:"id"`
	Fingerprint  string    `json:"fingerprint"`
	Name         string    `json:"name"`
	Certificate  string    `json:"certificate,omitempty"`
	RegisteredAt time.Time `json:"registeredAt"`
	LastSeen     time.Time `json:"lastSeen"`
}

// DeviceRegistrationRequest is the request body for device registration
type DeviceRegistrationRequest struct {
	Fingerprint string `json:"fingerprint"`
	Name        string `json:"name"`
	Certificate string `json:"certificate"`
}

// DeviceRegistrationResponse is the response for device registration
type DeviceRegistrationResponse struct {
	ID      string `json:"id"`
	Success bool   `json:"success"`
	Message string `json:"message,omitempty"`
}

// DeviceListResponse is the response for listing devices
type DeviceListResponse struct {
	Devices []DeviceDTO `json:"devices"`
}

// DeviceDTO is the device data transfer object (without certificate)
type DeviceDTO struct {
	ID          string `json:"id"`
	Fingerprint string `json:"fingerprint"`
	Name        string `json:"name"`
	LastSeen    string `json:"lastSeen"`
}

// CertificateResponse is the response for certificate fetch
type CertificateResponse struct {
	Certificate string `json:"certificate"`
}

// HealthResponse is the response for health check
type HealthResponse struct {
	Status string `json:"status"`
}

// WebSocketMessage represents a message sent via WebSocket
type WebSocketMessage struct {
	Type      string `json:"type"`
	From      string `json:"from"`
	To        string `json:"to"`
	Content   string `json:"content"`
	Timestamp int64  `json:"timestamp"`
}

// DeviceStore is an in-memory store for devices
type DeviceStore struct {
	devices          map[string]*Device
	devicesByFingerprint map[string]*Device
}

func NewDeviceStore() *DeviceStore {
	return &DeviceStore{
		devices:              make(map[string]*Device),
		devicesByFingerprint: make(map[string]*Device),
	}
}

func (s *DeviceStore) Add(device *Device) error {
	if _, exists := s.devices[device.ID]; exists {
		return nil // Already exists
	}
	if _, exists := s.devicesByFingerprint[device.Fingerprint]; exists {
		return nil // Already registered with this fingerprint
	}

	s.devices[device.ID] = device
	s.devicesByFingerprint[device.Fingerprint] = device
	return nil
}

func (s *DeviceStore) Get(id string) (*Device, bool) {
	device, exists := s.devices[id]
	return device, exists
}

func (s *DeviceStore) GetByFingerprint(fingerprint string) (*Device, bool) {
	device, exists := s.devicesByFingerprint[fingerprint]
	return device, exists
}

func (s *DeviceStore) GetAll() []DeviceDTO {
	result := make([]DeviceDTO, 0, len(s.devices))
	for _, device := range s.devices {
		result = append(result, DeviceDTO{
			ID:          device.ID,
			Fingerprint: device.Fingerprint,
			Name:        device.Name,
			LastSeen:    device.LastSeen.Format(time.RFC3339),
		})
	}
	return result
}

func (s *DeviceStore) UpdateLastSeen(id string) {
	if device, exists := s.devices[id]; exists {
		device.LastSeen = time.Now()
	}
}

func (s *DeviceStore) Remove(id string) {
	if device, exists := s.devices[id]; exists {
		delete(s.devicesByFingerprint, device.Fingerprint)
		delete(s.devices, id)
	}
}

func (s *DeviceStore) ClearAll() {
	s.devices = make(map[string]*Device)
	s.devicesByFingerprint = make(map[string]*Device)
}

// SaveToFile saves the device store to a JSON file
func (s *DeviceStore) SaveToFile(filename string) error {
	data, err := json.MarshalIndent(s.devices, "", "  ")
	if err != nil {
		return err
	}
	return os.WriteFile(filename, data, 0644)
}

// LoadFromFile loads the device store from a JSON file
func (s *DeviceStore) LoadFromFile(filename string) error {
	data, err := os.ReadFile(filename)
	if err != nil {
		return err
	}

	var devices map[string]*Device
	if err := json.Unmarshal(data, &devices); err != nil {
		return err
	}

	s.devices = devices
	// Rebuild index
	s.devicesByFingerprint = make(map[string]*Device)
	for _, d := range devices {
		s.devicesByFingerprint[d.Fingerprint] = d
	}

	return nil
}

// GenerateDeviceID generates a new device ID
func GenerateDeviceID() string {
	return uuid.New().String()
}
