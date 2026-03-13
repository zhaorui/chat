import SwiftUI

struct ContentView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        Group {
            if appState.isOnboardingComplete {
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
