import SwiftUI

@main
struct SecureDeviceChatApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(appState)
        }
    }
}

class AppState: ObservableObject {
    @Published var isOnboardingComplete: Bool
    @Published var isCheckingRegistration: Bool = true
    @Published var currentDevice: Device?
    @Published var trustedDevices: [Device] = []
    @Published var availableDevices: [Device] = []
    @Published var isConnected: Bool = false

    private let userDefaults = UserDefaults.standard

    init() {
        self.isOnboardingComplete = userDefaults.bool(forKey: "isOnboardingComplete")
        loadTrustedDevices()

        // Check registration on startup
        Task {
            await checkRegistrationOnStartup()
        }

        // Setup callback for device deletion
        MessagingService.shared.onDeviceDeleted = { [weak self] in
            DispatchQueue.main.async {
                self?.handleDeviceDeleted()
            }
        }
    }

    /// Handle when device is deleted from server
    private func handleDeviceDeleted() {
        print("Device was deleted from server, resetting onboarding")
        resetOnboarding()

        // Show alert (would need to be handled by UI)
        isOnboardingComplete = false
    }

    func completeOnboarding() {
        userDefaults.set(true, forKey: "isOnboardingComplete")
        isOnboardingComplete = true

        // Connect to server to show device as online
        MessagingService.shared.connectToServerAsSelf()
    }

    func loadTrustedDevices() {
        if let data = userDefaults.data(forKey: "trustedDevices"),
           let devices = try? JSONDecoder().decode([Device].self, from: data) {
            trustedDevices = devices
        }
    }

    func saveTrustedDevice(_ device: Device) {
        if !trustedDevices.contains(where: { $0.fingerprint == device.fingerprint }) {
            trustedDevices.append(device)
            if let data = try? JSONEncoder().encode(trustedDevices) {
                userDefaults.set(data, forKey: "trustedDevices")
            }
        }
    }

    func removeTrustedDevice(_ device: Device) {
        trustedDevices.removeAll { $0.fingerprint == device.fingerprint }
        if let data = try? JSONEncoder().encode(trustedDevices) {
            userDefaults.set(data, forKey: "trustedDevices")
        }
    }

    /// Check if device is registered on server on startup
    /// If not registered, reset onboarding to force re-registration
    @MainActor
    func checkRegistrationOnStartup() async {
        // Only check if onboarding was previously completed and certificate exists
        guard isOnboardingComplete else {
            isCheckingRegistration = false
            return
        }

        guard CertificateService.shared.isCertificateAvailable,
              let fingerprint = CertificateService.shared.currentFingerprint else {
            // No certificate, reset onboarding
            resetOnboarding()
            isCheckingRegistration = false
            return
        }

        // Check if device is registered on server
        let (registered, deviceId) = await NetworkService.shared.checkDeviceRegistration(fingerprint: fingerprint)

        if !registered {
            // Not registered on server, reset onboarding
            print("Device not registered on server, resetting onboarding")
            resetOnboarding()
        } else if let id = deviceId {
            // Save device ID if registered
            userDefaults.set(id, forKey: "deviceId")
            print("Device is registered with ID: \(id)")

            // Connect to server to show device as online
            MessagingService.shared.connectToServerAsSelf()
        }

        isCheckingRegistration = false
    }

    /// Reset onboarding state to force re-registration
    private func resetOnboarding() {
        userDefaults.set(false, forKey: "isOnboardingComplete")
        userDefaults.removeObject(forKey: "deviceId")
        userDefaults.removeObject(forKey: "trustedDevices")
        isOnboardingComplete = false
        trustedDevices = []
    }
}
