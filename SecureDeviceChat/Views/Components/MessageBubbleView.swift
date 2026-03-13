import SwiftUI

struct MessageBubbleView: View {
    let message: Message
    var onRetry: (() -> Void)?

    var isFromCurrentDevice: Bool {
        message.isFromCurrentDevice
    }

    var body: some View {
        HStack {
            if isFromCurrentDevice {
                Spacer(minLength: 60)
            }

            VStack(alignment: isFromCurrentDevice ? .trailing : .leading, spacing: 2) {
                // Message content
                Text(message.content)
                    .padding(.horizontal, Constants.UI.Spacing.m)
                    .padding(.vertical, Constants.UI.Spacing.s)
                    .background(isFromCurrentDevice ? Color.primaryBlue : Color(NSColor.controlBackgroundColor))
                    .foregroundColor(isFromCurrentDevice ? .white : .primary)
                    .cornerRadius(Constants.UI.CornerRadius.large)

                // Timestamp and status
                HStack(spacing: Constants.UI.Spacing.xs) {
                    Text(message.formattedTime)
                        .font(.caption2)
                        .foregroundColor(.secondary)

                    if isFromCurrentDevice {
                        statusView
                    }
                }
            }

            if !isFromCurrentDevice {
                Spacer(minLength: 60)
            }
        }
    }

    @ViewBuilder
    private var statusView: some View {
        switch message.status {
        case .sending:
            ProgressView()
                .scaleEffect(0.5)
                .frame(width: 12, height: 12)
        case .sent:
            Image(systemName: "checkmark")
                .font(.caption2)
                .foregroundColor(.secondary)
        case .delivered:
            Image(systemName: "checkmark")
                .font(.caption2)
                .foregroundColor(.accentGreen)
        case .failed:
            Button(action: {
                onRetry?()
            }) {
                Image(systemName: "exclamationmark.circle")
                    .font(.caption2)
                    .foregroundColor(.dangerRed)
            }
            .buttonStyle(.plain)
            .help("Retry sending")
        }
    }
}

#Preview {
    VStack(spacing: Constants.UI.Spacing.m) {
        MessageBubbleView(
            message: Message(
                senderFingerprint: "abc123",
                receiverFingerprint: "def456",
                content: "Hello! How are you?",
                status: .delivered
            )
        )

        MessageBubbleView(
            message: Message(
                senderFingerprint: "def456",
                receiverFingerprint: "abc123",
                content: "I'm doing great, thanks for asking!",
                status: .sent
            )
        )

        MessageBubbleView(
            message: Message(
                senderFingerprint: "abc123",
                receiverFingerprint: "def456",
                content: "This message failed to send",
                status: .failed
            ),
            onRetry: {}
        )
    }
    .padding()
    .frame(width: 400)
}
