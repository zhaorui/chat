# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

SecureDeviceChat is a secure peer-to-peer chat application for macOS (and Windows) where devices authenticate each other using X.509 certificates. Devices register with a Go server, discover each other, and communicate via WebSocket connections.

## Architecture

### Client (macOS)
- **Pattern**: MVVM with SwiftUI
- **Framework**: SwiftUI + Combine for reactive UI
- **Services**:
  - `CertificateService` - X.509 certificate generation using Security framework
  - `KeychainService` - Private key storage in macOS Keychain
  - `NetworkService` - REST API calls to server
  - `DeviceDiscoveryService` - Polls server every 30s for device list
  - `MessagingService` - WebSocket-based real-time messaging via Starscream

### Server (Go)
- **Pattern**: REST API with WebSocket hub
- **Framework**: gorilla/mux for routing, gorilla/websocket for WebSocket
- **Endpoints**:
  - `POST /api/devices/register` - Register device with certificate
  - `GET /api/devices` - List all registered devices
  - `GET /api/devices/{id}/certificate` - Get device certificate
  - `WebSocket /ws/connect/{deviceId}` - Real-time messaging relay
- **Storage**: JSON file (`device_store.json`)

## Commands

### macOS Client
```bash
# Generate Xcode project (if needed)
xcodegen generate

# Build
xcodebuild -project SecureDeviceChat.xcodeproj -scheme SecureDeviceChat -configuration Debug build

# Or build with xcodebuild (release)
xcodebuild -project SecureDeviceChat.xcodeproj -scheme SecureDeviceChat -configuration Release build
```

### Go Server
```bash
# Start server (default port 8080)
cd server && go run main.go

# Or run compiled binary
./server

# CLI commands
./server -list           # List all registered devices
./server -online         # List online devices
./server -info <id>      # Show device details
./server -port <port>    # Custom port
```

### Windows Client
```bash
# Build with .NET
cd SecureDeviceChatWindows && dotnet build

# Run
dotnet run --project SecureDeviceChatWindows
```

## Key Files

- `SecureDeviceChat/Services/DeviceDiscoveryService.swift` - Device polling and registration
- `SecureDeviceChat/Services/MessagingService.swift` - WebSocket connection management
- `SecureDeviceChat/Services/CertificateService.swift` - X.509 certificate handling
- `server/main.go` - Server entry point and routing setup
- `server/websocket.go` - WebSocket hub for message relay

## Configuration

- Server URL defaults to `http://localhost:8080` (stored in UserDefaults as `serverURL`)
- Device ID stored in UserDefaults as `deviceId`
- Trusted devices stored in UserDefaults as JSON under `trustedDevices`
- Device store file: `server/device_store.json`
