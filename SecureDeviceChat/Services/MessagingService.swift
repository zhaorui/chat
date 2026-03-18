import Foundation
import Starscream

class MessagingService: ObservableObject {
    static let shared = MessagingService()

    @Published var connectedPeers: Set<String> = []
    @Published var connectionStatus: [String: ConnectionStatus] = [:]
    @Published var isOnline: Bool = false  // Device's own online status
    @Published var receivedMessages: [Message] = []  // Store all received messages

    private var sockets: [String: Starscream.WebSocket] = [:]
    private var listeners: [String: (Message) -> Void] = [:]
    private var pendingMessages: [String: [Message]] = [:]
    private var selfSocket: Starscream.WebSocket?  // Socket for self (online status)

    private let queue = DispatchQueue(label: "com.securechat.messaging")

    private var serverURL: String {
        UserDefaults.standard.string(forKey: "serverURL") ?? "http://localhost:8080"
    }

    private var deviceId: String? {
        UserDefaults.standard.string(forKey: "deviceId")
    }

    private init() {}

    // MARK: - Connection Management

    /// Connect to server to show device as online (for self-status)
    func connectToServerAsSelf() {
        guard let deviceId = deviceId else {
            print("No device ID available for self-connection")
            return
        }

        // Already connected
        if selfSocket != nil && isOnline {
            return
        }

        let wsURL = serverURL.replacingOccurrences(of: "http://", with: "ws://")
        let urlString = "\(wsURL)/ws/connect/\(deviceId)"

        guard let url = URL(string: urlString) else {
            print("Invalid WebSocket URL: \(urlString)")
            return
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = 10

        let socket = Starscream.WebSocket(request: request)
        socket.delegate = self
        selfSocket = socket
        socket.connect()

        print("Connecting to server as self for online status...")
    }

    /// Disconnect from server (device goes offline)
    func disconnectFromServer() {
        selfSocket?.disconnect()
        selfSocket = nil
        isOnline = false
    }

    func connect(to device: Device, onMessage: @escaping (Message) -> Void) {
        // Store message handler
        listeners[device.fingerprint] = onMessage

        // Check if already connected
        if sockets[device.fingerprint] != nil {
            return
        }

        connectViaWebSocket(to: device)
    }

    private func connectViaWebSocket(to device: Device) {
        guard let deviceId = getDeviceId(for: device) else {
            print("Failed to get device ID for: \(device.name)")
            connectionStatus[device.fingerprint] = .error
            return
        }

        // Convert http to ws
        let wsURL = serverURL.replacingOccurrences(of: "http://", with: "ws://")
        let urlString = "\(wsURL)/ws/connect/\(deviceId)"

        guard let url = URL(string: urlString) else {
            print("Invalid WebSocket URL: \(urlString)")
            connectionStatus[device.fingerprint] = .error
            return
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = 10

        let socket = Starscream.WebSocket(request: request)
        socket.delegate = self

        connectionStatus[device.fingerprint] = .connecting
        sockets[device.fingerprint] = socket
        socket.connect()
    }

    private func getDeviceId(for device: Device) -> String? {
        // Use the device's id from the Device object
        // This is the correct device ID from the server
        return device.id.isEmpty ? nil : device.id
    }

    func disconnect(from device: Device) {
        sockets[device.fingerprint]?.disconnect()
        sockets.removeValue(forKey: device.fingerprint)

        listeners.removeValue(forKey: device.fingerprint)

        connectedPeers.remove(device.fingerprint)
        connectionStatus[device.fingerprint] = .disconnected
    }

    func disconnectAll() {
        for (_, socket) in sockets {
            socket.disconnect()
        }

        sockets.removeAll()
        listeners.removeAll()
        connectedPeers.removeAll()
        connectionStatus.removeAll()
    }

    // MARK: - Messaging

    func sendMessage(_ message: Message, to device: Device) async throws {
        guard connectionStatus[device.fingerprint] == .connected else {
            throw MessagingError.notConnected
        }

        // Send via WebSocket
        let wsMessage = WebSocketMessage(
            type: "chat",
            from: message.senderFingerprint,
            to: message.receiverFingerprint,
            content: message.content,
            timestamp: Int64(message.timestamp.timeIntervalSince1970 * 1000),
            message: nil
        )

        guard let jsonData = try? JSONEncoder().encode(wsMessage),
              let jsonString = String(data: jsonData, encoding: .utf8) else {
            throw MessagingError.sendFailed
        }

        if let socket = sockets[device.fingerprint] {
            socket.write(string: jsonString)
        } else {
            throw MessagingError.notConnected
        }
    }

    func sendEncryptedMessage(_ content: String, to device: Device) async throws -> Message {
        guard let currentFingerprint = CertificateService.shared.currentFingerprint else {
            throw MessagingError.noCertificate
        }

        let message = Message(
            senderFingerprint: currentFingerprint,
            receiverFingerprint: device.fingerprint,
            content: content,
            status: .sending
        )

        try await sendMessage(message, to: device)

        return Message(
            id: message.id,
            senderFingerprint: message.senderFingerprint,
            receiverFingerprint: message.receiverFingerprint,
            content: message.content,
            timestamp: message.timestamp,
            status: .sent
        )
    }

    // MARK: - Connection Status

    func isConnected(to device: Device) -> Bool {
        connectionStatus[device.fingerprint] == .connected
    }

    func getConnectionStatus(for fingerprint: String) -> ConnectionStatus {
        connectionStatus[fingerprint] ?? .disconnected
    }

    // MARK: - Message Handling

    /// Callback when device is deleted from server
    var onDeviceDeleted: (() -> Void)?

    private func handleIncomingMessage(_ text: String, from fingerprint: String) {
        guard let data = text.data(using: .utf8),
              let wsMsg = try? JSONDecoder().decode(WebSocketMessage.self, from: data) else {
            return
        }

        switch wsMsg.type {
        case "chat":
            guard let from = wsMsg.from,
                  let to = wsMsg.to,
                  let content = wsMsg.content,
                  let timestamp = wsMsg.timestamp else {
                return
            }
            let message = Message(
                senderFingerprint: from,
                receiverFingerprint: to,
                content: content,
                timestamp: Date(timeIntervalSince1970: TimeInterval(timestamp) / 1000),
                status: .delivered
            )

            if let handler = listeners[from] {
                DispatchQueue.main.async {
                    handler(message)
                }
            } else {
                // No specific handler, store message for later
                DispatchQueue.main.async { [weak self] in
                    self?.receivedMessages.append(message)
                    print("Message received and stored: from=\(from), content=\(message.content)")
                }
            }

        case "delivered":
            // Message was delivered, could update UI
            print("Message delivered to: \(wsMsg.to ?? "")")

        case "error":
            print("Error from server: \(wsMsg.content ?? "")")

        case "pong":
            // Ping response received
            print("Pong received")

        case "device_deleted":
            // Device was deleted from server
            print("Device deleted from server: \(wsMsg.message ?? "unknown")")
            DispatchQueue.main.async { [weak self] in
                self?.onDeviceDeleted?()
            }

        default:
            print("Unknown message type: \(wsMsg.type)")
        }
    }

    // MARK: - Self Socket Events (Online Status)

    private func handleSelfSocketEvent(_ event: WebSocketEvent) {
        switch event {
        case .connected(_):
            DispatchQueue.main.async { [weak self] in
                self?.isOnline = true
                print("Self WebSocket connected - device is online")
            }

        case .disconnected(let reason, let code):
            DispatchQueue.main.async { [weak self] in
                self?.isOnline = false
                print("Self WebSocket disconnected: \(reason) (\(code))")
            }

        case .text(let text):
            // Extract sender fingerprint from the message
            if let data = text.data(using: .utf8),
               let wsMsg = try? JSONDecoder().decode(WebSocketMessage.self, from: data),
               let fromFingerprint = wsMsg.from {
                handleIncomingMessage(text, from: fromFingerprint)
            }

        case .binary(let data):
            if let text = String(data: data, encoding: .utf8) {
                if let wsMsg = try? JSONDecoder().decode(WebSocketMessage.self, from: data),
                   let fromFingerprint = wsMsg.from {
                    handleIncomingMessage(text, from: fromFingerprint)
                }
            }

        case .ping(_):
            break  // Ignore pings for self

        case .pong(_):
            print("Pong received for self")

        case .viabilityChanged(let viable):
            if !viable {
                DispatchQueue.main.async { [weak self] in
                    self?.isOnline = false
                }
            }

        case .reconnectSuggested(let suggested):
            if suggested {
                print("Reconnection suggested for self")
            }

        case .cancelled:
            DispatchQueue.main.async { [weak self] in
                self?.isOnline = false
            }

        case .error(let error):
            DispatchQueue.main.async { [weak self] in
                self?.isOnline = false
                print("Self WebSocket error: \(String(describing: error))")
            }

        case .peerClosed:
            DispatchQueue.main.async { [weak self] in
                self?.isOnline = false
            }
        }
    }
}

// MARK: - WebSocket Delegate

extension MessagingService: WebSocketDelegate {
    func didReceive(event: WebSocketEvent, client: any WebSocketClient) {
        // Check if this is the selfSocket (for online status)
        let isSelfSocket = (client as? Starscream.WebSocket) === selfSocket

        if isSelfSocket {
            handleSelfSocketEvent(event)
            return
        }

        // Find which device this socket belongs to
        guard let deviceFingerprint = sockets.first(where: { $0.value === client as? Starscream.WebSocket })?.key else {
            return
        }

        switch event {
        case .connected(_):
            let fingerprint = deviceFingerprint
            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                self.connectionStatus[fingerprint] = .connected
                self.connectedPeers.insert(fingerprint)
                print("WebSocket connected for: \(fingerprint)")

                // Send any pending messages
                if let pending = self.pendingMessages[fingerprint] {
                    for message in pending {
                        let wsMessage = WebSocketMessage(
                            type: "chat",
                            from: message.senderFingerprint,
                            to: message.receiverFingerprint,
                            content: message.content,
                            timestamp: Int64(message.timestamp.timeIntervalSince1970 * 1000),
                            message: nil
                        )
                        if let jsonData = try? JSONEncoder().encode(wsMessage),
                           let jsonString = String(data: jsonData, encoding: .utf8) {
                            self.sockets[fingerprint]?.write(string: jsonString)
                        }
                    }
                    self.pendingMessages[fingerprint] = []
                }
            }

        case .disconnected(let reason, let code):
            DispatchQueue.main.async { [weak self] in
                self?.connectionStatus[deviceFingerprint] = .disconnected
                self?.connectedPeers.remove(deviceFingerprint)
                print("WebSocket disconnected: \(reason) (\(code))")
            }

        case .text(let text):
            handleIncomingMessage(text, from: deviceFingerprint)

        case .binary(let data):
            if let text = String(data: data, encoding: .utf8) {
                handleIncomingMessage(text, from: deviceFingerprint)
            }

        case .ping(_):
            // Respond to ping
            client.write(pong: Data())

        case .pong(_):
            print("Pong received for: \(deviceFingerprint)")

        case .viabilityChanged(let viable):
            if !viable {
                DispatchQueue.main.async { [weak self] in
                    self?.connectionStatus[deviceFingerprint] = .error
                }
            }

        case .reconnectSuggested(let suggested):
            if suggested {
                // Try to reconnect
                print("Reconnection suggested for: \(deviceFingerprint)")
            }

        case .cancelled:
            DispatchQueue.main.async { [weak self] in
                self?.connectionStatus[deviceFingerprint] = .disconnected
                self?.connectedPeers.remove(deviceFingerprint)
            }

        case .error(let error):
            DispatchQueue.main.async { [weak self] in
                self?.connectionStatus[deviceFingerprint] = .error
                print("WebSocket error for \(deviceFingerprint): \(String(describing: error))")
            }

        case .peerClosed:
            DispatchQueue.main.async { [weak self] in
                self?.connectionStatus[deviceFingerprint] = .disconnected
                self?.connectedPeers.remove(deviceFingerprint)
            }
        }
    }
}

// MARK: - Helper Types

struct WebSocketMessage: Codable {
    let type: String
    let from: String?
    let to: String?
    let content: String?
    let timestamp: Int64?
    let message: String?  // For device_deleted messages
}

enum ConnectionStatus: String {
    case disconnected
    case connecting
    case connected
    case error

    var displayText: String {
        switch self {
        case .disconnected: return "Disconnected"
        case .connecting: return "Connecting..."
        case .connected: return "Connected"
        case .error: return "Error"
        }
    }

    var isConnected: Bool {
        self == .connected
    }
}

enum MessagingError: LocalizedError {
    case notConnected
    case noCertificate
    case sendFailed
    case encryptionFailed

    var errorDescription: String? {
        switch self {
        case .notConnected:
            return "Not connected to device"
        case .noCertificate:
            return "No certificate available"
        case .sendFailed:
            return "Failed to send message"
        case .encryptionFailed:
            return "Failed to encrypt message"
        }
    }
}
