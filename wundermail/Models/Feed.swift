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
    var activeCategoryFilter: String?

    @Relationship(deleteRule: .nullify, inverse: \Email.feed)
    var emails: [Email]

    init(
        id: UUID = UUID(),
        title: String,
        colorHex: String = "007AFF",
        iconName: String = "tray.fill",
        sortOrder: Int = 0,
        isDefault: Bool = false,
        activeCategoryFilter: String? = nil
    ) {
        self.id = id
        self.title = title
        self.colorHex = colorHex
        self.iconName = iconName
        self.sortOrder = sortOrder
        self.isDefault = isDefault
        self.activeCategoryFilter = activeCategoryFilter
        self.emails = []
    }

    var filteredEmails: [Email] {
        guard let filter = activeCategoryFilter else {
            return emails
        }
        return emails.filter { $0.labelIds.contains(filter) }
    }

    var sortedEmails: [Email] {
        filteredEmails.sorted {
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
}
