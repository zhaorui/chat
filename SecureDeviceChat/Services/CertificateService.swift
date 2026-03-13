import Foundation
import Security
import CryptoKit

class CertificateService {
    static let shared = CertificateService()

    private let keychainService = KeychainService.shared
    private(set) var currentCertificate: Certificate?
    private(set) var currentFingerprint: String?

    var isCertificateAvailable: Bool {
        currentCertificate != nil
    }

    private init() {
        loadExistingCertificate()
    }

    private func loadExistingCertificate() {
        if let certData = keychainService.loadCertificate(),
           let privateKey = keychainService.loadPrivateKey() {
            let fingerprint = generateFingerprint(from: certData)
            currentFingerprint = fingerprint

            currentCertificate = Certificate(
                data: certData,
                fingerprint: fingerprint,
                privateKey: privateKey,
                publicKey: SecKeyCopyPublicKey(privateKey)!,
                commonName: getDeviceName(),
                validFrom: Date(),
                validTo: Calendar.current.date(byAdding: .year, value: 1, to: Date())!
            )
        }
    }

    func generateCertificate() throws -> Certificate {
        let deviceName = getDeviceName()

        // Generate private key
        let privateKey = try generatePrivateKey()
        guard let publicKey = SecKeyCopyPublicKey(privateKey) else {
            throw CertificateError.keyGenerationFailed
        }

        // Create certificate
        let certData = try createSelfSignedCertificate(
            privateKey: privateKey,
            publicKey: publicKey,
            commonName: deviceName
        )

        // Calculate fingerprint
        let fingerprint = generateFingerprint(from: certData)

        // Store in keychain
        try keychainService.saveCertificate(certData)
        try keychainService.savePrivateKey(privateKey)

        let certificate = Certificate(
            data: certData,
            fingerprint: fingerprint,
            privateKey: privateKey,
            publicKey: publicKey,
            commonName: deviceName,
            validFrom: Date(),
            validTo: Calendar.current.date(byAdding: .year, value: 1, to: Date())!
        )

        currentCertificate = certificate
        currentFingerprint = fingerprint

        return certificate
    }

    private func generatePrivateKey() throws -> SecKey {
        let attributes: [String: Any] = [
            kSecAttrKeyType as String: kSecAttrKeyTypeECSECPrimeRandom,
            kSecAttrKeySizeInBits as String: 256,
            kSecPrivateKeyAttrs as String: [
                kSecAttrIsPermanent as String: false
            ]
        ]

        var error: Unmanaged<CFError>?
        guard let privateKey = SecKeyCreateRandomKey(attributes as CFDictionary, &error) else {
            throw CertificateError.keyGenerationFailed
        }

        return privateKey
    }

    private func createSelfSignedCertificate(privateKey: SecKey, publicKey: SecKey, commonName: String) throws -> Data {
        // Create certificate using SecCertificateCreateWithData
        // For a proper implementation, we'd use OpenSSL or create a proper X.509 certificate
        // Here we'll create a simplified version that stores the public key data

        let publicKeyData = SecKeyCopyExternalRepresentation(publicKey, nil)! as Data

        // Create a simple certificate structure
        var certData = Data()

        // Add version
        var version: UInt8 = 2
        certData.append(&version, count: 1)

        // Add serial number (random)
        var serial = UInt64.random(in: 1...UInt64.max)
        withUnsafeBytes(of: &serial) { certData.append(contentsOf: $0) }

        // Add common name
        let nameData = commonName.data(using: .utf8)!
        var nameLength = UInt16(nameData.count)
        withUnsafeBytes(of: &nameLength) { certData.append(contentsOf: $0) }
        certData.append(nameData)

        // Add public key
        var keyLength = UInt16(publicKeyData.count)
        withUnsafeBytes(of: &keyLength) { certData.append(contentsOf: $0) }
        certData.append(publicKeyData)

        // Add timestamp
        var timestamp = UInt64(Date().timeIntervalSince1970)
        withUnsafeBytes(of: &timestamp) { certData.append(contentsOf: $0) }

        return certData
    }

    func generateFingerprint(from certData: Data) -> String {
        let hash = SHA256.hash(data: certData)
        return hash.compactMap { String(format: "%02x", $0) }.joined()
    }

    private func getDeviceName() -> String {
        Host.current().localizedName ?? "Unknown Device"
    }

    func getCertificateForTransfer() -> String? {
        currentCertificate?.base64Encoded
    }

    func verifyCertificate(_ certData: Data, againstTrust trust: SecTrust) -> Bool {
        // In a full implementation, this would verify the certificate chain
        let fingerprint = generateFingerprint(from: certData)
        return fingerprint == currentFingerprint
    }

    func deleteCertificate() throws {
        keychainService.deleteCertificate()
        keychainService.deletePrivateKey()
        currentCertificate = nil
        currentFingerprint = nil
    }
}

enum CertificateError: LocalizedError {
    case keyGenerationFailed
    case certificateCreationFailed
    case certificateNotFound
    case invalidCertificate
    case storageFailed

    var errorDescription: String? {
        switch self {
        case .keyGenerationFailed:
            return "Failed to generate cryptographic key"
        case .certificateCreationFailed:
            return "Failed to create certificate"
        case .certificateNotFound:
            return "Certificate not found"
        case .invalidCertificate:
            return "Invalid certificate"
        case .storageFailed:
            return "Failed to store certificate"
        }
    }
}
