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

    init() {
        Task {
            await checkAuthenticationStatus()
        }
    }

    func checkAuthenticationStatus() async {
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
        guard let service = gmailService else { return }

        isLoading = true
        defer { isLoading = false }

        do {
            let messageList = try await service.listMessages(maxResults: 50)

            for messageInfo in messageList.messages ?? [] {
                // Check if email already exists
                let messageId = messageInfo.id
                let descriptor = FetchDescriptor<Email>(
                    predicate: #Predicate { $0.gmailMessageId == messageId }
                )

                let existingEmails = try modelContext.fetch(descriptor)
                if existingEmails.isEmpty {
                    // Fetch full message details
                    let fullMessage = try await service.getMessage(id: messageId)
                    let email = GmailMessageParser.parseMessage(fullMessage)
                    modelContext.insert(email)

                    // Handle thread grouping
                    await handleThreadGrouping(for: email, in: modelContext)
                }
            }

            try modelContext.save()
            currentAccount?.lastSyncDate = Date()
        } catch GmailError.unauthorized {
            await refreshTokenAndRetry()
        } catch {
            errorMessage = "Fetch failed: \(error.localizedDescription)"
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
