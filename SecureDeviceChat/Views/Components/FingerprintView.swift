import SwiftUI

struct FingerprintView: View {
    let fingerprint: String
    var showCopyButton: Bool = true

    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: Constants.UI.Spacing.s) {
            Text(fingerprint.grouped(by: 8))
                .font(.system(size: 11, design: .monospaced))
                .foregroundColor(.primary)
                .textSelection(.enabled)
                .lineSpacing(4)

            if showCopyButton {
                HStack {
                    Spacer()
                    Button(action: copyToClipboard) {
                        HStack(spacing: Constants.UI.Spacing.xs) {
                            Image(systemName: copied ? "checkmark" : "doc.on.doc")
                                .font(.system(size: 11))
                            Text(copied ? "Copied!" : "Copy")
                                .font(.caption)
                        }
                        .foregroundColor(copied ? .accentGreen : .secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func copyToClipboard() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(fingerprint, forType: .string)

        withAnimation {
            copied = true
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            withAnimation {
                copied = false
            }
        }
    }
}

struct FingerprintBadgeView: View {
    let fingerprint: String
    var compact: Bool = false

    var body: some View {
        HStack(spacing: Constants.UI.Spacing.xs) {
            Image(systemName: "shield.lefthalf.filled")
                .font(.system(size: compact ? 10 : 12))

            Text(compact ? fingerprint.prefix(8) + "..." : fingerprint.prefix(16) + "...")
                .font(.system(size: compact ? 10 : 11, design: .monospaced))
        }
        .padding(.horizontal, Constants.UI.Spacing.s)
        .padding(.vertical, Constants.UI.Spacing.xs)
        .background(Color.primaryBlue.opacity(0.1))
        .foregroundColor(.primaryBlue)
        .cornerRadius(Constants.UI.CornerRadius.small)
    }
}

#Preview {
    VStack(spacing: Constants.UI.Spacing.l) {
        FingerprintView(
            fingerprint: "a1b2c3d4e5f6a1b2c3d4e5f6a1b2c3d4e5f6a1b2c3d4e5f6a1b2c3d4e5f6"
        )

        FingerprintBadgeView(
            fingerprint: "a1b2c3d4e5f6a1b2c3d4e5f6"
        )

        FingerprintBadgeView(
            fingerprint: "a1b2c3d4e5f6a1b2c3d4e5f6",
            compact: true
        )

        FingerprintView(
            fingerprint: "a1b2c3d4e5f6a1b2c3d4e5f6",
            showCopyButton: false
        )
    }
    .padding()
    .frame(width: 300)
}
