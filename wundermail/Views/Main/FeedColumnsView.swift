import SwiftUI
import SwiftData

struct FeedColumnsView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Feed.sortOrder) private var feeds: [Feed]
    @Binding var selectedEmail: Email?

    private let columnWidth: CGFloat = 350

    var body: some View {
        ScrollView(.horizontal, showsIndicators: true) {
            HStack(alignment: .top, spacing: 0) {
                ForEach(feeds) { feed in
                    FeedColumnView(
                        feed: feed,
                        selectedEmail: $selectedEmail
                    )
                    .frame(width: columnWidth)

                    Divider()
                }
            }
        }
        .background(Color(.textBackgroundColor).opacity(0.5))
        .onAppear {
            Task {
                await appState.fetchEmails(modelContext: modelContext)
            }
        }
    }
}

struct AddFeedSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Binding var isPresented: Bool
    @State private var title = ""
    @State private var selectedColor = "007AFF"
    @State private var selectedIcon = "tray.fill"

    private let colors = ["007AFF", "34C759", "FF9500", "AF52DE", "FF2D55", "5856D6"]
    private let icons = ["tray.fill", "star.fill", "flag.fill", "tag.fill", "folder.fill", "bookmark.fill"]

    var body: some View {
        NavigationStack {
            Form {
                Section("Feed Name") {
                    TextField("Title", text: $title)
                }

                Section("Color") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 12) {
                        ForEach(colors, id: \.self) { color in
                            Circle()
                                .fill(Color(hex: color))
                                .frame(width: 32, height: 32)
                                .overlay {
                                    if color == selectedColor {
                                        Image(systemName: "checkmark")
                                            .foregroundStyle(.white)
                                            .fontWeight(.bold)
                                    }
                                }
                                .onTapGesture {
                                    selectedColor = color
                                }
                        }
                    }
                }

                Section("Icon") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 12) {
                        ForEach(icons, id: \.self) { icon in
                            Image(systemName: icon)
                                .font(.title2)
                                .foregroundStyle(icon == selectedIcon ? Color(hex: selectedColor) : .secondary)
                                .frame(width: 32, height: 32)
                                .onTapGesture {
                                    selectedIcon = icon
                                }
                        }
                    }
                }
            }
            .navigationTitle("New Feed")
            #if os(macOS)
            .frame(minWidth: 300, minHeight: 300)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        isPresented = false
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        addFeed()
                    }
                    .disabled(title.isEmpty)
                }
            }
        }
    }

    private func addFeed() {
        // Append the new column after the existing ones
        let existingFeeds = (try? modelContext.fetch(FetchDescriptor<Feed>())) ?? []
        let feed = Feed(
            title: title,
            colorHex: selectedColor,
            iconName: selectedIcon,
            sortOrder: (existingFeeds.map(\.sortOrder).max() ?? 0) + 1
        )
        modelContext.insert(feed)
        try? modelContext.save()
        isPresented = false
    }
}

#Preview {
    FeedColumnsView(selectedEmail: .constant(nil))
        .environmentObject(AppState())
}
