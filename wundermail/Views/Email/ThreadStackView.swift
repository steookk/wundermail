import SwiftUI

struct ThreadStackView: View {
    let thread: EmailThread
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
            ForEach(0..<min(maxVisibleStack - 1, thread.messageCount - 1), id: \.self) { index in
                let offset = CGFloat(maxVisibleStack - 1 - index) * stackOffset

                RoundedRectangle(cornerRadius: 4)
                    .fill(Color(.textBackgroundColor))
                    .shadow(color: .black.opacity(0.05), radius: 1, y: 1)
                    .offset(y: -offset)
                    .padding(.horizontal, CGFloat(index + 1) * 4)
            }

            // Top email
            if let latestEmail = thread.latestEmail {
                EmailRowView(
                    email: latestEmail,
                    isSelected: selectedEmail?.gmailMessageId == latestEmail.gmailMessageId
                )
                .background(Color(.textBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 4))
                .shadow(color: .black.opacity(0.08), radius: 2, y: 1)
                .onTapGesture(count: 2) {
                    withAnimation {
                        isExpanded.toggle()
                    }
                }
                .onTapGesture {
                    selectedEmail = latestEmail
                }
                .emailHoverPreview(latestEmail)
                // Dragging the collapsed stack moves the whole thread
                .draggable(EmailTransferable(from: latestEmail, includesWholeThread: true))
            }
        }
        .padding(.top, CGFloat(min(maxVisibleStack - 1, thread.messageCount - 1)) * stackOffset)
    }

    private var expandedView: some View {
        VStack(spacing: 0) {
            // Thread header
            HStack {
                Text(thread.subject ?? "(No Subject)")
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
            ForEach(thread.sortedEmails) { email in
                EmailRowView(
                    email: email,
                    isSelected: selectedEmail?.gmailMessageId == email.gmailMessageId
                )
                .onTapGesture(count: 2) {
                    openEmailInWindow(email)
                }
                .onTapGesture {
                    selectedEmail = email
                }
                .emailHoverPreview(email)
                .draggable(EmailTransferable(from: email))
                .padding(.leading, 12)

                if email.gmailMessageId != thread.sortedEmails.last?.gmailMessageId {
                    Divider()
                        .padding(.leading, 64)
                }
            }
        }
        .background(Color(.textBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .shadow(color: .black.opacity(0.1), radius: 4, y: 2)
    }

    private func openEmailInWindow(_ email: Email) {
        #if os(macOS)
        openWindow(value: email.gmailMessageId)
        #endif
    }
}

#Preview {
    ThreadStackView(
        thread: {
            let thread = EmailThread(
                threadId: "t1",
                lastMessageDate: Date(),
                messageCount: 3,
                subject: "Project Discussion"
            )
            return thread
        }(),
        selectedEmail: .constant(nil)
    )
    .padding()
}
