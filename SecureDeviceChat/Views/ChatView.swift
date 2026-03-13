import SwiftUI

struct ChatView: View {
    let device: Device
    @StateObject private var viewModel: ChatViewModel

    init(device: Device) {
        self.device = device
        self._viewModel = StateObject(wrappedValue: ChatViewModel(device: device))
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            ChatHeaderView(device: device)

            Divider()

            // Messages
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: Constants.UI.Spacing.s) {
                        ForEach(viewModel.sortedMessages) { message in
                            MessageBubbleView(
                                message: message,
                                onRetry: {
                                    viewModel.retryMessage(message)
                                }
                            )
                            .id(message.id)
                        }
                    }
                    .padding(Constants.UI.Spacing.m)
                }
                .onChange(of: viewModel.messages.count) { _ in
                    if let lastMessage = viewModel.sortedMessages.last {
                        withAnimation {
                            proxy.scrollTo(lastMessage.id, anchor: .bottom)
                        }
                    }
                }
            }

            Divider()

            // Input
            MessageInputView(
                text: $viewModel.messageText,
                isSending: viewModel.isSending,
                onSend: {
                    viewModel.sendMessage()
                }
            )
        }
        .background(Color(NSColor.textBackgroundColor))
        .alert("Error", isPresented: .constant(viewModel.errorMessage != nil)) {
            Button("OK") {
                viewModel.errorMessage = nil
            }
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
    }
}

struct ChatHeaderView: View {
    let device: Device
    @State private var showingDetail = false

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(device.name)
                    .font(.headline)

                Text(device.fingerprintShort)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Spacer()

            Button(action: {
                showingDetail = true
            }) {
                Image(systemName: "info.circle")
                    .font(.system(size: 16))
            }
            .buttonStyle(.plain)
        }
        .padding(Constants.UI.Spacing.m)
        .sheet(isPresented: $showingDetail) {
            DeviceDetailView(device: device, isPresented: $showingDetail)
        }
    }
}

struct MessageInputView: View {
    @Binding var text: String
    var isSending: Bool
    var onSend: () -> Void

    var body: some View {
        HStack(spacing: Constants.UI.Spacing.s) {
            TextField("Type a message...", text: $text)
                .textFieldStyle(.plain)
                .padding(Constants.UI.Spacing.s)
                .background(Color(NSColor.controlBackgroundColor))
                .cornerRadius(Constants.UI.CornerRadius.medium)
                .onSubmit {
                    onSend()
                }

            Button(action: onSend) {
                if isSending {
                    ProgressView()
                        .scaleEffect(0.7)
                        .frame(width: 20, height: 20)
                } else {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.system(size: 24))
                }
            }
            .buttonStyle(.plain)
            .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isSending)
        }
        .padding(Constants.UI.Spacing.m)
    }
}

#Preview {
    let device = Device(
        fingerprint: "abc123def456",
        name: "Test Device"
    )
    return ChatView(device: device)
}
