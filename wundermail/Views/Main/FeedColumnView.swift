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
    @State private var popoverEmail: Email?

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
                            .onTapGesture(count: 2) {
                                openEmailInWindow(email)
                            }
                            .onTapGesture {
                                selectedEmail = email
                                popoverEmail = email
                            }
                            .popover(item: $popoverEmail) { email in
                                EmailDetailView(email: email)
                                    .frame(width: 400, height: 500)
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
            // Don't accept drops on the default "All Mail" feed
            guard !feed.isDefault else { return false }
            handleDrop(items)
            return true
        } isTargeted: { isTargeted in
            // Only show drop highlight for non-default feeds
            isDropTargeted = isTargeted && !feed.isDefault
        }
    }

    private var displayedEmails: [Email] {
        // All feeds (including default) now show only assigned emails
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
        var orphanEmails: [Email] = []

        for email in displayedEmails {
            if let threadId = email.threadId {
                if let existingThread = email.thread {
                    // Email has an associated thread object
                    threads[threadId] = existingThread
                } else {
                    // Email has threadId but no thread object yet - create synthetic thread
                    if threads[threadId] == nil {
                        let syntheticThread = EmailThread(
                            threadId: threadId,
                            lastMessageDate: email.internalDate,
                            messageCount: 1,
                            subject: email.subject
                        )
                        syntheticThread.emails = [email]
                        threads[threadId] = syntheticThread
                    } else {
                        threads[threadId]?.emails.append(email)
                        threads[threadId]?.messageCount = (threads[threadId]?.messageCount ?? 0) + 1
                    }
                }
            } else {
                // Email has no threadId - treat as individual item
                orphanEmails.append(email)
            }
        }

        // Create synthetic threads for orphan emails
        var allThreads = Array(threads.values)
        for email in orphanEmails {
            let syntheticThread = EmailThread(
                threadId: email.gmailMessageId,
                lastMessageDate: email.internalDate,
                messageCount: 1,
                subject: email.subject
            )
            syntheticThread.emails = [email]
            allThreads.append(syntheticThread)
        }

        // Sort by last message date, with stable secondary sort by threadId
        // to prevent reordering when dates are equal or nil
        return allThreads.sorted {
            let date0 = $0.lastMessageDate ?? .distantPast
            let date1 = $1.lastMessageDate ?? .distantPast
            if date0 != date1 {
                return date0 > date1
            }
            // Secondary sort by threadId for stable ordering
            return $0.threadId < $1.threadId
        }
    }

    private func openEmailInWindow(_ email: Email) {
        #if os(macOS)
        openWindow(value: email.gmailMessageId)
        #endif
    }

    private func handleDrop(_ items: [EmailTransferable]) {
        // Don't allow dropping onto the default "All Mail" feed
        // since it shows all emails regardless of feed assignment
        guard !feed.isDefault else { return }

        for item in items {
            let descriptor = FetchDescriptor<Email>(
                predicate: #Predicate { $0.gmailMessageId == item.gmailMessageId }
            )

            if let emails = try? modelContext.fetch(descriptor),
               let email = emails.first {
                // Skip if already in this feed
                guard email.feed?.id != feed.id else { continue }

                // Simply set the relationship - SwiftData automatically:
                // 1. Removes email from old feed's emails array (inverse relationship)
                // 2. Adds email to new feed's emails array (inverse relationship)
                email.feed = feed

                // Keep feedId in sync for any code that references it directly
                email.feedId = feed.id
            }
        }

        // Save all changes at once after processing all items
        try? modelContext.save()
    }
}
