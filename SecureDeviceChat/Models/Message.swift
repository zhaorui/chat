import Foundation

struct Message: Identifiable, Codable {
    let id: UUID
    let senderFingerprint: String
    let receiverFingerprint: String
    var content: String
    let timestamp: Date
    var status: MessageStatus

    init(id: UUID = UUID(),
         senderFingerprint: String,
         receiverFingerprint: String,
         content: String,
         timestamp: Date = Date(),
         status: MessageStatus = .sending) {
        self.id = id
        self.senderFingerprint = senderFingerprint
        self.receiverFingerprint = receiverFingerprint
        self.content = content
        self.timestamp = timestamp
        self.status = status
    }

    var isFromCurrentDevice: Bool {
        senderFingerprint == CertificateService.shared.currentFingerprint
    }

    var formattedTime: String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: timestamp)
    }
}

enum MessageStatus: String, Codable {
    case sending
    case sent
    case delivered
    case failed

    var displayText: String {
        switch self {
        case .sending: return "Sending..."
        case .sent: return "Sent"
        case .delivered: return "Delivered"
        case .failed: return "Failed"
        }
    }
}

struct ChatSession: Identifiable {
    let id: String
    let device: Device
    var messages: [Message]

    init(device: Device, messages: [Message] = []) {
        self.id = device.fingerprint
        self.device = device
        self.messages = messages
    }

    var lastMessage: Message? {
        messages.last
    }

    var unreadCount: Int {
        messages.filter { !$0.isFromCurrentDevice && $0.status != .delivered }.count
    }
}
