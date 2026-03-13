import Foundation
import SwiftUI

// MARK: - Color Extensions

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (1, 1, 1, 0)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }

    static let primaryBlue = Color(hex: Constants.UI.Colors.primary)
    static let secondaryPurple = Color(hex: Constants.UI.Colors.secondary)
    static let accentGreen = Color(hex: Constants.UI.Colors.accent)
    static let warningOrange = Color(hex: Constants.UI.Colors.warning)
    static let dangerRed = Color(hex: Constants.UI.Colors.danger)
}

// MARK: - Date Extensions

extension Date {
    var relativeString: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: self, relativeTo: Date())
    }

    var shortTimeString: String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: self)
    }

    var fullString: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: self)
    }
}

// MARK: - String Extensions

extension String {
    func truncated(to length: Int, trailing: String = "...") -> String {
        if self.count > length {
            return String(self.prefix(length)) + trailing
        }
        return self
    }

    func grouped(by size: Int, separator: String = " ") -> String {
        var result = ""
        for (index, char) in self.enumerated() {
            if index > 0 && index % size == 0 {
                result += separator
            }
            result.append(char)
        }
        return result
    }
}

// MARK: - Data Extensions

extension Data {
    var hexString: String {
        map { String(format: "%02x", $0) }.joined()
    }

    init?(hexString: String) {
        let len = hexString.count / 2
        var data = Data(capacity: len)
        var index = hexString.startIndex
        for _ in 0..<len {
            let nextIndex = hexString.index(index, offsetBy: 2)
            guard let byte = UInt8(hexString[index..<nextIndex], radix: 16) else {
                return nil
            }
            data.append(byte)
            index = nextIndex
        }
        self = data
    }
}

// MARK: - View Extensions

extension View {
    func cardStyle() -> some View {
        self
            .background(Color(NSColor.controlBackgroundColor))
            .cornerRadius(Constants.UI.CornerRadius.medium)
            .shadow(color: Color.black.opacity(0.1), radius: 2, x: 0, y: 1)
    }

    func primaryButtonStyle() -> some View {
        self
            .padding(.horizontal, Constants.UI.Spacing.m)
            .padding(.vertical, Constants.UI.Spacing.s)
            .background(Color.primaryBlue)
            .foregroundColor(.white)
            .cornerRadius(Constants.UI.CornerRadius.medium)
    }

    func secondaryButtonStyle() -> some View {
        self
            .padding(.horizontal, Constants.UI.Spacing.m)
            .padding(.vertical, Constants.UI.Spacing.s)
            .background(Color(NSColor.controlBackgroundColor))
            .cornerRadius(Constants.UI.CornerRadius.medium)
    }
}
