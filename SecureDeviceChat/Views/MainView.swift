import SwiftUI

struct MainView: View {
    @EnvironmentObject var appState: AppState
    @StateObject private var viewModel = DeviceListViewModel()
    @State private var selectedDevice: Device?

    var body: some View {
        NavigationView {
            SidebarView(
                viewModel: viewModel,
                selectedDevice: $selectedDevice
            )
            .frame(minWidth: Constants.UI.sidebarWidth)

            if let device = selectedDevice {
                ChatView(device: device)
            } else {
                EmptyChatView()
            }
        }
        .navigationViewStyle(.columns)
        .onAppear {
            viewModel.loadTrustedDevices(from: appState)
            DeviceDiscoveryService.shared.startDiscovery()
        }
        .onDisappear {
            DeviceDiscoveryService.shared.stopDiscovery()
        }
    }
}

struct EmptyChatView: View {
    var body: some View {
        VStack(spacing: Constants.UI.Spacing.m) {
            Image(systemName: "message.fill")
                .font(.system(size: 48))
                .foregroundColor(.secondary)

            Text("Select a device to start chatting")
                .font(.title3)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

#Preview {
    MainView()
        .environmentObject(AppState())
}
