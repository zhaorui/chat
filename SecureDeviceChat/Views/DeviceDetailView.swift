import SwiftUI

struct DeviceDetailView: View {
    let device: Device
    @Binding var isPresented: Bool
    @EnvironmentObject var appState: AppState
    @State private var showingRemoveAlert = false

    var isTrusted: Bool {
        appState.trustedDevices.contains { $0.fingerprint == device.fingerprint }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Spacer()
                Button("Done") {
                    isPresented = false
                }
            }
            .padding()

            ScrollView {
                VStack(alignment: .leading, spacing: Constants.UI.Spacing.l) {
                    // Device Info
                    VStack(alignment: .leading, spacing: Constants.UI.Spacing.s) {
                        Text("Device Information")
                            .font(.headline)

                        DetailRow(label: "Name", value: device.name)
                        DetailRow(label: "Registered", value: device.registeredAt.fullString)
                        DetailRow(label: "Last Seen", value: device.lastSeen.relativeString)
                    }
                    .cardStyle()

                    // Fingerprint
                    VStack(alignment: .leading, spacing: Constants.UI.Spacing.s) {
                        Text("Device Fingerprint")
                            .font(.headline)

                        FingerprintView(fingerprint: device.fingerprint)
                    }
                    .cardStyle()

                    // Connection Status
                    VStack(alignment: .leading, spacing: Constants.UI.Spacing.s) {
                        Text("Connection")
                            .font(.headline)

                        let status = MessagingService.shared.getConnectionStatus(for: device.fingerprint)
                        HStack {
                            Circle()
                                .fill(statusColor(for: status))
                                .frame(width: 8, height: 8)
                            Text(status.displayText)
                                .foregroundColor(.secondary)
                        }
                    }
                    .cardStyle()

                    // Actions
                    if isTrusted {
                        VStack(alignment: .leading, spacing: Constants.UI.Spacing.s) {
                            Text("Actions")
                                .font(.headline)

                            Button(action: {
                                showingRemoveAlert = true
                            }) {
                                HStack {
                                    Image(systemName: "xmark.circle")
                                    Text("Remove Trust")
                                }
                                .foregroundColor(.dangerRed)
                            }
                        }
                        .cardStyle()
                    }
                }
                .padding(Constants.UI.Spacing.l)
            }
        }
        .frame(width: 400, height: 500)
        .alert("Remove Trust", isPresented: $showingRemoveAlert) {
            Button("Cancel", role: .cancel) {}
            Button("Remove", role: .destructive) {
                appState.removeTrustedDevice(device)
                isPresented = false
            }
        } message: {
            Text("Are you sure you want to remove trust for this device? You will need to trust it again to communicate.")
        }
    }

    private func statusColor(for status: ConnectionStatus) -> Color {
        switch status {
        case .connected:
            return .accentGreen
        case .connecting:
            return .warningOrange
        case .error:
            return .dangerRed
        case .disconnected:
            return .secondary
        }
    }
}

struct DetailRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack {
            Text(label)
                .foregroundColor(.secondary)
            Spacer()
            Text(value)
        }
    }
}

#Preview {
    DeviceDetailView(
        device: Device(
            fingerprint: "abc123def456789",
            name: "Test Device"
        ),
        isPresented: .constant(true)
    )
    .environmentObject(AppState())
}
