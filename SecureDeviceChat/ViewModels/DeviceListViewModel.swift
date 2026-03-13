import Foundation
import Combine

class DeviceListViewModel: ObservableObject {
    @Published var trustedDevices: [Device] = []
    @Published var availableDevices: [Device] = []
    @Published var selectedDevice: Device?
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?

    private let discoveryService = DeviceDiscoveryService.shared
    private let messagingService = MessagingService.shared
    private var cancellables = Set<AnyCancellable>()

    init() {
        setupBindings()
    }

    private func setupBindings() {
        discoveryService.$discoveredDevices
            .receive(on: DispatchQueue.main)
            .sink { [weak self] devices in
                self?.updateAvailableDevices(devices)
            }
            .store(in: &cancellables)

        discoveryService.$isScanning
            .receive(on: DispatchQueue.main)
            .assign(to: &$isLoading)

        discoveryService.$lastError
            .receive(on: DispatchQueue.main)
            .compactMap { $0?.localizedDescription }
            .assign(to: &$errorMessage)
    }

    private func updateAvailableDevices(_ allDevices: [Device]) {
        // Filter out trusted devices from available
        let trustedFingerprints = Set(trustedDevices.map { $0.fingerprint })
        availableDevices = allDevices.filter { !trustedFingerprints.contains($0.fingerprint) }
    }

    func loadTrustedDevices(from appState: AppState) {
        trustedDevices = appState.trustedDevices
    }

    func refreshDevices() {
        Task {
            await discoveryService.refreshDevices()
        }
    }

    func trustDevice(_ device: Device, appState: AppState) {
        appState.saveTrustedDevice(device)
        trustedDevices = appState.trustedDevices
        availableDevices.removeAll { $0.fingerprint == device.fingerprint }
    }

    func removeTrust(for device: Device, appState: AppState) {
        appState.removeTrustedDevice(device)
        trustedDevices = appState.trustedDevices
        messagingService.disconnect(from: device)
    }

    func connectToDevice(_ device: Device, onMessage: @escaping (Message) -> Void) {
        messagingService.connect(to: device, onMessage: onMessage)
    }

    func disconnectFromDevice(_ device: Device) {
        messagingService.disconnect(from: device)
    }

    func isConnected(to device: Device) -> Bool {
        messagingService.isConnected(to: device)
    }

    func getConnectionStatus(for device: Device) -> ConnectionStatus {
        messagingService.getConnectionStatus(for: device.fingerprint)
    }
}
