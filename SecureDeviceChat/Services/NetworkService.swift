import Foundation

class NetworkService {
    static let shared = NetworkService()

    private var baseURL: String {
        UserDefaults.standard.string(forKey: "serverURL") ?? "http://localhost:8080"
    }

    private let session: URLSession

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 60
        session = URLSession(configuration: config)
    }

    func setServerURL(_ url: String) {
        UserDefaults.standard.set(url, forKey: "serverURL")
    }

    // MARK: - Device Registration

    func registerDevice(fingerprint: String, name: String, certificate: String) async throws -> DeviceRegistrationResponse {
        let url = URL(string: "\(baseURL)/api/devices/register")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body = DeviceRegistrationRequest(
            fingerprint: fingerprint,
            name: name,
            certificate: certificate
        )

        request.httpBody = try JSONEncoder().encode(body)

        let (data, response) = try await session.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw NetworkError.invalidResponse
        }

        guard httpResponse.statusCode == 200 || httpResponse.statusCode == 201 else {
            throw NetworkError.serverError(httpResponse.statusCode)
        }

        return try JSONDecoder().decode(DeviceRegistrationResponse.self, from: data)
    }

    // MARK: - Device List

    func fetchDevices() async throws -> [Device] {
        let url = URL(string: "\(baseURL)/api/devices")!
        var request = URLRequest(url: url)
        request.httpMethod = "GET"

        let (data, response) = try await session.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw NetworkError.invalidResponse
        }

        guard httpResponse.statusCode == 200 else {
            throw NetworkError.serverError(httpResponse.statusCode)
        }

        let deviceResponse = try JSONDecoder().decode(DeviceListResponse.self, from: data)
        return deviceResponse.devices.compactMap { $0.toDevice() }
    }

    // MARK: - Get Device Certificate

    func fetchDeviceCertificate(deviceId: String) async throws -> Data {
        let url = URL(string: "\(baseURL)/api/devices/\(deviceId)/certificate")!
        var request = URLRequest(url: url)
        request.httpMethod = "GET"

        let (data, response) = try await session.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw NetworkError.invalidResponse
        }

        guard httpResponse.statusCode == 200 else {
            throw NetworkError.serverError(httpResponse.statusCode)
        }

        struct CertificateResponse: Codable {
            let certificate: String
        }

        let certResponse = try JSONDecoder().decode(CertificateResponse.self, from: data)
        guard let certData = Data(base64Encoded: certResponse.certificate) else {
            throw NetworkError.invalidData
        }

        return certData
    }

    // MARK: - Health Check

    func checkServerConnection() async -> Bool {
        let url = URL(string: "\(baseURL)/api/health")!
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 5

        do {
            let (_, response) = try await session.data(for: request)
            guard let httpResponse = response as? HTTPURLResponse else {
                return false
            }
            return httpResponse.statusCode == 200
        } catch {
            return false
        }
    }

    // MARK: - Check Device Registration

    func checkDeviceRegistration(fingerprint: String) async -> (registered: Bool, deviceId: String?) {
        let encodedFingerprint = fingerprint.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? fingerprint
        let url = URL(string: "\(baseURL)/api/devices/by-fingerprint/\(encodedFingerprint)")!
        var request = URLRequest(url: url)
        request.httpMethod = "GET"

        do {
            let (data, response) = try await session.data(for: request)
            guard let httpResponse = response as? HTTPURLResponse else {
                return (false, nil)
            }

            if httpResponse.statusCode == 200 {
                struct DeviceResponse: Codable {
                    let id: String
                    let fingerprint: String
                    let name: String
                    let lastSeen: String
                }
                let deviceResponse = try JSONDecoder().decode(DeviceResponse.self, from: data)
                return (true, deviceResponse.id)
            } else if httpResponse.statusCode == 404 {
                return (false, nil)
            }
            return (false, nil)
        } catch {
            return (false, nil)
        }
    }
}

enum NetworkError: LocalizedError {
    case invalidResponse
    case serverError(Int)
    case invalidData
    case connectionFailed

    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            return "Invalid server response"
        case .serverError(let code):
            return "Server error: \(code)"
        case .invalidData:
            return "Invalid data received"
        case .connectionFailed:
            return "Failed to connect to server"
        }
    }
}
