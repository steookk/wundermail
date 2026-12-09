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

    func syncEmails() async {
        guard let service = gmailService else { return }

        isLoading = true
        defer { isLoading = false }

        do {
            // This will be called from views that have access to ModelContext
            _ = try await service.listMessages(maxResults: 50)
        } catch GmailError.unauthorized {
            await refreshTokenAndRetry()
        } catch {
            errorMessage = "Sync failed: \(error.localizedDescription)"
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

        isLoading = true
        defer { isLoading = false }

        #if DEBUG
        NSLog("📧 [AppState] Calling service.listMessages...")
        #endif

        do {
            let messageList = try await service.listMessages(maxResults: 50)

            #if DEBUG
            NSLog("📬 [AppState] Received \(messageList.messages?.count ?? 0) messages")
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

            for messageInfo in messageList.messages ?? [] {
                // Check if email already exists
                let messageId = messageInfo.id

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

                    // Assign email to the default feed
                    if let defaultFeed = defaultFeed {
                        email.feed = defaultFeed
                        email.feedId = defaultFeed.id
                        defaultFeed.emails.append(email)
                    }

                    // Handle thread grouping
                    await handleThreadGrouping(for: email, in: modelContext)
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
    private func sortIntoCategoryFeeds(from defaultFeed: Feed, modelContext: ModelContext) throws {
        let dismissed = Set(UserDefaults.standard.stringArray(forKey: Self.dismissedCategoryFeedsKey) ?? [])

        var emailsByCategory: [GmailCategory: [Email]] = [:]
        for email in defaultFeed.emails {
            guard let category = email.category, !dismissed.contains(category.rawValue) else { continue }
            emailsByCategory[category, default: []].append(email)
        }
        guard !emailsByCategory.isEmpty else { return }

        let allFeeds = try modelContext.fetch(FetchDescriptor<Feed>())
        var categoryFeeds: [String: Feed] = [:]
        for feed in allFeeds {
            if let label = feed.gmailCategoryLabel {
                categoryFeeds[label] = feed
            }
        }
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
            gmailService = GmailService(accessToken: newTokens.accessToken)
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

    func archiveEmail(_ email: Email, modelContext: ModelContext) async {
        guard let service = gmailService else { return }

        do {
            try await service.modifyMessage(id: email.gmailMessageId, removeLabels: ["INBOX"])
            try modelContext.save()
        } catch {
            errorMessage = "Failed to archive: \(error.localizedDescription)"
        }
    }

    func deleteEmail(_ email: Email, modelContext: ModelContext) async {
        guard let service = gmailService else { return }

        do {
            try await service.modifyMessage(id: email.gmailMessageId, addLabels: ["TRASH"])
            modelContext.delete(email)
            try modelContext.save()
        } catch {
            errorMessage = "Failed to delete: \(error.localizedDescription)"
        }
    }

    func sendEmail(to: [String], cc: [String], bcc: [String], subject: String, body: String) async throws {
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
            body: body
        )
    }
}
