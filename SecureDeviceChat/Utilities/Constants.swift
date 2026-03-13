import Foundation

enum Constants {
    enum API {
        static let defaultServerURL = "http://localhost:8080"
        static let timeout: TimeInterval = 30
        static let retryCount = 3
    }

    enum Keychain {
        static let serviceName = "com.securechat.devicemessenger"
        static let certificateKey = "device_certificate"
        static let privateKeyKey = "device_private_key"
    }

    enum UserDefaults {
        static let isOnboardingComplete = "isOnboardingComplete"
        static let trustedDevices = "trustedDevices"
        static let serverURL = "serverURL"
        static let deviceName = "deviceName"
    }

    enum UI {
        static let windowWidth: CGFloat = 900
        static let windowHeight: CGFloat = 600
        static let sidebarWidth: CGFloat = 280

        enum Colors {
            static let primary = "#007AFF"
            static let secondary = "#5856D6"
            static let accent = "#34C759"
            static let warning = "#FF9500"
            static let danger = "#FF3B30"
        }

        enum Spacing {
            static let xs: CGFloat = 4
            static let s: CGFloat = 8
            static let m: CGFloat = 16
            static let l: CGFloat = 24
            static let xl: CGFloat = 32
        }

        enum CornerRadius {
            static let small: CGFloat = 4
            static let medium: CGFloat = 8
            static let large: CGFloat = 12
        }
    }

    enum Timing {
        static let discoveryInterval: TimeInterval = 30
        static let keepaliveInterval: TimeInterval = 30
        static let reconnectDelay: TimeInterval = 5
    }
}
