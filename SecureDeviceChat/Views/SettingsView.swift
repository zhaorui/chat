import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) var dismiss
    @State private var serverURL: String = ""
    @State private var showingAlert = false
    @State private var alertMessage = ""

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text("Settings")
                    .font(.title2)
                    .fontWeight(.semibold)
                Spacer()
                Button(action: {
                    dismiss()
                }) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.secondary)
                        .font(.system(size: 20))
                }
                .buttonStyle(.plain)
            }
            .padding()

            Divider()

            Form {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Server URL")
                            .font(.headline)

                        TextField("http://localhost:8080", text: $serverURL)
                            .textFieldStyle(.roundedBorder)

                        Text("Enter the URL of the SecureDeviceChat server")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding(.vertical, 8)

                    HStack {
                        Button("Reset to Default") {
                            serverURL = "http://localhost:8080"
                            saveServerURL()
                        }
                        .buttonStyle(.bordered)

                        Spacer()

                        Button("Save") {
                            saveServerURL()
                            alertMessage = "Server URL saved successfully"
                            showingAlert = true
                        }
                        .buttonStyle(.borderedProminent)
                    }
                } header: {
                    Text("Connection")
                }

                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Device Information")
                            .font(.headline)

                        if let fingerprint = CertificateService.shared.currentFingerprint {
                            HStack {
                                Text("Fingerprint:")
                                    .foregroundColor(.secondary)
                                Text(fingerprint)
                                    .font(.system(.caption, design: .monospaced))
                            }

                            if let deviceId = UserDefaults.standard.string(forKey: "deviceId") {
                                HStack {
                                    Text("Device ID:")
                                        .foregroundColor(.secondary)
                                    Text(deviceId)
                                        .font(.system(.caption, design: .monospaced))
                                }
                            }
                        } else {
                            Text("No certificate generated")
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(.vertical, 8)
                } header: {
                    Text("Identity")
                }
            }
            .padding()
        }
        .frame(width: 450, height: 400)
        .onAppear {
            loadServerURL()
        }
        .alert("Settings", isPresented: $showingAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(alertMessage)
        }
    }

    private func loadServerURL() {
        serverURL = UserDefaults.standard.string(forKey: "serverURL") ?? "http://localhost:8080"
    }

    private func saveServerURL() {
        UserDefaults.standard.set(serverURL, forKey: "serverURL")
    }
}

#Preview {
    SettingsView()
}
