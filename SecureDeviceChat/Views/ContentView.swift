import SwiftUI

struct ContentView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        Group {
            if appState.isCheckingRegistration {
                // Show loading while checking registration
                VStack(spacing: 16) {
                    ProgressView()
                        .scaleEffect(1.5)
                    Text("正在验证注册状态...")
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if appState.isOnboardingComplete {
                if CertificateService.shared.isCertificateAvailable {
                    MainView()
                } else {
                    OnboardingView()
                }
            } else {
                OnboardingView()
            }
        }
        .frame(minWidth: Constants.UI.windowWidth, minHeight: Constants.UI.windowHeight)
    }
}

#Preview {
    ContentView()
        .environmentObject(AppState())
}
