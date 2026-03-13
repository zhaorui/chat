import Foundation

struct Certificate {
    let data: Data
    let fingerprint: String
    let privateKey: SecKey
    let publicKey: SecKey
    let commonName: String
    let validFrom: Date
    let validTo: Date

    var isValid: Bool {
        let now = Date()
        return now >= validFrom && now <= validTo
    }

    var isExpired: Bool {
        Date() > validTo
    }

    var daysUntilExpiry: Int {
        let calendar = Calendar.current
        let components = calendar.dateComponents([.day], from: Date(), to: validTo)
        return components.day ?? 0
    }

    var base64Encoded: String {
        data.base64EncodedString()
    }

    var fingerprintGrouped: String {
        var result = ""
        for (index, char) in fingerprint.enumerated() {
            if index > 0 && index % 8 == 0 {
                result += "\n"
            }
            result.append(char)
        }
        return result
    }
}
