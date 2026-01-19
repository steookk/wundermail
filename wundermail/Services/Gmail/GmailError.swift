import Foundation

enum GmailError: LocalizedError {
    case notAuthenticated
    case unauthorized
    case invalidResponse
    case networkError(Error)
    case rateLimited
    case serverError(Int)
    case parseError(String)
    case tokenExpired
    case invalidRequest(String)

    var errorDescription: String? {
        switch self {
        case .notAuthenticated:
            return "Not authenticated. Please sign in."
        case .unauthorized:
            return "Unauthorized. Please sign in again."
        case .invalidResponse:
            return "Invalid response from server."
        case .networkError(let error):
            return "Network error: \(error.localizedDescription)"
        case .rateLimited:
            return "Rate limited. Please try again later."
        case .serverError(let code):
            return "Server error: \(code)"
        case .parseError(let message):
            return "Parse error: \(message)"
        case .tokenExpired:
            return "Token expired. Please sign in again."
        case .invalidRequest(let message):
            return "Invalid request: \(message)"
        }
    }
}
