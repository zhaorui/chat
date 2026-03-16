import Foundation
import Combine

class DeviceDiscoveryService: ObservableObject {
    static let shared = DeviceDiscoveryService()

    @Published var discoveredDevices: [Device] = []
    @Published var isScanning: Bool = false
    @Published var lastError: Error?

    private let networkService = NetworkService.shared
    private let certificateService = CertificateService.shared

    private var scanTimer: Timer?
    private var cancellables = Set<AnyCancellable>()

    private init() {}

    func startDiscovery() {
        stopDiscovery()

        isScanning = true
        Task {
            await refreshDevices()
        }

        // Poll every 30 seconds
        scanTimer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            Task {
                await self?.refreshDevices()
            }
        }
    }

    func stopDiscovery() {
        scanTimer?.invalidate()
        scanTimer = nil
        isScanning = false
    }

    @MainActor
    func refreshDevices() async {
        do {
            let devices = try await networkService.fetchDevices()

            // Filter out current device
            let currentFingerprint = certificateService.currentFingerprint
            discoveredDevices = devices.filter { $0.fingerprint != currentFingerprint }

            lastError = nil
        } catch {
            lastError = error
        }
    }

    func registerCurrentDevice() async throws -> String? {
        guard let fingerprint = certificateService.currentFingerprint,
              let certificate = certificateService.getCertificateForTransfer() else {
            throw DeviceDiscoveryError.noCertificate
        }

        let deviceName = Host.current().localizedName ?? "Unknown Device"

        let response = try await networkService.registerDevice(
            fingerprint: fingerprint,
            name: deviceName,
            certificate: certificate
        )

        // Return the device ID whether it's a new registration or existing
        return response.id
    }
}

enum DeviceDiscoveryError: LocalizedError {
    case noCertificate
    case registrationFailed
    case notRegistered

    var errorDescription: String? {
        switch self {
        case .noCertificate:
            return "No certificate available. Please generate one first."
        case .registrationFailed:
            return "Failed to register device with server"
        case .notRegistered:
            return "Device not registered with server"
        }
    }
}
