import SwiftUI

struct ThreadStackView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.modelContext) private var modelContext

    /// This column's emails of the conversation (not the whole Gmail thread).
    let group: FeedThreadGroup
    @Binding var selectedEmail: Email?
    @State private var isExpanded = false
    @Environment(\.openWindow) private var openWindow

    private let stackOffset: CGFloat = 4
    private let maxVisibleStack = 3

    var body: some View {
        VStack(spacing: 0) {
            if isExpanded {
                expandedView
            } else {
                collapsedView
            }
        }
        .animation(.spring(duration: 0.3), value: isExpanded)
    }

    private var collapsedView: some View {
        ZStack(alignment: .top) {
            // Stack effect (shadow cards behind)
            ForEach(0..<min(maxVisibleStack - 1, group.emails.count - 1), id: \.self) { index in
                let offset = CGFloat(maxVisibleStack - 1 - index) * stackOffset

                RoundedRectangle(cornerRadius: 4)
                    .fill(Color(.textBackgroundColor))
                    .shadow(color: .black.opacity(0.05), radius: 1, y: 1)
                    .offset(y: -offset)
                    .padding(.horizontal, CGFloat(index + 1) * 4)
            }

            // Top email
            if let latestEmail = group.latestEmail {
                EmailRowView(
                    email: latestEmail,
                    isSelected: selectedEmail?.gmailMessageId == latestEmail.gmailMessageId,
                    stackCount: group.emails.count
                )
                .background(Color(.textBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 4))
                .shadow(color: .black.opacity(0.08), radius: 2, y: 1)
                .onTapGesture(count: 2) {
                    withAnimation {
                        isExpanded.toggle()
                    }
                }
                .emailPreviewOnClick(latestEmail) {
                    selectedEmail = latestEmail
                }
                // Swiping the collapsed stack archives or deletes the stack (this column's part of the thread)
                .swipeToArchiveOrDelete(
                    isEnabled: selectedEmail?.gmailMessageId == latestEmail.gmailMessageId,
                    onArchive: { archive(group.emails) },
                    onDelete: { delete(group.emails) }
                )
                // Dragging the collapsed stack moves the whole thread
                .draggable(EmailTransferable(from: latestEmail, includesWholeThread: true))
            }
        }
        .padding(.top, CGFloat(min(maxVisibleStack - 1, group.emails.count - 1)) * stackOffset)
    }

    private var expandedView: some View {
        VStack(spacing: 0) {
            // Thread header
            HStack {
                Text(group.subject ?? "(No Subject)")
                    .font(.subheadline)
                    .fontWeight(.semibold)

                Spacer()

                Button {
                    withAnimation {
                        isExpanded = false
                    }
                } label: {
                    Image(systemName: "chevron.up.circle.fill")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color.accentColor.opacity(0.1))

            // All emails in thread
            ForEach(group.emails) { email in
                EmailRowView(
                    email: email,
                    isSelected: selectedEmail?.gmailMessageId == email.gmailMessageId
                )
                .onTapGesture(count: 2) {
                    openEmailInWindow(email)
                }
                .emailPreviewOnClick(email) {
                    selectedEmail = email
                }
                .swipeToArchiveOrDelete(
                    isEnabled: selectedEmail?.gmailMessageId == email.gmailMessageId,
                    onArchive: { archive([email]) },
                    onDelete: { delete([email]) }
                )
                .draggable(EmailTransferable(from: email))
                .padding(.leading, 12)

                if email.gmailMessageId != group.emails.last?.gmailMessageId {
                    Divider()
                        .padding(.leading, 64)
                }
            }
        }
        .background(Color(.textBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .shadow(color: .black.opacity(0.1), radius: 4, y: 2)
    }

    private func archive(_ emails: [Email]) {
        Task {
            for email in emails {
                await appState.archiveEmail(email, modelContext: modelContext)
            }
        }
    }

    private func delete(_ emails: [Email]) {
        Task {
            for email in emails {
                await appState.deleteEmail(email, modelContext: modelContext)
            }
        }
    }

    private func openEmailInWindow(_ email: Email) {
        #if os(macOS)
        openWindow(value: email.gmailMessageId)
        #endif
    }
}

#Preview {
    ThreadStackView(
        group: FeedThreadGroup(id: "t1", emails: [
            Email(gmailMessageId: "1", threadId: "t1", internalDate: Date().addingTimeInterval(-3600), fromName: "Ann", subject: "Project Discussion"),
            Email(gmailMessageId: "2", threadId: "t1", internalDate: Date(), fromName: "Bob", subject: "Re: Project Discussion")
        ]),
        selectedEmail: .constant(nil)
    )
    .environmentObject(AppState())
    .padding()
}
