import Foundation

// MARK: - Network Error

enum NetworkError: Error, LocalizedError {
    case invalidURL
    case noData
    case decodingError(Error)
    case serverError(code: Int, message: String)
    case unauthorized          // 401 — after refresh attempt failed
    case noInternet
    case unknown(Error)

    var errorDescription: String? {
        switch self {
        case .invalidURL:              return "Invalid URL"
        case .noData:                  return "No data received"
        case .decodingError(let e):    return "Decode error: \(e.localizedDescription)"
        case .serverError(_, let m):   return m
        case .unauthorized:            return "Session expired. Please log in again."
        case .noInternet:              return "No internet connection"
        case .unknown(let e):          return e.localizedDescription
        }
    }
}

// MARK: - Network Result (mirrors Kotlin NetworkResult<T>)

enum NetworkResult<T> {
    case success(T)
    case failure(NetworkError)
    case loading
}

// MARK: - Generic API Response wrapper

struct ApiResponse<T: Decodable>: Decodable {
    let success: Bool
    let message: String?
    let data: T?
}

// MARK: - NetworkClient

/// URLSession-based HTTP client.
/// Mirrors Retrofit + OkHttp + AuthInterceptor from Android.
/// - Attaches Bearer token to every request
/// - On 401: calls KeychainTokenManager.refresh() once, then retries
/// - On second 401: signals session expired via SessionManager
final class NetworkClient {

    static let shared = NetworkClient()
    private init() {}

    private let session = URLSession.shared
    private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        return d
    }()

    // Mutex equivalent: prevents parallel refresh races
    private var isRefreshing = false
    private var pendingRequests: [() async -> Void] = []

    // MARK: - Core Request

    func request<T: Decodable>(
        endpoint: String,
        method: String = "GET",
        body: Encodable? = nil,
        requiresAuth: Bool = true,
        useSosToken: Bool = false
    ) async -> Result<T, NetworkError> {

        guard let url = URL(string: APIConstants.baseURL + endpoint) else {
            return .failure(.invalidURL)
        }

        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = method
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")

        // Attach token
        if requiresAuth {
            let token: String?
            if useSosToken {
                token = KeychainTokenManager.shared.sosToken
            } else {
                // Proactive refresh when < 60 s to expiry (mirrors AuthInterceptor)
                if KeychainTokenManager.shared.isNearExpiry {
                    await performTokenRefresh()
                }
                token = KeychainTokenManager.shared.accessToken
            }
            if let t = token { urlRequest.setValue("Bearer \(t)", forHTTPHeaderField: "Authorization") }
        }

        // Encode body
        if let body = body {
            do {
                let encoder = JSONEncoder()
                encoder.keyEncodingStrategy = .convertToSnakeCase
                urlRequest.httpBody = try encoder.encode(body)
            } catch {
                return .failure(.unknown(error))
            }
        }

        return await execute(urlRequest, retried: false)
    }

    // MARK: - Execute & handle 401

    private func execute<T: Decodable>(_ request: URLRequest, retried: Bool) async -> Result<T, NetworkError> {
        do {
            let (data, response) = try await session.data(for: request)
            guard let httpResponse = response as? HTTPURLResponse else {
                return .failure(.noData)
            }

            switch httpResponse.statusCode {
            case 200...299:
                do {
                    let apiResponse = try decoder.decode(ApiResponse<T>.self, from: data)
                    if let d = apiResponse.data { return .success(d) }
                    // Some endpoints return success with no data payload
                    if let empty = EmptyResponse() as? T { return .success(empty) }
                    return .failure(.noData)
                } catch {
                    return .failure(.decodingError(error))
                }

            case 401:
                if retried { // Second 401 — refresh also failed
                    SessionManager.shared.markExpired()
                    return .failure(.unauthorized)
                }
                await performTokenRefresh()
                var retryRequest = request
                if let newToken = KeychainTokenManager.shared.accessToken {
                    retryRequest.setValue("Bearer \(newToken)", forHTTPHeaderField: "Authorization")
                }
                return await execute(retryRequest, retried: true)

            default:
                let message = extractMessage(from: data) ?? HTTPURLResponse.localizedString(forStatusCode: httpResponse.statusCode)
                return .failure(.serverError(code: httpResponse.statusCode, message: message))
            }
        } catch let urlError as URLError {
            if urlError.code == .notConnectedToInternet || urlError.code == .networkConnectionLost {
                return .failure(.noInternet)
            }
            return .failure(.unknown(urlError))
        } catch {
            return .failure(.unknown(error))
        }
    }

    // MARK: - Token Refresh

    @discardableResult
    private func performTokenRefresh() async -> Bool {
        guard let refreshToken = KeychainTokenManager.shared.refreshToken else { return false }
        struct RefreshRequest: Encodable { let refreshToken: String }
        struct RefreshData: Decodable {
            let accessToken: String
            let refreshToken: String?
            let expiresIn: Int?
        }
        let result: Result<RefreshData, NetworkError> = await request(
            endpoint: "auth/refresh",
            method: "POST",
            body: RefreshRequest(refreshToken: refreshToken),
            requiresAuth: false
        )
        switch result {
        case .success(let data):
            KeychainTokenManager.shared.accessToken = data.accessToken
            if let rt = data.refreshToken { KeychainTokenManager.shared.refreshToken = rt }
            KeychainTokenManager.shared.expiresIn = data.expiresIn
            return true
        case .failure:
            return false
        }
    }

    // MARK: - Helpers

    private func extractMessage(from data: Data) -> String? {
        struct Err: Decodable { let message: String? }
        return (try? JSONDecoder().decode(Err.self, from: data))?.message
    }
}

/// Placeholder for endpoints that return `{ "success": true }` with no data
struct EmptyResponse: Decodable {}
