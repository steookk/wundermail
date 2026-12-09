import SwiftUI
import SwiftData

struct FeedHeaderView: View {
    let feed: Feed
    let emailCount: Int

    @State private var isEditing = false
    @State private var editedTitle = ""
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: feed.iconName)
                .font(.title2)
                .foregroundStyle(Color(hex: feed.colorHex))

            if isEditing {
                TextField("Feed name", text: $editedTitle)
                    .textFieldStyle(.plain)
                    .font(.headline)
                    .onSubmit {
                        saveTitle()
                    }
            } else {
                Text(feed.title)
                    .font(.headline)
                    .onTapGesture(count: 2) {
                        if !feed.isDefault {
                            startEditing()
                        }
                    }
            }

            Spacer()

            Text("\(emailCount)")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.secondary.opacity(0.1))
                .clipShape(Capsule())

            if !feed.isDefault {
                Menu {
                    Button("Rename") {
                        startEditing()
                    }
                    Divider()
                    Button("Delete", role: .destructive) {
                        deleteFeed()
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .foregroundStyle(.secondary)
                }
                .menuStyle(.borderlessButton)
                .frame(width: 24)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color(.textBackgroundColor))
    }

    private func startEditing() {
        editedTitle = feed.title
        isEditing = true
    }

    private func saveTitle() {
        if !editedTitle.isEmpty {
            feed.title = editedTitle
            try? modelContext.save()
        }
        isEditing = false
    }

    private func deleteFeed() {
        // Move emails back to default feed first
        let descriptor = FetchDescriptor<Feed>(
            predicate: #Predicate { $0.isDefault == true }
        )

        if let defaultFeed = try? modelContext.fetch(descriptor).first {
            for email in feed.emails {
                email.feed = defaultFeed
                defaultFeed.emails.append(email)
            }
        }

        // Don't let the next sync recreate a category feed the user deleted
        if let categoryLabel = feed.gmailCategoryLabel {
            AppState.dismissCategoryFeed(categoryLabel)
        }

        modelContext.delete(feed)
        try? modelContext.save()
    }
}
