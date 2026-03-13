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
    @Published var currentDevice: Device?
    @Published var trustedDevices: [Device] = []
    @Published var availableDevices: [Device] = []
    @Published var isConnected: Bool = false

    private let userDefaults = UserDefaults.standard

    init() {
        self.isOnboardingComplete = userDefaults.bool(forKey: "isOnboardingComplete")
        loadTrustedDevices()
    }

    func completeOnboarding() {
        userDefaults.set(true, forKey: "isOnboardingComplete")
        isOnboardingComplete = true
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
}
