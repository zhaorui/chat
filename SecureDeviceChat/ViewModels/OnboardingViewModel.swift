import Foundation
import Combine

enum OnboardingStep: Int, CaseIterable {
    case generateIdentity = 0
    case register = 1
    case complete = 2

    var title: String {
        switch self {
        case .generateIdentity: return "Generate Identity"
        case .register: return "Register Device"
        case .complete: return "Complete"
        }
    }

    var description: String {
        switch self {
        case .generateIdentity:
            return "Create your device identity with a unique certificate and fingerprint"
        case .register:
            return "Register your device with the server to discover other devices"
        case .complete:
            return "Your device is ready to communicate securely"
        }
    }
}

class OnboardingViewModel: ObservableObject {
    @Published var currentStep: OnboardingStep = .generateIdentity
    @Published var isProcessing: Bool = false
    @Published var errorMessage: String?
    @Published var certificateFingerprint: String?
    @Published var certificate: Certificate?
    @Published var serverURL: String
    @Published var isServerReachable: Bool?

    private let certificateService = CertificateService.shared
    private let discoveryService = DeviceDiscoveryService.shared
    private let userDefaults = UserDefaults.standard

    init() {
        // Load saved server URL or use default
        self.serverURL = userDefaults.string(forKey: "serverURL") ?? "http://localhost:8080"
    }

    var canProceed: Bool {
        switch currentStep {
        case .generateIdentity:
            return certificate != nil
        case .register:
            return certificate != nil
        case .complete:
            return true
        }
    }

    func checkServerConnection() {
        // Save the server URL first
        userDefaults.set(serverURL, forKey: "serverURL")

        Task {
            let reachable = await NetworkService.shared.checkServerConnection()
            await MainActor.run {
                isServerReachable = reachable
            }
        }
    }

    func generateIdentity() {
        isProcessing = true
        errorMessage = nil

        Task {
            do {
                let cert = try certificateService.generateCertificate()

                await MainActor.run {
                    certificate = cert
                    certificateFingerprint = cert.fingerprint
                    isProcessing = false
                }
            } catch {
                await MainActor.run {
                    errorMessage = error.localizedDescription
                    isProcessing = false
                }
            }
        }
    }

    func registerWithServer() {
        isProcessing = true
        errorMessage = nil
        isServerReachable = nil

        // Save server URL before registration
        userDefaults.set(serverURL, forKey: "serverURL")

        Task {
            do {
                if let deviceId = try await discoveryService.registerCurrentDevice() {
                    // Save device ID to UserDefaults for WebSocket connection
                    userDefaults.set(deviceId, forKey: "deviceId")

                    await MainActor.run {
                        isProcessing = false
                        currentStep = .complete
                    }
                } else {
                    await MainActor.run {
                        errorMessage = "Registration failed"
                        isProcessing = false
                    }
                }
            } catch {
                await MainActor.run {
                    errorMessage = error.localizedDescription
                    isProcessing = false
                }
            }
        }
    }

    func skipRegistration() {
        currentStep = .complete
    }

    func nextStep() {
        guard let nextStep = OnboardingStep(rawValue: currentStep.rawValue + 1) else {
            return
        }
        currentStep = nextStep
    }

    func previousStep() {
        guard let prevStep = OnboardingStep(rawValue: currentStep.rawValue - 1) else {
            return
        }
        currentStep = prevStep
    }
}
