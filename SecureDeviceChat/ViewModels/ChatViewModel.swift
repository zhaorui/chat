import Foundation
import Combine

class ChatViewModel: ObservableObject {
    @Published var messages: [Message] = []
    @Published var messageText: String = ""
    @Published var isSending: Bool = false
    @Published var errorMessage: String?

    let device: Device

    private let messagingService = MessagingService.shared
    private var cancellables = Set<AnyCancellable>()

    init(device: Device) {
        self.device = device
        setupConnection()
    }

    private func setupConnection() {
        messagingService.connect(to: device) { [weak self] message in
            DispatchQueue.main.async {
                self?.handleIncomingMessage(message)
            }
        }
    }

    private func handleIncomingMessage(_ message: Message) {
        if message.receiverFingerprint == CertificateService.shared.currentFingerprint {
            messages.append(message)
        }
    }

    func sendMessage() {
        guard !messageText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return
        }

        let content = messageText
        messageText = ""
        isSending = true

        Task {
            do {
                let sentMessage = try await messagingService.sendEncryptedMessage(content, to: device)

                await MainActor.run {
                    messages.append(sentMessage)
                    isSending = false
                }
            } catch {
                await MainActor.run {
                    // Add failed message
                    let failedMessage = Message(
                        senderFingerprint: CertificateService.shared.currentFingerprint ?? "",
                        receiverFingerprint: device.fingerprint,
                        content: content,
                        status: .failed
                    )
                    messages.append(failedMessage)
                    errorMessage = error.localizedDescription
                    isSending = false
                }
            }
        }
    }

    func retryMessage(_ message: Message) {
        messages.removeAll { $0.id == message.id }

        guard message.status == .failed else { return }

        messageText = message.content
        sendMessage()
    }

    func clearHistory() {
        messages.removeAll()
    }

    func disconnect() {
        messagingService.disconnect(from: device)
    }

    var sortedMessages: [Message] {
        messages.sorted { $0.timestamp < $1.timestamp }
    }
}
