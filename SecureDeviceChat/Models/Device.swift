import Foundation

struct Device: Identifiable, Codable, Hashable {
    let id: String
    let fingerprint: String
    var name: String
    let certificate: Data?
    let registeredAt: Date
    var lastSeen: Date

    init(id: String = UUID().uuidString,
         fingerprint: String,
         name: String,
         certificate: Data? = nil,
         registeredAt: Date = Date(),
         lastSeen: Date = Date()) {
        self.id = id
        self.fingerprint = fingerprint
        self.name = name
        self.certificate = certificate
        self.registeredAt = registeredAt
        self.lastSeen = lastSeen
    }

    var fingerprintShort: String {
        String(fingerprint.prefix(8)) + "..."
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(fingerprint)
    }

    static func == (lhs: Device, rhs: Device) -> Bool {
        lhs.fingerprint == rhs.fingerprint
    }
}

struct DeviceRegistrationRequest: Codable {
    let fingerprint: String
    let name: String
    let certificate: String

    enum CodingKeys: String, CodingKey {
        case fingerprint
        case name
        case certificate
    }
}

struct DeviceRegistrationResponse: Codable {
    let id: String
    let success: Bool
    let message: String?
}

struct DeviceListResponse: Codable {
    let devices: [DeviceDTO]
}

struct DeviceDTO: Codable {
    let id: String
    let fingerprint: String
    let name: String
    let lastSeen: String
    let certificate: String?

    func toDevice() -> Device? {
        let dateFormatter = ISO8601DateFormatter()
        let date = dateFormatter.date(from: lastSeen) ?? Date()
        let certData = certificate.flatMap { Data(base64Encoded: $0) }

        return Device(
            id: id,
            fingerprint: fingerprint,
            name: name,
            certificate: certData,
            registeredAt: date,
            lastSeen: date
        )
    }
}
