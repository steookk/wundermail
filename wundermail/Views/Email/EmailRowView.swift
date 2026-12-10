import SwiftUI

struct EmailRowView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.modelContext) private var modelContext

    let email: Email
    let isSelected: Bool
    /// Messages in the collapsed stack this row tops. Shown as a badge when above 1.
    var stackCount: Int = 1

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            // Star indicator
            StarIndicator(
                isStarred: email.isStarred,
                action: toggleStar
            )

            // Main content
            VStack(alignment: .leading, spacing: 4) {
                // Top row: sender, badges, date
                HStack(spacing: 6) {
                    if email.isSent {
                        Image(systemName: "paperplane.fill")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .help("Sent")
                    }

                    Text(email.senderDisplayName)
                        .font(.subheadline)
                        .fontWeight(titleWeight)
                        .foregroundStyle(titleStyle)
                        .strikethrough(email.isTrashed)
                        .lineLimit(1)

                    if email.isUserRecipient {
                        TOBadge()
                    }

                    if email.hasAttachments {
                        Image(systemName: "paperclip")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    if stackCount > 1 {
                        ThreadCountBadge(count: stackCount)
                    }

                    Spacer()

                    Text(email.formattedDate)
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }

                // Subject
                Text(email.subject ?? "(No Subject)")
                    .font(.subheadline)
                    .fontWeight(titleWeight)
                    .foregroundStyle(titleStyle)
                    .strikethrough(email.isTrashed)
                    .lineLimit(1)

                // Snippet
                Text(email.snippet ?? "")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .strikethrough(email.isTrashed)
                    .lineLimit(2)
            }
        }
        .opacity(isDimmed ? 0.6 : 1)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(isSelected ? Color.accentColor.opacity(0.15) : Color.clear)
        .contentShape(Rectangle())
    }

    // New (unread) mail is bold. Read mail still in the inbox uses the default style.
    // Archived and deleted mail is grey, and deleted mail is also crossed out.

    private var isDimmed: Bool {
        email.isArchived || email.isTrashed
    }

    private var titleWeight: Font.Weight {
        email.isRead ? .regular : .bold
    }

    private var titleStyle: HierarchicalShapeStyle {
        isDimmed ? .secondary : .primary
    }

    private func toggleStar() {
        Task {
            await appState.starEmail(email, modelContext: modelContext)
        }
    }
}

extension Email {
    var formattedDate: String {
        guard let date = internalDate else { return "" }

        let calendar = Calendar.current
        let now = Date()

        if calendar.isDateInToday(date) {
            return date.formatted(date: .omitted, time: .shortened)
        } else if calendar.isDateInYesterday(date) {
            return "Yesterday"
        } else if calendar.isDate(date, equalTo: now, toGranularity: .year) {
            return date.formatted(.dateTime.month(.abbreviated).day())
        } else {
            return date.formatted(.dateTime.month(.abbreviated).day().year())
        }
    }
}

#Preview {
    EmailRowView(
        email: Email(
            gmailMessageId: "1",
            threadId: "t1",
            snippet: "This is a preview of the email content that shows the first couple of lines...",
            internalDate: Date(),
            fromName: "John Doe",
            subject: "Meeting Tomorrow",
            isStarred: true,
            isRead: false
        ),
        isSelected: false
    )
    .environmentObject(AppState())
}
