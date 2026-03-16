package main

import (
	"encoding/json"
	"fmt"
	"os"
	"time"
)

// listDevices prints all registered devices
func listDevices(store *DeviceStore) {
	devices := store.GetAll()

	if len(devices) == 0 {
		fmt.Println("No registered devices.")
		return
	}

	fmt.Printf("\n%-40s %-20s %-25s\n", "ID", "Name", "Last Seen")
	fmt.Println("----------------------------------------------------------------------------------------------------------------")
	for _, d := range devices {
		fmt.Printf("%-40s %-20s %-25s\n", d.ID, d.Name, d.LastSeen)
	}
	fmt.Printf("\nTotal: %d device(s)\n", len(devices))
}

// listOnlineDevices shows which devices are currently connected via WebSocket
func listOnlineDevices() {
	// Since hub is not accessible from outside, we'll show a message
	// In a full implementation, we'd need to expose the hub or use a different approach
	fmt.Println("Online devices:")
	fmt.Println("(This feature requires the server to be running with access to WebSocket hub)")
	fmt.Println("")
	fmt.Println("To check online status, either:")
	fmt.Println("1. Start the server and check /api/devices endpoint")
	fmt.Println("2. Use curl: curl http://localhost:8080/api/devices")
}

// showDeviceInfo shows detailed information about a specific device
func showDeviceInfo(store *DeviceStore, idOrFingerprint string) {
	// Try to find by ID first
	device, found := store.Get(idOrFingerprint)
	if !found {
		// Try by fingerprint
		device, found = store.GetByFingerprint(idOrFingerprint)
	}

	if !found {
		fmt.Printf("Device not found: %s\n", idOrFingerprint)
		os.Exit(1)
	}

	fmt.Println("")
	fmt.Println("══════════════════════════════════════════════════════════════")
	fmt.Println("                      Device Details")
	fmt.Println("══════════════════════════════════════════════════════════════")
	fmt.Printf("ID:           %s\n", device.ID)
	fmt.Printf("Name:         %s\n", device.Name)
	fmt.Printf("Fingerprint:  %s\n", device.Fingerprint)
	fmt.Printf("Registered:   %s\n", device.RegisteredAt.Format(time.RFC3339))
	fmt.Printf("Last Seen:    %s\n", device.LastSeen.Format(time.RFC3339))
	if device.Certificate != "" {
		fmt.Printf("Certificate:  [Available - %d bytes]\n", len(device.Certificate))
	} else {
		fmt.Printf("Certificate:  [Not available]\n")
	}
	fmt.Println("══════════════════════════════════════════════════════════════")
	fmt.Println("")
}

// saveStoreToFile saves the device store to a JSON file
func saveStoreToFile(store *DeviceStore, filename string) error {
	data, err := json.MarshalIndent(store.devices, "", "  ")
	if err != nil {
		return err
	}
	return os.WriteFile(filename, data, 0644)
}

// loadStoreFromFile loads the device store from a JSON file
func loadStoreFromFile(store *DeviceStore, filename string) error {
	data, err := os.ReadFile(filename)
	if err != nil {
		return err
	}

	var devices map[string]*Device
	if err := json.Unmarshal(data, &devices); err != nil {
		return err
	}

	store.devices = devices
	// Rebuild index
	store.devicesByFingerprint = make(map[string]*Device)
	for _, d := range devices {
		store.devicesByFingerprint[d.Fingerprint] = d
	}

	return nil
}
