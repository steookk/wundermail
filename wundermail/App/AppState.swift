import SwiftUI
import SwiftData
import Combine

@MainActor
final class AppState: ObservableObject {
    @Published var isAuthenticated = false
    @Published var currentAccount: Account?
    @Published var isLoading = false
    @Published var showComposeWindow = false
    @Published var selectedEmailId: String?
    @Published var searchText = ""
    @Published var errorMessage: String?

    private var gmailService: GmailService?
    private var isSyncing = false
    private let authenticator = GmailAuthenticator()

    #if DEBUG
    /// Mock token for DEBUG builds - the mock server accepts tokens matching `mock_token_*`
    private static let debugMockToken = "mock_token_debug"
    #endif

    init() {
        Task {
            await checkAuthenticationStatus()
        }
    }

    func checkAuthenticationStatus() async {
        #if DEBUG
        // In DEBUG builds, automatically authenticate with mock token
        // This bypasses the sign-in screen and uses the mock Gmail API server
        NSLog("🔧 [AppState] DEBUG MODE: Auto-authenticating with mock token")
        gmailService = GmailService(accessToken: Self.debugMockToken)
        isAuthenticated = true
        currentAccount = Account(
            emailAddress: "debug@wundermail.dev",
            displayName: "Debug User"
        )
        NSLog("✅ [AppState] Authentication complete. isAuthenticated = \(isAuthenticated)")
        #else
        do {
            if let tokens = try KeychainManager.shared.getTokens() {
                gmailService = GmailService(accessToken: tokens.accessToken)
                isAuthenticated = true
                // Fetch account info if needed
                await fetchAccountInfo()
            }
        } catch {
            isAuthenticated = false
        }
        #endif
    }

    func signIn() async throws {
        isLoading = true
        defer { isLoading = false }

        do {
            let tokens = try await authenticator.authenticate()
            try KeychainManager.shared.saveTokens(tokens)
            gmailService = GmailService(accessToken: tokens.accessToken)
            isAuthenticated = true
            await fetchAccountInfo()
        } catch {
            errorMessage = error.localizedDescription
            throw error
        }
    }

    func signOut() async {
        try? KeychainManager.shared.deleteTokens()
        gmailService = nil
        currentAccount = nil
        isAuthenticated = false
    }

    private func fetchAccountInfo() async {
        guard let service = gmailService else { return }

        do {
            let profile = try await service.getProfile()
            currentAccount = Account(
                emailAddress: profile.emailAddress,
                displayName: profile.displayName
            )
        } catch {
            errorMessage = "Failed to fetch account info: \(error.localizedDescription)"
        }
    }

    func fetchEmails(modelContext: ModelContext) async {
        #if DEBUG
        NSLog("📧 [AppState] fetchEmails called")
        #endif

        guard let service = gmailService else {
            #if DEBUG
            NSLog("❌ [AppState] No gmailService available")
            #endif
            return
        }

        // One sync at a time. Two overlapping runs (launch plus a click on refresh)
        // would both see a message as new at each `await` and insert it twice.
        guard !isSyncing else { return }
        isSyncing = true
        isLoading = true
        defer {
            isSyncing = false
            isLoading = false
        }

        #if DEBUG
        NSLog("📧 [AppState] Calling service.listMessages...")
        #endif

        do {
            let messageIds = try await listMessageIdsToSync(service: service)

            #if DEBUG
            NSLog("📬 [AppState] Received \(messageIds.count) messages")
            #endif

            // Fetch or create the default feed to assign emails to
            let feedDescriptor = FetchDescriptor<Feed>(
                predicate: #Predicate { $0.isDefault == true }
            )
            var defaultFeed = try modelContext.fetch(feedDescriptor).first

            // Create default feed if it doesn't exist (fixes race condition with view initialization)
            if defaultFeed == nil {
                #if DEBUG
                NSLog("📁 [AppState] Creating default feed (not found in database)")
                #endif
                let newFeed = Feed.createDefaultFeed()
                modelContext.insert(newFeed)
                try modelContext.save()
                defaultFeed = newFeed
            }

            #if DEBUG
            if let feed = defaultFeed {
                NSLog("📁 [AppState] Using default feed: \(feed.title)")
            }
            #endif

            for messageId in messageIds {
                // Check if email already exists

                #if DEBUG
                NSLog("🔍 [AppState] Processing message ID: \(messageId)")
                #endif

                let descriptor = FetchDescriptor<Email>(
                    predicate: #Predicate { $0.gmailMessageId == messageId }
                )

                let existingEmails = try modelContext.fetch(descriptor)
                if existingEmails.isEmpty {
                    #if DEBUG
                    NSLog("📥 [AppState] Fetching full message: \(messageId)")
                    #endif
                    // Fetch full message details
                    let fullMessage = try await service.getMessage(id: messageId)
                    #if DEBUG
                    NSLog("✅ [AppState] Got full message: \(messageId)")
                    #endif
                    let email = GmailMessageParser.parseMessage(fullMessage)
                    modelContext.insert(email)

                    // Handle thread grouping
                    await handleThreadGrouping(for: email, in: modelContext)

                    // A reply joins the column its conversation is already in, so it
                    // stacks with the email it answers. Anything else starts in "All Mail"
                    // and is sorted into category feeds below.
                    if let feed = Self.feedOfConversation(for: email) ?? defaultFeed {
                        email.feed = feed
                        email.feedId = feed.id
                        if !feed.emails.contains(where: { $0.gmailMessageId == messageId }) {
                            feed.emails.append(email)
                        }
                    }
                }
            }

            // Move categorized mail out of "All Mail" into one feed per Gmail category
            if let defaultFeed = defaultFeed {
                try sortIntoCategoryFeeds(from: defaultFeed, modelContext: modelContext)
            }

            try modelContext.save()
            currentAccount?.lastSyncDate = Date()
        } catch GmailError.unauthorized {
            #if DEBUG
            NSLog("❌ [AppState] Unauthorized error, refreshing token")
            #endif
            await refreshTokenAndRetry()
        } catch {
            #if DEBUG
            NSLog("❌ [AppState] Fetch failed with error: \(error)")
            #endif
            errorMessage = "Fetch failed: \(error.localizedDescription)"
        }
    }

    /// How many of the newest messages each sync query asks for.
    private static let messagesPerSyncQuery = 50

    /// Lists the messages to sync so that every column gets its own mail, not just
    /// whatever is newest overall.
    ///
    /// One query per Gmail category, with no `INBOX` filter, so archived mail of that
    /// category comes too. One query for sent mail, since Gmail doesn't put category
    /// labels on messages you send. Gmail leaves trashed mail out of every query unless
    /// asked, so one more query fetches it; deleted emails keep their category and show
    /// crossed out. Last, mail with no category (it stays in "All Mail") has no label to
    /// query by, so the unfiltered list is paged until it has turned up that many
    /// messages the other queries didn't already cover.
    private func listMessageIdsToSync(service: GmailService) async throws -> [String] {
        var labelQueries = GmailCategory.allCases.map { [$0.rawValue] }
        labelQueries.append(["SENT"])
        labelQueries.append(["TRASH"])

        var seen = Set<String>()
        var messageIds: [String] = []
        for labelIds in labelQueries {
            let list = try await service.listMessages(labelIds: labelIds, maxResults: Self.messagesPerSyncQuery)
            for info in list.messages ?? [] where seen.insert(info.id).inserted {
                messageIds.append(info.id)
            }
        }

        var otherMailCount = 0
        var pageToken: String?
        for _ in 0..<Self.maxOtherMailPages {
            let list = try await service.listMessages(maxResults: Self.messagesPerSyncQuery, pageToken: pageToken)
            for info in list.messages ?? [] where seen.insert(info.id).inserted {
                messageIds.append(info.id)
                otherMailCount += 1
            }
            pageToken = list.nextPageToken
            if pageToken == nil || otherMailCount >= Self.messagesPerSyncQuery { break }
        }
        return messageIds
    }

    /// Upper bound on pages read while looking for mail without a category, so an
    /// account where almost everything is categorized doesn't page through its whole history.
    private static let maxOtherMailPages = 10

    // MARK: - Category feeds

    private nonisolated static let dismissedCategoryFeedsKey = "dismissedCategoryFeeds"

    /// Remembers that the user deleted an automatic category feed, so syncing
    /// doesn't create it again.
    nonisolated static func dismissCategoryFeed(_ categoryLabel: String) {
        var dismissed = UserDefaults.standard.stringArray(forKey: dismissedCategoryFeedsKey) ?? []
        if !dismissed.contains(categoryLabel) {
            dismissed.append(categoryLabel)
            UserDefaults.standard.set(dismissed, forKey: dismissedCategoryFeedsKey)
        }
    }

    /// Moves emails sitting in "All Mail" into one feed per Gmail category
    /// (Primary, Social, Promotions, Updates, Forums).
    ///
    /// Gmail exposes its inbox tabs as `CATEGORY_*` system labels. A category feed is
    /// created the first time an email carrying that label shows up, so accounts with
    /// categories turned off never get category feeds and keep everything in "All Mail".
    /// Emails the user has already placed in another feed are left alone.
    ///
    /// Archived mail keeps its category label, so it lands in its column like inbox mail.
    /// Sent mail carries no category label, so it follows the conversation it belongs to
    /// (see `categoryForSentEmail`).
    private func sortIntoCategoryFeeds(from defaultFeed: Feed, modelContext: ModelContext) throws {
        let dismissed = Set(UserDefaults.standard.stringArray(forKey: Self.dismissedCategoryFeedsKey) ?? [])

        let allFeeds = try modelContext.fetch(FetchDescriptor<Feed>())
        var categoryFeeds: [String: Feed] = [:]
        for feed in allFeeds {
            if let label = feed.gmailCategoryLabel {
                categoryFeeds[label] = feed
            }
        }

        var emailsByCategory: [GmailCategory: [Email]] = [:]
        var uncategorizedSent: [Email] = []
        for email in defaultFeed.emails {
            let effectiveCategory: GmailCategory?
            if let labeled = email.category {
                effectiveCategory = labeled
            } else if email.labelIds.contains("SENT") {
                switch Self.categoryForSentEmail(email) {
                case .category(let threadCategory):
                    effectiveCategory = threadCategory
                case .newConversation:
                    uncategorizedSent.append(email)
                    continue
                case .uncategorizedThread:
                    effectiveCategory = nil
                }
            } else {
                effectiveCategory = nil
            }
            guard let category = effectiveCategory, !dismissed.contains(category.rawValue) else { continue }
            emailsByCategory[category, default: []].append(email)
        }

        // Conversations you started that nobody has answered yet go to Primary, but
        // only for accounts that use categories at all.
        let usesCategories = !categoryFeeds.isEmpty || !emailsByCategory.isEmpty
        if usesCategories && !dismissed.contains(GmailCategory.primary.rawValue) && !uncategorizedSent.isEmpty {
            emailsByCategory[.primary, default: []].append(contentsOf: uncategorizedSent)
        }
        guard !emailsByCategory.isEmpty else { return }

        var nextSortOrder = (allFeeds.map(\.sortOrder).max() ?? 0) + 1

        // Walk categories in Gmail's tab order so new columns appear in that order
        for category in GmailCategory.allCases {
            guard let emails = emailsByCategory[category] else { continue }

            let feed: Feed
            if let existing = categoryFeeds[category.rawValue] {
                feed = existing
            } else {
                #if DEBUG
                NSLog("📬 [AppState] Creating category feed: \(category.displayName)")
                #endif
                feed = Feed.createCategoryFeed(for: category, sortOrder: nextSortOrder)
                nextSortOrder += 1
                modelContext.insert(feed)
                categoryFeeds[category.rawValue] = feed
            }

            for email in emails {
                email.feed = feed
                email.feedId = feed.id
            }
        }
    }

    private enum SentEmailCategory {
        /// Another message in the conversation has this category.
        case category(GmailCategory)
        /// The conversation has only messages you sent.
        case newConversation
        /// The conversation has received mail without a category, so it stays in "All Mail".
        case uncategorizedThread
    }

    /// Gmail only categorizes mail you receive, so a sent message takes the category
    /// of the other messages in its thread.
    private static func categoryForSentEmail(_ email: Email) -> SentEmailCategory {
        let others = (email.thread?.emails ?? []).filter { $0.gmailMessageId != email.gmailMessageId }
        if let category = others.lazy.compactMap(\.category).first {
            return .category(category)
        }
        if others.allSatisfy({ $0.labelIds.contains("SENT") }) {
            return .newConversation
        }
        return .uncategorizedThread
    }

    /// The feed holding the newest other email of `email`'s conversation, unless that
    /// is "All Mail" (mail there still gets sorted by category).
    private static func feedOfConversation(for email: Email) -> Feed? {
        let others = (email.thread?.emails ?? []).filter {
            $0.gmailMessageId != email.gmailMessageId && $0.feed != nil
        }
        let newest = others.max { ($0.internalDate ?? .distantPast) < ($1.internalDate ?? .distantPast) }
        guard let feed = newest?.feed, !feed.isDefault else { return nil }
        return feed
    }

    private func handleThreadGrouping(for email: Email, in modelContext: ModelContext) async {
        guard let threadId = email.threadId else { return }

        let descriptor = FetchDescriptor<EmailThread>(
            predicate: #Predicate { $0.threadId == threadId }
        )

        do {
            let existingThreads = try modelContext.fetch(descriptor)

            if let thread = existingThreads.first {
                email.thread = thread
                thread.emails.append(email)
                thread.messageCount = thread.emails.count
                if let emailDate = email.internalDate, emailDate > (thread.lastMessageDate ?? Date.distantPast) {
                    thread.lastMessageDate = emailDate
                }
            } else {
                let newThread = EmailThread(
                    threadId: threadId,
                    lastMessageDate: email.internalDate,
                    messageCount: 1,
                    subject: email.subject
                )
                modelContext.insert(newThread)
                email.thread = newThread
                newThread.emails.append(email)
            }
        } catch {
            print("Error handling thread grouping: \(error)")
        }
    }

    private func refreshTokenAndRetry() async {
        do {
            guard let tokens = try KeychainManager.shared.getTokens(),
                  let refreshToken = tokens.refreshToken else {
                await signOut()
                return
            }

            let newTokens = try await authenticator.refreshToken(refreshToken)
            try KeychainManager.shared.saveTokens(newTokens)
            if let service = gmailService {
                // Keep the same service so its rate-limit window carries over
                await service.updateAccessToken(newTokens.accessToken)
            } else {
                gmailService = GmailService(accessToken: newTokens.accessToken)
            }
        } catch {
            await signOut()
        }
    }

    func starEmail(_ email: Email, modelContext: ModelContext) async {
        guard let service = gmailService else { return }

        do {
            if email.isStarred {
                try await service.modifyMessage(id: email.gmailMessageId, removeLabels: ["STARRED"])
            } else {
                try await service.modifyMessage(id: email.gmailMessageId, addLabels: ["STARRED"])
            }
            email.isStarred.toggle()
            try modelContext.save()
        } catch {
            errorMessage = "Failed to update star: \(error.localizedDescription)"
        }
    }

    func markAsRead(_ email: Email, modelContext: ModelContext) async {
        guard let service = gmailService else { return }

        do {
            try await service.modifyMessage(id: email.gmailMessageId, removeLabels: ["UNREAD"])
            email.isRead = true
            try modelContext.save()
        } catch {
            errorMessage = "Failed to mark as read: \(error.localizedDescription)"
        }
    }

    /// Archives an email. It stays in its column, shown in grey.
    func archiveEmail(_ email: Email, modelContext: ModelContext) async {
        guard let service = gmailService else { return }
        guard email.labelIds.contains("INBOX") else { return }

        do {
            try await service.modifyMessage(id: email.gmailMessageId, removeLabels: ["INBOX"])
            email.labelIds.removeAll { $0 == "INBOX" }
            try modelContext.save()
        } catch {
            errorMessage = "Failed to archive: \(error.localizedDescription)"
        }
    }

    /// Moves an email to the trash. It stays in its column, crossed out.
    func deleteEmail(_ email: Email, modelContext: ModelContext) async {
        guard let service = gmailService else { return }
        guard !email.isTrashed else { return }

        do {
            try await service.trashMessage(id: email.gmailMessageId)
            email.labelIds.removeAll { $0 == "INBOX" }
            email.labelIds.append("TRASH")
            try modelContext.save()
        } catch {
            errorMessage = "Failed to delete: \(error.localizedDescription)"
        }
    }

    /// Reports an email as spam. Gmail moves it out of the inbox.
    func markAsJunk(_ email: Email, modelContext: ModelContext) async {
        guard let service = gmailService else { return }
        guard !email.labelIds.contains("SPAM") else { return }

        do {
            try await service.modifyMessage(id: email.gmailMessageId, addLabels: ["SPAM"], removeLabels: ["INBOX"])
            email.labelIds.removeAll { $0 == "INBOX" }
            email.labelIds.append("SPAM")
            try modelContext.save()
        } catch {
            errorMessage = "Failed to mark as junk: \(error.localizedDescription)"
        }
    }

    func sendEmail(
        to: [String],
        cc: [String],
        bcc: [String],
        subject: String,
        body: String,
        threadId: String? = nil
    ) async throws {
        guard let service = gmailService else {
            throw GmailError.notAuthenticated
        }

        guard let fromEmail = currentAccount?.emailAddress else {
            throw GmailError.notAuthenticated
        }

        try await service.sendMessage(
            from: fromEmail,
            to: to,
            cc: cc,
            bcc: bcc,
            subject: subject,
            body: body,
            threadId: threadId
        )
    }
}
