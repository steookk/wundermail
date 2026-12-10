import Foundation

actor GmailService {
    #if DEBUG
    private let baseURL = "http://localhost:3001/gmail/v1"
    #else
    private let baseURL = "https://gmail.googleapis.com/gmail/v1"
    #endif
    private var accessToken: String
    private let session: URLSession

    // Rate limiting
    private var requestTimestamps: [Date] = []
    private let maxRequestsPerSecond = 10

    init(accessToken: String) {
        self.accessToken = accessToken
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30
        self.session = URLSession(configuration: config)
    }

    func updateAccessToken(_ token: String) {
        self.accessToken = token
    }

    // MARK: - Profile

    func getProfile() async throws -> GmailProfile {
        let url = URL(string: "\(baseURL)/users/me/profile")!
        return try await performRequest(url: url)
    }

    // MARK: - Messages

    func listMessages(
        labelIds: [String] = [],
        query: String? = nil,
        maxResults: Int = 50,
        pageToken: String? = nil
    ) async throws -> GmailMessageList {
        var components = URLComponents(string: "\(baseURL)/users/me/messages")!
        var queryItems: [URLQueryItem] = [
            URLQueryItem(name: "maxResults", value: String(maxResults))
        ]

        if !labelIds.isEmpty {
            for labelId in labelIds {
                queryItems.append(URLQueryItem(name: "labelIds", value: labelId))
            }
        }

        if let query = query {
            queryItems.append(URLQueryItem(name: "q", value: query))
        }

        if let pageToken = pageToken {
            queryItems.append(URLQueryItem(name: "pageToken", value: pageToken))
        }

        components.queryItems = queryItems

        return try await performRequest(url: components.url!)
    }

    func getMessage(id: String, format: String = "full") async throws -> GmailMessage {
        var components = URLComponents(string: "\(baseURL)/users/me/messages/\(id)")!
        components.queryItems = [
            URLQueryItem(name: "format", value: format)
        ]

        return try await performRequest(url: components.url!)
    }

    // MARK: - Threads

    func getThread(id: String, format: String = "full") async throws -> GmailThread {
        var components = URLComponents(string: "\(baseURL)/users/me/threads/\(id)")!
        components.queryItems = [
            URLQueryItem(name: "format", value: format)
        ]

        return try await performRequest(url: components.url!)
    }

    // MARK: - Modify

    func modifyMessage(
        id: String,
        addLabels: [String]? = nil,
        removeLabels: [String]? = nil
    ) async throws {
        let url = URL(string: "\(baseURL)/users/me/messages/\(id)/modify")!

        let body = GmailModifyRequest(
            addLabelIds: addLabels,
            removeLabelIds: removeLabels
        )

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(body)

        let _: GmailModifyResponse = try await performRequest(request: request)
    }

    /// Moves a message to the trash (Gmail deletes it for good after 30 days).
    func trashMessage(id: String) async throws {
        let url = URL(string: "\(baseURL)/users/me/messages/\(id)/trash")!

        var request = URLRequest(url: url)
        request.httpMethod = "POST"

        let _: GmailModifyResponse = try await performRequest(request: request)
    }

    // MARK: - Send

    func sendMessage(
        from: String,
        to: [String],
        cc: [String] = [],
        bcc: [String] = [],
        subject: String,
        body: String,
        inReplyTo: String? = nil,
        threadId: String? = nil
    ) async throws {
        let url = URL(string: "\(baseURL)/users/me/messages/send")!

        // Build RFC 2822 message
        var rawMessage = ""
        rawMessage += "From: \(from)\r\n"
        rawMessage += "To: \(to.joined(separator: ", "))\r\n"

        if !cc.isEmpty {
            rawMessage += "Cc: \(cc.joined(separator: ", "))\r\n"
        }

        if !bcc.isEmpty {
            rawMessage += "Bcc: \(bcc.joined(separator: ", "))\r\n"
        }

        rawMessage += "Subject: \(subject)\r\n"

        if let inReplyTo = inReplyTo {
            rawMessage += "In-Reply-To: \(inReplyTo)\r\n"
            rawMessage += "References: \(inReplyTo)\r\n"
        }

        rawMessage += "Content-Type: text/html; charset=utf-8\r\n"
        rawMessage += "\r\n"
        rawMessage += body

        // Base64url encode
        guard let messageData = rawMessage.data(using: .utf8) else {
            throw GmailError.invalidRequest("Failed to encode message")
        }

        let base64url = messageData.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")

        let sendRequest = GmailSendRequest(raw: base64url, threadId: threadId)

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(sendRequest)

        let _: GmailMessage = try await performRequest(request: request)
    }

    // MARK: - Labels

    func listLabels() async throws -> GmailLabelList {
        let url = URL(string: "\(baseURL)/users/me/labels")!
        return try await performRequest(url: url)
    }

    // MARK: - Attachments

    func getAttachment(messageId: String, attachmentId: String) async throws -> Data {
        let url = URL(string: "\(baseURL)/users/me/messages/\(messageId)/attachments/\(attachmentId)")!

        let response: [String: Any] = try await performRawRequest(url: url)

        guard let dataString = response["data"] as? String else {
            throw GmailError.parseError("Missing attachment data")
        }

        // Decode base64url
        let base64 = dataString
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")

        guard let data = Data(base64Encoded: base64) else {
            throw GmailError.parseError("Failed to decode attachment")
        }

        return data
    }

    // MARK: - Private Helpers

    private func performRequest<T: Decodable>(url: URL) async throws -> T {
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        return try await performRequest(request: request)
    }

    private func performRequest<T: Decodable>(request: URLRequest) async throws -> T {
        try await enforceRateLimit()

        var mutableRequest = request
        mutableRequest.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")

        #if DEBUG
        NSLog("🌐 [GmailService] Making request to: \(mutableRequest.url?.absoluteString ?? "unknown")")
        NSLog("🔑 [GmailService] Authorization: Bearer \(accessToken.prefix(20))...")
        #endif

        let (data, response) = try await session.data(for: mutableRequest)

        #if DEBUG
        NSLog("📥 [GmailService] Received response, status: \((response as? HTTPURLResponse)?.statusCode ?? -1)")
        NSLog("📊 [GmailService] Data size: \(data.count) bytes")
        if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 {
            if let jsonString = String(data: data, encoding: .utf8) {
                NSLog("📋 [GmailService] Response preview: \(String(jsonString.prefix(200)))")
            }
        }
        #endif

        guard let httpResponse = response as? HTTPURLResponse else {
            throw GmailError.invalidResponse
        }

        switch httpResponse.statusCode {
        case 200...299:
            do {
                let decoded = try JSONDecoder().decode(T.self, from: data)
                #if DEBUG
                NSLog("✅ [GmailService] Successfully decoded response")
                #endif
                return decoded
            } catch {
                #if DEBUG
                NSLog("❌ [GmailService] JSON decode error: \(error)")
                #endif
                throw error
            }
        case 401:
            throw GmailError.unauthorized
        case 429:
            throw GmailError.rateLimited
        case 500...599:
            throw GmailError.serverError(httpResponse.statusCode)
        default:
            throw GmailError.serverError(httpResponse.statusCode)
        }
    }

    private func performRawRequest(url: URL) async throws -> [String: Any] {
        try await enforceRateLimit()

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")

        let (data, response) = try await session.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw GmailError.invalidResponse
        }

        guard httpResponse.statusCode == 200 else {
            if httpResponse.statusCode == 401 {
                throw GmailError.unauthorized
            }
            throw GmailError.serverError(httpResponse.statusCode)
        }

        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw GmailError.parseError("Invalid JSON response")
        }

        return json
    }

    private func enforceRateLimit() async throws {
        // Clean old timestamps
        let now = Date()
        requestTimestamps = requestTimestamps.filter { now.timeIntervalSince($0) < 1.0 }

        // Check rate limit
        if requestTimestamps.count >= maxRequestsPerSecond {
            // Wait until oldest request is 1 second old
            if let oldest = requestTimestamps.first {
                let waitTime = 1.0 - now.timeIntervalSince(oldest)
                if waitTime > 0 {
                    try await Task.sleep(nanoseconds: UInt64(waitTime * 1_000_000_000))
                }
            }
        }

        requestTimestamps.append(Date())
    }
}
