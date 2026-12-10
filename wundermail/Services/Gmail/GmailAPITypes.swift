import Foundation

// MARK: - Profile Response
struct GmailProfile: Codable {
    let emailAddress: String
    let messagesTotal: Int?
    let threadsTotal: Int?
    let historyId: String?
    let displayName: String?

    enum CodingKeys: String, CodingKey {
        case emailAddress
        case messagesTotal
        case threadsTotal
        case historyId
        case displayName
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        emailAddress = try container.decode(String.self, forKey: .emailAddress)
        messagesTotal = try container.decodeIfPresent(Int.self, forKey: .messagesTotal)
        threadsTotal = try container.decodeIfPresent(Int.self, forKey: .threadsTotal)
        historyId = try container.decodeIfPresent(String.self, forKey: .historyId)
        displayName = try container.decodeIfPresent(String.self, forKey: .displayName)
    }
}

// MARK: - Message List Response
struct GmailMessageList: Codable {
    let messages: [GmailMessageInfo]?
    let nextPageToken: String?
    let resultSizeEstimate: Int?
}

struct GmailMessageInfo: Codable {
    let id: String
    let threadId: String
}

// MARK: - Full Message Response
struct GmailMessage: Codable {
    let id: String
    let threadId: String
    let labelIds: [String]?
    let snippet: String?
    let historyId: String?
    let internalDate: String?
    let payload: GmailPayload?
    let sizeEstimate: Int?
}

struct GmailPayload: Codable {
    let partId: String?
    let mimeType: String?
    let filename: String?
    let headers: [GmailHeader]?
    let body: GmailBody?
    let parts: [GmailPayload]?
}

struct GmailHeader: Codable {
    let name: String
    let value: String
}

struct GmailBody: Codable {
    let attachmentId: String?
    let size: Int?
    let data: String?
}

// MARK: - Thread Response
struct GmailThread: Codable {
    let id: String
    let historyId: String?
    let messages: [GmailMessage]?
}

// MARK: - Modify Request/Response
struct GmailModifyRequest: Codable {
    let addLabelIds: [String]?
    let removeLabelIds: [String]?
}

struct GmailModifyResponse: Codable {
    let id: String
    let threadId: String
    let labelIds: [String]?
}

// MARK: - Send Message Request
struct GmailSendRequest: Codable {
    let raw: String
    /// Adds the message to an existing conversation (for replies).
    var threadId: String? = nil
}

// MARK: - OAuth Token Response
struct OAuthTokenResponse: Codable {
    let accessToken: String
    let tokenType: String
    let expiresIn: Int
    let refreshToken: String?
    let scope: String?

    enum CodingKeys: String, CodingKey {
        case accessToken = "access_token"
        case tokenType = "token_type"
        case expiresIn = "expires_in"
        case refreshToken = "refresh_token"
        case scope
    }
}

// MARK: - Stored Tokens
struct StoredTokens: Codable {
    let accessToken: String
    let refreshToken: String?
    let expiresAt: Date?
}

// MARK: - Labels
struct GmailLabel: Codable {
    let id: String
    let name: String
    let type: String?
    let messageListVisibility: String?
    let labelListVisibility: String?
}

struct GmailLabelList: Codable {
    let labels: [GmailLabel]?
}
