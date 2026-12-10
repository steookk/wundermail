import Foundation
import SwiftData

@Model
final class Email {
    @Attribute(.unique) var gmailMessageId: String
    var threadId: String?
    var historyId: String?
    var snippet: String?
    var internalDate: Date?

    // Parsed headers
    var fromAddress: String?
    var fromName: String?
    private var toAddressesData: Data?
    private var ccAddressesData: Data?
    private var bccAddressesData: Data?
    var subject: String?
    var replyTo: String?

    // Body content
    var bodyPlainText: String?
    var bodyHTML: String?

    // State
    var isStarred: Bool
    var isRead: Bool
    private var labelIdsData: Data?

    // Computed properties for array access
    var toAddresses: [String] {
        get { (try? JSONDecoder().decode([String].self, from: toAddressesData ?? Data())) ?? [] }
        set { toAddressesData = try? JSONEncoder().encode(newValue) }
    }

    var ccAddresses: [String] {
        get { (try? JSONDecoder().decode([String].self, from: ccAddressesData ?? Data())) ?? [] }
        set { ccAddressesData = try? JSONEncoder().encode(newValue) }
    }

    var bccAddresses: [String] {
        get { (try? JSONDecoder().decode([String].self, from: bccAddressesData ?? Data())) ?? [] }
        set { bccAddressesData = try? JSONEncoder().encode(newValue) }
    }

    var labelIds: [String] {
        get { (try? JSONDecoder().decode([String].self, from: labelIdsData ?? Data())) ?? [] }
        set { labelIdsData = try? JSONEncoder().encode(newValue) }
    }

    // Feed assignment
    var feedId: UUID?

    // Relationships
    var thread: EmailThread?
    @Relationship var feed: Feed?
    @Relationship(deleteRule: .cascade, inverse: \Attachment.email)
    var attachments: [Attachment]

    init(
        gmailMessageId: String,
        threadId: String? = nil,
        historyId: String? = nil,
        snippet: String? = nil,
        internalDate: Date? = nil,
        fromAddress: String? = nil,
        fromName: String? = nil,
        toAddresses: [String] = [],
        ccAddresses: [String] = [],
        bccAddresses: [String] = [],
        subject: String? = nil,
        replyTo: String? = nil,
        bodyPlainText: String? = nil,
        bodyHTML: String? = nil,
        isStarred: Bool = false,
        isRead: Bool = false,
        labelIds: [String] = [],
        feedId: UUID? = nil
    ) {
        self.gmailMessageId = gmailMessageId
        self.threadId = threadId
        self.historyId = historyId
        self.snippet = snippet
        self.internalDate = internalDate
        self.fromAddress = fromAddress
        self.fromName = fromName
        self.toAddressesData = try? JSONEncoder().encode(toAddresses)
        self.ccAddressesData = try? JSONEncoder().encode(ccAddresses)
        self.bccAddressesData = try? JSONEncoder().encode(bccAddresses)
        self.subject = subject
        self.replyTo = replyTo
        self.bodyPlainText = bodyPlainText
        self.bodyHTML = bodyHTML
        self.isStarred = isStarred
        self.isRead = isRead
        self.labelIdsData = try? JSONEncoder().encode(labelIds)
        self.feedId = feedId
        self.attachments = []
    }

    var senderDisplayName: String {
        fromName ?? fromAddress ?? "Unknown"
    }

    var hasAttachments: Bool {
        !attachments.isEmpty
    }

    /// The Gmail inbox category (tab) this email belongs to, if any.
    /// Accounts with categories turned off don't carry these labels.
    var category: GmailCategory? {
        let labels = labelIds
        return GmailCategory.allCases.first { labels.contains($0.rawValue) }
    }

    /// Sent by the user. Gmail labels mail you send `SENT` and never `INBOX`.
    var isSent: Bool {
        labelIds.contains("SENT")
    }

    /// In the trash. Deleted emails stay visible, crossed out.
    var isTrashed: Bool {
        labelIds.contains("TRASH")
    }

    /// Received mail that was archived: no longer in the inbox, and not sent or deleted.
    var isArchived: Bool {
        let labels = labelIds
        return !labels.contains("INBOX") && !labels.contains("SENT")
            && !labels.contains("TRASH") && !labels.contains("DRAFT")
    }

    var isUserRecipient: Bool {
        // This would be set based on the current user's email address
        false
    }
}

/// Gmail's inbox categories, exposed by the Gmail API as system labels.
/// See https://developers.google.com/gmail/api/guides/labels
/// Note that the "Primary" tab is the `CATEGORY_PERSONAL` label.
enum GmailCategory: String, CaseIterable, Identifiable {
    case primary = "CATEGORY_PERSONAL"
    case social = "CATEGORY_SOCIAL"
    case promotions = "CATEGORY_PROMOTIONS"
    case updates = "CATEGORY_UPDATES"
    case forums = "CATEGORY_FORUMS"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .primary: return "Primary"
        case .social: return "Social"
        case .promotions: return "Promotions"
        case .updates: return "Updates"
        case .forums: return "Forums"
        }
    }

    var iconName: String {
        switch self {
        case .primary: return "person.fill"
        case .social: return "bubble.left.and.bubble.right.fill"
        case .promotions: return "cart.fill"
        case .updates: return "megaphone.fill"
        case .forums: return "person.3.fill"
        }
    }

    var color: String {
        switch self {
        case .primary: return "007AFF"
        case .social: return "AF52DE"
        case .promotions: return "34C759"
        case .updates: return "FF9500"
        case .forums: return "5856D6"
        }
    }
}
