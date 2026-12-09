import Foundation
import SwiftData

@Model
final class Feed {
    @Attribute(.unique) var id: UUID
    var title: String
    var colorHex: String
    var iconName: String
    var sortOrder: Int
    var isDefault: Bool
    /// Gmail category label (e.g. `CATEGORY_SOCIAL`) for feeds created automatically
    /// from Gmail's inbox categories. `nil` for "All Mail" and user-created feeds.
    var gmailCategoryLabel: String?

    @Relationship(deleteRule: .nullify, inverse: \Email.feed)
    var emails: [Email]

    init(
        id: UUID = UUID(),
        title: String,
        colorHex: String = "007AFF",
        iconName: String = "tray.fill",
        sortOrder: Int = 0,
        isDefault: Bool = false,
        gmailCategoryLabel: String? = nil
    ) {
        self.id = id
        self.title = title
        self.colorHex = colorHex
        self.iconName = iconName
        self.sortOrder = sortOrder
        self.isDefault = isDefault
        self.gmailCategoryLabel = gmailCategoryLabel
        self.emails = []
    }

    var gmailCategory: GmailCategory? {
        gmailCategoryLabel.flatMap(GmailCategory.init(rawValue:))
    }

    var sortedEmails: [Email] {
        emails.sorted {
            let date0 = $0.internalDate ?? .distantPast
            let date1 = $1.internalDate ?? .distantPast
            if date0 != date1 {
                return date0 > date1
            }
            // Secondary sort by gmailMessageId for stable ordering
            return $0.gmailMessageId < $1.gmailMessageId
        }
    }

    static func createDefaultFeed() -> Feed {
        Feed(
            title: "All Mail",
            colorHex: "8E8E93",
            iconName: "tray.fill",
            sortOrder: 0,
            isDefault: true
        )
    }

    static func createCategoryFeed(for category: GmailCategory, sortOrder: Int) -> Feed {
        Feed(
            title: category.displayName,
            colorHex: category.color,
            iconName: category.iconName,
            sortOrder: sortOrder,
            gmailCategoryLabel: category.rawValue
        )
    }
}
