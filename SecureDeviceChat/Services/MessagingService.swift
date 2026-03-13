import Foundation
import Network
import Starscream

class MessagingService: ObservableObject {
    static let shared = MessagingService()

    @Published var connectedPeers: Set<String> = []
    @Published var connectionStatus: [String: ConnectionStatus] = [:]

    private var connections: [String: NWConnection] = [:]
    private var sockets: [String: Starscream.WebSocket] = [:]
    private var listeners: [String: (Message) -> Void] = [:]

    private let queue = DispatchQueue(label: "com.securechat.messaging")

    private init() {}

    // MARK: - Connection Management

    func connect(to device: Device, onMessage: @escaping (Message) -> Void) {
        // Store message handler
        listeners[device.fingerprint] = onMessage

        // For demo purposes, use WebSocket
        // In production, this would use NWConnection with TLS
        connectViaWebSocket(to: device)
    }

    private func connectViaWebSocket(to device: Device) {
        // In a real implementation, this would establish a secure connection
        // using the device's certificate for mutual TLS

        // For now, we'll simulate a connection
        connectionStatus[device.fingerprint] = .connecting

        // Simulate connection after a short delay
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            self?.connectionStatus[device.fingerprint] = .connected
            self?.connectedPeers.insert(device.fingerprint)
        }
    }

    func disconnect(from device: Device) {
        connections[device.fingerprint]?.cancel()
        connections.removeValue(forKey: device.fingerprint)

        sockets[device.fingerprint]?.disconnect()
        sockets.removeValue(forKey: device.fingerprint)

        listeners.removeValue(forKey: device.fingerprint)

        connectedPeers.remove(device.fingerprint)
        connectionStatus[device.fingerprint] = .disconnected
    }

    func disconnectAll() {
        for fingerprint in connectedPeers {
            connections[fingerprint]?.cancel()
            sockets[fingerprint]?.disconnect()
        }

        connections.removeAll()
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

        // In a real implementation, this would:
        // 1. Encrypt the message using the device's public key
        // 2. Send via the established TLS connection
        // 3. Wait for acknowledgment

        // Simulate sending
        try await Task.sleep(nanoseconds: 200_000_000) // 0.2 seconds

        // Notify sender of success
        await MainActor.run {
            if let handler = listeners[message.receiverFingerprint] {
                var deliveredMessage = message
                deliveredMessage.status = .delivered
                handler(deliveredMessage)
            }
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
