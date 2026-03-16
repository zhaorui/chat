import SwiftUI

struct SidebarView: View {
    @ObservedObject var viewModel: DeviceListViewModel
    @EnvironmentObject var appState: AppState
    @Binding var selectedDevice: Device?
    @State private var showSettings = false

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text("Devices")
                    .font(.headline)
                Spacer()
                Button(action: {
                    viewModel.refreshDevices()
                }) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 14))
                }
                .buttonStyle(.plain)
                .disabled(viewModel.isLoading)

                Button(action: {
                    showSettings = true
                }) {
                    Image(systemName: "gear")
                        .font(.system(size: 14))
                }
                .buttonStyle(.plain)
            }
            .padding(Constants.UI.Spacing.m)
            .sheet(isPresented: $showSettings) {
                SettingsView()
            }

            Divider()

            ScrollView {
                LazyVStack(spacing: 0) {
                    // Current Device Section
                    DeviceSectionView(
                        title: "My Device",
                        devices: [currentDevice].compactMap { $0 },
                        selectedDevice: $selectedDevice,
                        isCurrentDevice: true
                    )

                    // Trusted Devices Section
                    if !viewModel.trustedDevices.isEmpty {
                        DeviceSectionView(
                            title: "Trusted Devices",
                            devices: viewModel.trustedDevices,
                            selectedDevice: $selectedDevice,
                            isCurrentDevice: false,
                            connectionStatus: { device in
                                viewModel.getConnectionStatus(for: device)
                            }
                        )
                    }

                    // Available Devices Section
                    DeviceSectionView(
                        title: "Available Devices",
                        devices: viewModel.availableDevices,
                        selectedDevice: $selectedDevice,
                        isCurrentDevice: false,
                        showTrustButton: true,
                        onTrust: { device in
                            viewModel.trustDevice(device, appState: appState)
                        }
                    )
                }
            }
        }
        .background(Color(NSColor.windowBackgroundColor))
    }

    private var currentDevice: Device? {
        guard let fingerprint = CertificateService.shared.currentFingerprint else {
            return nil
        }
        return Device(
            fingerprint: fingerprint,
            name: Host.current().localizedName ?? "This Device"
        )
    }
}

struct DeviceSectionView: View {
    let title: String
    let devices: [Device]
    @Binding var selectedDevice: Device?
    var isCurrentDevice: Bool = false
    var showTrustButton: Bool = false
    var onTrust: ((Device) -> Void)?
    var connectionStatus: ((Device) -> ConnectionStatus)?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(.caption)
                .foregroundColor(.secondary)
                .padding(.horizontal, Constants.UI.Spacing.m)
                .padding(.vertical, Constants.UI.Spacing.s)

            ForEach(devices) { device in
                DeviceRowView(
                    device: device,
                    isSelected: selectedDevice?.fingerprint == device.fingerprint,
                    isCurrentDevice: isCurrentDevice,
                    connectionStatus: connectionStatus?(device),
                    showTrustButton: showTrustButton,
                    onTrust: { onTrust?(device) }
                )
                .onTapGesture {
                    if !isCurrentDevice {
                        selectedDevice = device
                    }
                }
            }
        }
    }
}

#Preview {
    SidebarView(
        viewModel: DeviceListViewModel(),
        selectedDevice: .constant(nil)
    )
    .environmentObject(AppState())
    .frame(width: 280, height: 500)
}
