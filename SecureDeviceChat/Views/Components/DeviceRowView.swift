import SwiftUI

struct DeviceRowView: View {
    let device: Device
    let isSelected: Bool
    var isCurrentDevice: Bool = false
    var connectionStatus: ConnectionStatus?
    var showTrustButton: Bool = false
    var onTrust: (() -> Void)?

    var body: some View {
        HStack(spacing: Constants.UI.Spacing.s) {
            // Status indicator
            Circle()
                .fill(statusColor)
                .frame(width: 8, height: 8)

            // Device icon
            Image(systemName: isCurrentDevice ? "desktopcomputer" : "laptopcomputer")
                .font(.system(size: 16))
                .foregroundColor(.secondary)

            // Device info
            VStack(alignment: .leading, spacing: 2) {
                Text(device.name)
                    .font(.body)
                    .lineLimit(1)

                Text(device.fingerprintShort)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Spacer()

            // Connection status
            if let status = connectionStatus {
                Text(status.displayText)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }

            // Trust button
            if showTrustButton, let onTrust = onTrust {
                Button(action: onTrust) {
                    Image(systemName: "checkmark.shield")
                        .font(.system(size: 14))
                }
                .buttonStyle(.plain)
                .help("Trust this device")
            }
        }
        .padding(.horizontal, Constants.UI.Spacing.m)
        .padding(.vertical, Constants.UI.Spacing.s)
        .background(isSelected ? Color.primaryBlue.opacity(0.1) : Color.clear)
        .contentShape(Rectangle())
    }

    private var statusColor: Color {
        if isCurrentDevice {
            return .primaryBlue
        }
        if let status = connectionStatus {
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
        return .secondary
    }
}

#Preview {
    VStack(spacing: 0) {
        DeviceRowView(
            device: Device(fingerprint: "abc123def456", name: "My MacBook"),
            isSelected: false,
            isCurrentDevice: true
        )

        Divider()

        DeviceRowView(
            device: Device(fingerprint: "def456ghi789", name: "Other Device"),
            isSelected: true,
            connectionStatus: .connected
        )

        Divider()

        DeviceRowView(
            device: Device(fingerprint: "ghi789jkl012", name: "New Device"),
            isSelected: false,
            showTrustButton: true,
            onTrust: {}
        )
    }
    .frame(width: 280)
}
