import SwiftUI

struct OnboardingView: View {
    @EnvironmentObject var appState: AppState
    @StateObject private var viewModel = OnboardingViewModel()

    var body: some View {
        VStack(spacing: 0) {
            // Progress indicator
            OnboardingProgressView(currentStep: viewModel.currentStep)

            // Content
            TabView(selection: $viewModel.currentStep) {
                GenerateIdentityView(viewModel: viewModel)
                    .tag(OnboardingStep.generateIdentity)

                RegisterDeviceView(viewModel: viewModel)
                    .tag(OnboardingStep.register)

                CompletionView(viewModel: viewModel, appState: appState)
                    .tag(OnboardingStep.complete)
            }
            .tabViewStyle(.automatic)
        }
        .frame(width: 500, height: 450)
    }
}

struct OnboardingProgressView: View {
    let currentStep: OnboardingStep

    var body: some View {
        HStack(spacing: Constants.UI.Spacing.s) {
            ForEach(OnboardingStep.allCases, id: \.rawValue) { step in
                HStack(spacing: Constants.UI.Spacing.xs) {
                    Circle()
                        .fill(step.rawValue <= currentStep.rawValue ? Color.primaryBlue : Color.gray.opacity(0.3))
                        .frame(width: 8, height: 8)

                    if step != .complete {
                        Rectangle()
                            .fill(step.rawValue < currentStep.rawValue ? Color.primaryBlue : Color.gray.opacity(0.3))
                            .frame(height: 2)
                    }
                }
            }
        }
        .padding(Constants.UI.Spacing.l)
    }
}

struct GenerateIdentityView: View {
    @ObservedObject var viewModel: OnboardingViewModel

    var body: some View {
        VStack(spacing: Constants.UI.Spacing.l) {
            Image(systemName: "shield.lefthalf.filled")
                .font(.system(size: 64))
                .foregroundColor(.primaryBlue)

            Text("Generate Device Identity")
                .font(.title)
                .fontWeight(.semibold)

            Text("Your device will receive a unique certificate and fingerprint that identifies it securely.")
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, Constants.UI.Spacing.xl)

            if let fingerprint = viewModel.certificateFingerprint {
                VStack(spacing: Constants.UI.Spacing.s) {
                    Text("Your Fingerprint:")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    FingerprintView(fingerprint: fingerprint)
                }
                .padding()
                .background(Color(NSColor.controlBackgroundColor))
                .cornerRadius(Constants.UI.CornerRadius.medium)
            }

            if let error = viewModel.errorMessage {
                Text(error)
                    .foregroundColor(.dangerRed)
                    .font(.caption)
            }

            Spacer()

            Button(action: {
                if viewModel.certificate != nil {
                    viewModel.nextStep()
                } else {
                    viewModel.generateIdentity()
                }
            }) {
                HStack {
                    if viewModel.isProcessing {
                        ProgressView()
                            .scaleEffect(0.7)
                            .frame(width: 16, height: 16)
                    }
                    Text(viewModel.certificate != nil ? "Continue" : "Generate Identity")
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .disabled(viewModel.isProcessing)
            .padding(.horizontal, Constants.UI.Spacing.xl)
        }
        .padding(Constants.UI.Spacing.l)
    }
}

struct RegisterDeviceView: View {
    @ObservedObject var viewModel: OnboardingViewModel

    var body: some View {
        VStack(spacing: Constants.UI.Spacing.l) {
            Image(systemName: "server.rack")
                .font(.system(size: 64))
                .foregroundColor(.secondaryPurple)

            Text("Register with Server")
                .font(.title)
                .fontWeight(.semibold)

            Text("Register your device with the server to enable discovery and communication with other devices.")
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, Constants.UI.Spacing.xl)

            // Server URL Input
            VStack(alignment: .leading, spacing: Constants.UI.Spacing.s) {
                Text("Server Address")
                    .font(.caption)
                    .foregroundColor(.secondary)

                HStack {
                    TextField("http://localhost:8080", text: $viewModel.serverURL)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 250)

                    Button(action: {
                        viewModel.checkServerConnection()
                    }) {
                        Image(systemName: "arrow.clockwise")
                    }
                    .buttonStyle(.borderless)
                    .disabled(viewModel.isProcessing)
                }

                if viewModel.isServerReachable == true {
                    Text("Server reachable")
                        .font(.caption)
                        .foregroundColor(.accentGreen)
                } else if viewModel.isServerReachable == false {
                    Text("Cannot reach server")
                        .font(.caption)
                        .foregroundColor(.dangerRed)
                }
            }

            if let error = viewModel.errorMessage {
                Text(error)
                    .foregroundColor(.dangerRed)
                    .font(.caption)
            }

            VStack(spacing: Constants.UI.Spacing.s) {
                HStack {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.accentGreen)
                    Text("Secure certificate-based authentication")
                }
                .font(.caption)

                HStack {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.accentGreen)
                    Text("End-to-end encrypted communication")
                }
                .font(.caption)
            }
            .padding()
            .background(Color(NSColor.controlBackgroundColor))
            .cornerRadius(Constants.UI.CornerRadius.medium)

            Spacer()

            HStack(spacing: Constants.UI.Spacing.m) {
                Button("Skip") {
                    viewModel.skipRegistration()
                }
                .buttonStyle(.bordered)

                Button(action: {
                    viewModel.registerWithServer()
                }) {
                    HStack {
                        if viewModel.isProcessing {
                            ProgressView()
                                .scaleEffect(0.7)
                                .frame(width: 16, height: 16)
                        }
                        Text("Register")
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(viewModel.isProcessing)
            }
            .padding(.horizontal, Constants.UI.Spacing.xl)
        }
        .padding(Constants.UI.Spacing.l)
    }
}

struct CompletionView: View {
    @ObservedObject var viewModel: OnboardingViewModel
    var appState: AppState

    var body: some View {
        VStack(spacing: Constants.UI.Spacing.l) {
            Image(systemName: "checkmark.shield.fill")
                .font(.system(size: 64))
                .foregroundColor(.accentGreen)

            Text("You're All Set!")
                .font(.title)
                .fontWeight(.semibold)

            Text("Your device is now ready to securely communicate with other trusted devices.")
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, Constants.UI.Spacing.xl)

            Spacer()

            Button(action: {
                appState.completeOnboarding()
            }) {
                Text("Start Chatting")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .padding(.horizontal, Constants.UI.Spacing.xl)
        }
        .padding(Constants.UI.Spacing.l)
    }
}

#Preview {
    OnboardingView()
        .environmentObject(AppState())
}
