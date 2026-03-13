# SecureDeviceChat - Device-to-Device Secure Chat Application

## 1. Project Overview

- **Project Name**: SecureDeviceChat
- **Bundle Identifier**: com.securechat.devicemessenger
- **Core Functionality**: A secure peer-to-peer chat application for macOS where devices authenticate each other using certificates and fingerprints. Devices register with a server, discover other devices, and communicate via mutually authenticated encrypted connections.
- **Target Users**: Security-conscious users who need to communicate securely between their devices
- **macOS Version Support**: macOS 12.0 (Monterey) and later

---

## 2. UI/UX Specification

### Window Structure

1. **MainWindow** - Primary application window
   - Navigation: NSSplitViewController with sidebar + content
   - Left sidebar: Device list (discovered + trusted)
   - Right content: Chat view or device details

2. **OnboardingWindow** - First-time setup window
   - Appears when no local certificate exists
   - Steps: Generate identity → Register with server → Get device list

### Visual Design

**Color Palette**
- Primary: #007AFF (macOS Blue)
- Secondary: #5856D6 (Purple)
- Accent: #34C759 (Green - trusted devices)
- Warning: #FF9500 (Orange - untrusted)
- Danger: #FF3B30 (Red - errors)
- Background: System background (adapts to dark/light mode)
- Surface: #FFFFFF / #1C1C1E (light/dark)
- Text Primary: #000000 / #FFFFFF
- Text Secondary: #8E8E93

**Typography**
- Headings: SF Pro Display, 20pt semibold
- Subheadings: SF Pro Text, 15pt medium
- Body: SF Pro Text, 13pt regular
- Caption: SF Pro Text, 11pt regular
- Monospace (fingerprints): SF Mono, 11pt

**Spacing System** (8pt grid)
- XS: 4pt
- S: 8pt
- M: 16pt
- L: 24pt
- XL: 32pt
- Window margins: 24pt
- List item padding: 12pt vertical, 16pt horizontal

### Views & Components

**Sidebar (DeviceListView)**
- Section: "My Device" - shows current device info
- Section: "Trusted Devices" - green indicator, connected devices
- Section: "Available Devices" - blue indicator, discovered but not trusted
- Each device row shows: name, fingerprint preview (8 chars), status indicator

**ChatView**
- Message bubbles: rounded rectangles (12pt radius)
- Sent messages: blue (#007AFF) right-aligned
- Received messages: gray left-aligned
- Timestamp below each message
- Input field at bottom with send button

**DeviceDetailView**
- Full fingerprint display (64 chars, monospace, wrapped)
- Certificate info (issuer, expiry)
- Trust/Remove buttons
- Connection status

**OnboardingView**
- Step indicator at top
- Progress cards for each step
- Action buttons: Generate, Register, Continue

---

## 3. Functionality Specification

### Core Features

**P0 - Critical**
1. **Certificate Management**
   - Generate X.509 certificate with EC key (P-256) using Security framework
   - Store certificate and private key in Keychain
   - Device fingerprint: SHA-256 hash of certificate

2. **Device Registration**
   - POST /api/devices/register - send certificate + fingerprint to server
   - Server stores device with fingerprint, name, timestamp
   - GET /api/devices - fetch all registered devices

3. **Device Discovery**
   - Poll server for new devices every 30 seconds
   - Filter out own device
   - Show devices sorted by last seen

4. **Device Trust Management**
   - User manually trusts a device
   - Trust stored locally (UserDefaults)
   - Trusted devices can initiate connections

5. **Secure Messaging**
   - Mutual TLS (mTLS) between devices
   - Each device presents its certificate
   - Both must verify each other's certificate
   - Messages encrypted in transit

**P1 - Important**
6. **Connection Management**
   - Keepalive every 30 seconds
   - Auto-reconnect on disconnect
   - Connection status indicator

7. **Local Storage**
   - Trusted device list in UserDefaults
   - Chat history in SQLite (optional, not MVP)

### User Interactions and Flows

**First Launch Flow**
1. App detects no local certificate
2. Show onboarding window
3. Generate certificate → shows fingerprint
4. Click "Register" → POST to server
5. Success → fetch device list
6. Navigate to main chat view

**Adding Trusted Device Flow**
1. See device in "Available Devices" list
2. Click device → show detail view
3. Click "Trust Device"
4. Device added to "Trusted Devices"
5. Can now send messages

**Sending Message Flow**
1. Select trusted device from sidebar
2. Type message in input field
3. Click Send or press Enter
4. Message encrypted and sent via mTLS
5. Message appears in chat with "sent" indicator

### Architecture Pattern

**MVVM (Model-View-ViewModel)**
- Models: Device, Message, Certificate, TrustedDevice
- ViewModels: DeviceListViewModel, ChatViewModel, OnboardingViewModel
- Views: SwiftUI views
- Services: CertificateService, NetworkService, KeychainService, MessagingService

### Data Models

```swift
struct Device {
    let id: String           // UUID
    let fingerprint: String // SHA-256 of certificate
    let name: String        // Device name
    let certificate: Data   // DER encoded certificate
    let registeredAt: Date
    let lastSeen: Date
}

struct Message {
    let id: UUID
    let senderFingerprint: String
    let receiverFingerprint: String
    let content: String
    let timestamp: Date
    let status: MessageStatus // sending, sent, delivered, failed
}

enum MessageStatus {
    case sending, sent, delivered, failed
}
```

### Error Handling

- Network errors: Show alert with retry option
- Certificate errors: Show error, option to regenerate
- Connection errors: Auto-retry 3 times, then show offline status
- Trust errors: Show warning about untrusted device

---

## 4. Technical Specification

### Dependencies (Swift Package Manager)

1. **SQLite.swift** (0.14.1) - Local storage for messages
   - https://github.com/stephencelis/SQLite.swift

2. **Starscream** (4.0.6) - WebSocket for real-time messaging
   - https://github.com/daltoniam/Starscream

### Frameworks Used

- **Security.framework** - Certificate generation, Keychain access
- **CryptoKit** - SHA-256 fingerprinting
- **Network.framework** - NWConnection for TLS
- **SwiftUI** - User interface
- **Combine** - Reactive programming

### Server API Specification

**Base URL**: Configurable (default: https://localhost:8080)

**Endpoints**:
- `POST /api/devices/register` - Register device
  - Body: `{ "fingerprint": "...", "name": "...", "certificate": "base64..." }`
  - Response: `{ "id": "...", "success": true }`

- `GET /api/devices` - List all devices
  - Response: `{ "devices": [{ "id": "...", "fingerprint": "...", "name": "...", "lastSeen": "..." }] }`

- `GET /api/devices/{id}/certificate` - Get device certificate
  - Response: `{ "certificate": "base64..." }`

- `WebSocket /ws/connect/{deviceId}` - Real-time messaging (future)

### Asset Requirements

- App Icon: Shield with chat bubble (1024x1024)
- SF Symbols used:
  - checkmark.shield.fill (trusted)
  - shield.fill (device)
  - message.fill (chat)
  - arrow.clockwise (refresh)
  - plus.circle (add)

### Security Considerations

1. Private keys stored in macOS Keychain
2. Certificate pinning for server communication
3. mTLS for device-to-device communication
4. No plaintext password storage
5. Certificate expiry monitoring

---

## 5. File Structure

```
SecureDeviceChat/
├── App/
│   ├── SecureDeviceChatApp.swift
│   └── AppDelegate.swift
├── Models/
│   ├── Device.swift
│   ├── Message.swift
│   └── Certificate.swift
├── ViewModels/
│   ├── DeviceListViewModel.swift
│   ├── ChatViewModel.swift
│   └── OnboardingViewModel.swift
├── Views/
│   ├── MainView.swift
│   ├── SidebarView.swift
│   ├── ChatView.swift
│   ├── DeviceDetailView.swift
│   ├── OnboardingView.swift
│   └── Components/
│       ├── DeviceRowView.swift
│       ├── MessageBubbleView.swift
│       └── FingerprintView.swift
├── Services/
│   ├── CertificateService.swift
│   ├── KeychainService.swift
│   ├── NetworkService.swift
│   ├── DeviceDiscoveryService.swift
│   └── MessagingService.swift
├── Utilities/
│   ├── Constants.swift
│   └── Extensions.swift
├── Resources/
│   └── Assets.xcassets
└── Info.plist
```
