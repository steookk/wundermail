import Foundation

/// The emails of one conversation that sit in a single feed column.
///
/// A Gmail thread can be split across columns (Gmail categorized a reply
/// differently, or the user dragged one message elsewhere). Each column only
/// stacks, counts and acts on its own share of the thread, so this is a plain
/// value built from the column's emails rather than the shared `EmailThread`.
struct FeedThreadGroup: Identifiable {
    /// The Gmail thread ID, or the message ID for an email without a thread.
    let id: String
    /// This column's emails in the conversation, oldest first.
    let emails: [Email]

    var latestEmail: Email? { emails.last }
    var lastMessageDate: Date? { latestEmail?.internalDate }
    var isMultiMessage: Bool { emails.count > 1 }
    var subject: String? { emails.first?.subject ?? latestEmail?.subject }

    /// Groups `emails` by conversation, newest conversation first.
    static func group(_ emails: [Email]) -> [FeedThreadGroup] {
        Dictionary(grouping: emails) { $0.threadId ?? $0.gmailMessageId }
            .map { id, emails in
                FeedThreadGroup(id: id, emails: emails.sorted(by: Email.chronological))
            }
            .sorted {
                let date0 = $0.lastMessageDate ?? .distantPast
                let date1 = $1.lastMessageDate ?? .distantPast
                if date0 != date1 { return date0 > date1 }
                // Stable secondary order so equal dates don't reshuffle
                return $0.id < $1.id
            }
    }
}

extension Email {
    /// Oldest first, with the message ID as a tie-breaker for a stable order.
    static func chronological(_ lhs: Email, _ rhs: Email) -> Bool {
        let date0 = lhs.internalDate ?? .distantPast
        let date1 = rhs.internalDate ?? .distantPast
        if date0 != date1 { return date0 < date1 }
        return lhs.gmailMessageId < rhs.gmailMessageId
    }
}
