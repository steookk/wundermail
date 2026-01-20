import Foundation
import SwiftData

@Model
final class EmailThread {
    @Attribute(.unique) var threadId: String
    var lastMessageDate: Date?
    var messageCount: Int
    var subject: String?

    @Relationship(deleteRule: .nullify, inverse: \Email.thread)
    var emails: [Email]

    init(
        threadId: String,
        lastMessageDate: Date? = nil,
        messageCount: Int = 0,
        subject: String? = nil
    ) {
        self.threadId = threadId
        self.lastMessageDate = lastMessageDate
        self.messageCount = messageCount
        self.subject = subject
        self.emails = []
    }

    var sortedEmails: [Email] {
        emails.sorted {
            let date0 = $0.internalDate ?? .distantPast
            let date1 = $1.internalDate ?? .distantPast
            if date0 != date1 {
                return date0 < date1
            }
            // Secondary sort by gmailMessageId for stable ordering
            return $0.gmailMessageId < $1.gmailMessageId
        }
    }

    var latestEmail: Email? {
        sortedEmails.last
    }

    var isMultiMessage: Bool {
        messageCount > 1
    }
}
