import SwiftUI
import SwiftData

struct FeedColumnView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openWindow) private var openWindow

    let feed: Feed
    @Binding var selectedEmail: Email?
    @State private var selectedCategory: GmailCategory?
    @State private var isDropTargeted = false

    var body: some View {
        VStack(spacing: 0) {
            // Header
            FeedHeaderView(
                feed: feed,
                emailCount: displayedEmails.count
            )

            // Category filter bar
            FeedCategoryBar(selectedCategory: $selectedCategory)

            Divider()

            // Email list
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(groupedEmails, id: \.threadId) { thread in
                        if thread.isMultiMessage {
                            ThreadStackView(
                                thread: thread,
                                selectedEmail: $selectedEmail
                            )
                        } else if let email = thread.latestEmail {
                            EmailRowView(
                                email: email,
                                isSelected: selectedEmail?.gmailMessageId == email.gmailMessageId
                            )
                            .onTapGesture {
                                selectedEmail = email
                            }
                            .onTapGesture(count: 2) {
                                openEmailInWindow(email)
                            }
                            .draggable(EmailTransferable(from: email))
                        }

                        Divider()
                            .padding(.leading, 52)
                    }
                }
            }
            .scrollContentBackground(.hidden)
        }
        .background(isDropTargeted ? Color.accentColor.opacity(0.1) : Color.clear)
        .dropDestination(for: EmailTransferable.self) { items, _ in
            handleDrop(items)
            return true
        } isTargeted: { isTargeted in
            isDropTargeted = isTargeted
        }
    }

    private var displayedEmails: [Email] {
        var emails = feed.sortedEmails

        // Filter by search text
        if !appState.searchText.isEmpty {
            let searchLower = appState.searchText.lowercased()
            emails = emails.filter { email in
                email.subject?.lowercased().contains(searchLower) == true ||
                email.senderDisplayName.lowercased().contains(searchLower) ||
                email.snippet?.lowercased().contains(searchLower) == true
            }
        }

        // Filter by category
        if let category = selectedCategory {
            emails = emails.filter { $0.labelIds.contains(category.rawValue) }
        }

        return emails
    }

    private var groupedEmails: [EmailThread] {
        // Group emails by thread
        var threads: [String: EmailThread] = [:]

        for email in displayedEmails {
            if let threadId = email.threadId {
                if let existingThread = email.thread {
                    threads[threadId] = existingThread
                }
            }
        }

        // Sort by last message date
        return threads.values.sorted {
            ($0.lastMessageDate ?? .distantPast) > ($1.lastMessageDate ?? .distantPast)
        }
    }

    private func openEmailInWindow(_ email: Email) {
        #if os(macOS)
        openWindow(value: email.gmailMessageId)
        #endif
    }

    private func handleDrop(_ items: [EmailTransferable]) {
        for item in items {
            // Find the email and update its feed
            let descriptor = FetchDescriptor<Email>(
                predicate: #Predicate { $0.gmailMessageId == item.gmailMessageId }
            )

            if let emails = try? modelContext.fetch(descriptor),
               let email = emails.first {
                // Remove from old feed
                email.feed?.emails.removeAll { $0.gmailMessageId == email.gmailMessageId }

                // Add to new feed
                email.feed = feed
                email.feedId = feed.id
                feed.emails.append(email)

                try? modelContext.save()
            }
        }
    }
}
