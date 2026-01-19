import Foundation

enum GmailMessageParser {

    static func parseMessage(_ message: GmailMessage) -> Email {
        let headers = parseHeaders(message.payload?.headers ?? [])

        // Parse date
        var internalDate: Date?
        if let dateString = message.internalDate {
            if let timestamp = Double(dateString) {
                internalDate = Date(timeIntervalSince1970: timestamp / 1000)
            }
        }

        // Parse body
        let (plainText, html) = parseBody(message.payload)

        // Parse attachments
        let attachmentData = parseAttachments(message.payload)

        // Determine if read/starred
        let labelIds = message.labelIds ?? []
        let isRead = !labelIds.contains("UNREAD")
        let isStarred = labelIds.contains("STARRED")

        let email = Email(
            gmailMessageId: message.id,
            threadId: message.threadId,
            historyId: message.historyId,
            snippet: message.snippet,
            internalDate: internalDate,
            fromAddress: headers.fromAddress,
            fromName: headers.fromName,
            toAddresses: headers.toAddresses,
            ccAddresses: headers.ccAddresses,
            bccAddresses: headers.bccAddresses,
            subject: headers.subject,
            replyTo: headers.replyTo,
            bodyPlainText: plainText,
            bodyHTML: html,
            isStarred: isStarred,
            isRead: isRead,
            labelIds: labelIds
        )

        // Add attachments
        for attachment in attachmentData {
            let att = Attachment(
                filename: attachment.filename,
                mimeType: attachment.mimeType,
                size: Int64(attachment.size),
                gmailAttachmentId: attachment.attachmentId
            )
            email.attachments.append(att)
        }

        return email
    }

    private struct ParsedHeaders {
        var fromAddress: String?
        var fromName: String?
        var toAddresses: [String] = []
        var ccAddresses: [String] = []
        var bccAddresses: [String] = []
        var subject: String?
        var replyTo: String?
    }

    private static func parseHeaders(_ headers: [GmailHeader]) -> ParsedHeaders {
        var parsed = ParsedHeaders()

        for header in headers {
            switch header.name.lowercased() {
            case "from":
                let (name, address) = parseEmailAddress(header.value)
                parsed.fromName = name
                parsed.fromAddress = address
            case "to":
                parsed.toAddresses = parseEmailAddressList(header.value)
            case "cc":
                parsed.ccAddresses = parseEmailAddressList(header.value)
            case "bcc":
                parsed.bccAddresses = parseEmailAddressList(header.value)
            case "subject":
                parsed.subject = header.value
            case "reply-to":
                parsed.replyTo = header.value
            default:
                break
            }
        }

        return parsed
    }

    private static func parseEmailAddress(_ value: String) -> (name: String?, address: String?) {
        // Handle formats like: "John Doe <john@example.com>" or "john@example.com"
        let trimmed = value.trimmingCharacters(in: .whitespaces)

        if let openAngle = trimmed.firstIndex(of: "<"),
           let closeAngle = trimmed.firstIndex(of: ">") {
            let name = String(trimmed[..<openAngle]).trimmingCharacters(in: .whitespaces).trimmingCharacters(in: CharacterSet(charactersIn: "\""))
            let address = String(trimmed[trimmed.index(after: openAngle)..<closeAngle])
            return (name.isEmpty ? nil : name, address)
        }

        return (nil, trimmed)
    }

    private static func parseEmailAddressList(_ value: String) -> [String] {
        // Split by comma and extract email addresses
        return value.components(separatedBy: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .compactMap { parseEmailAddress($0).address }
    }

    private static func parseBody(_ payload: GmailPayload?) -> (plainText: String?, html: String?) {
        guard let payload = payload else { return (nil, nil) }

        var plainText: String?
        var html: String?

        // Check if this is a simple message
        if let body = payload.body, let data = body.data {
            let decoded = decodeBase64URL(data)
            if payload.mimeType == "text/plain" {
                plainText = decoded
            } else if payload.mimeType == "text/html" {
                html = decoded
            }
        }

        // Check parts recursively
        if let parts = payload.parts {
            for part in parts {
                let (partPlain, partHtml) = parseBody(part)
                if plainText == nil { plainText = partPlain }
                if html == nil { html = partHtml }
            }
        }

        return (plainText, html)
    }

    private struct AttachmentInfo {
        let attachmentId: String
        let filename: String
        let mimeType: String
        let size: Int
    }

    private static func parseAttachments(_ payload: GmailPayload?) -> [AttachmentInfo] {
        guard let payload = payload else { return [] }

        var attachments: [AttachmentInfo] = []

        // Check if this part is an attachment
        if let filename = payload.filename, !filename.isEmpty,
           let body = payload.body,
           let attachmentId = body.attachmentId {
            attachments.append(AttachmentInfo(
                attachmentId: attachmentId,
                filename: filename,
                mimeType: payload.mimeType ?? "application/octet-stream",
                size: body.size ?? 0
            ))
        }

        // Check parts recursively
        if let parts = payload.parts {
            for part in parts {
                attachments.append(contentsOf: parseAttachments(part))
            }
        }

        return attachments
    }

    private static func decodeBase64URL(_ string: String) -> String? {
        var base64 = string
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")

        // Add padding if needed
        let remainder = base64.count % 4
        if remainder > 0 {
            base64 += String(repeating: "=", count: 4 - remainder)
        }

        guard let data = Data(base64Encoded: base64) else { return nil }
        return String(data: data, encoding: .utf8)
    }
}
