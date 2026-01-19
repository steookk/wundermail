import Foundation
import SwiftData

@Model
final class Account {
    @Attribute(.unique) var emailAddress: String
    var displayName: String?
    var profileImageURL: String?
    var lastSyncDate: Date?
    var lastHistoryId: String?

    init(
        emailAddress: String,
        displayName: String? = nil,
        profileImageURL: String? = nil,
        lastSyncDate: Date? = nil,
        lastHistoryId: String? = nil
    ) {
        self.emailAddress = emailAddress
        self.displayName = displayName
        self.profileImageURL = profileImageURL
        self.lastSyncDate = lastSyncDate
        self.lastHistoryId = lastHistoryId
    }
}
