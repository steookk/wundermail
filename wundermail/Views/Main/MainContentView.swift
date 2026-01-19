import SwiftUI
import SwiftData

struct MainContentView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Feed.sortOrder) private var feeds: [Feed]
    @State private var selectedEmail: Email?

    var body: some View {
        Group {
            if appState.isAuthenticated {
                authenticatedContent
            } else {
                SignInView()
            }
        }
        .onAppear {
            initializeDefaultFeed()
        }
        .alert("Error", isPresented: .constant(appState.errorMessage != nil)) {
            Button("OK") {
                appState.errorMessage = nil
            }
        } message: {
            if let error = appState.errorMessage {
                Text(error)
            }
        }
    }

    @ViewBuilder
    private var authenticatedContent: some View {
        #if os(macOS)
        NavigationSplitView {
            sidebarContent
        } detail: {
            FeedColumnsView(selectedEmail: $selectedEmail)
        }
        .toolbar {
            MainToolbarContent(selectedEmail: $selectedEmail)
        }
        .searchable(text: $appState.searchText, prompt: "Search emails")
        #else
        NavigationStack {
            FeedColumnsView(selectedEmail: $selectedEmail)
                .toolbar {
                    MainToolbarContent(selectedEmail: $selectedEmail)
                }
                .searchable(text: $appState.searchText, prompt: "Search emails")
        }
        #endif
    }

    #if os(macOS)
    private var sidebarContent: some View {
        List {
            Section("Feeds") {
                ForEach(feeds) { feed in
                    Label(feed.title, systemImage: feed.iconName)
                        .tag(feed)
                }
            }

            Section("Labels") {
                Label("Inbox", systemImage: "tray.fill")
                Label("Starred", systemImage: "star.fill")
                Label("Sent", systemImage: "paperplane.fill")
                Label("Drafts", systemImage: "doc.fill")
                Label("Archive", systemImage: "archivebox.fill")
                Label("Trash", systemImage: "trash.fill")
            }
        }
        .listStyle(.sidebar)
        .frame(minWidth: 200)
    }
    #endif

    private func initializeDefaultFeed() {
        if feeds.isEmpty {
            let defaultFeed = Feed.createDefaultFeed()
            modelContext.insert(defaultFeed)
            try? modelContext.save()
        }
    }
}

#Preview {
    MainContentView()
        .environmentObject(AppState())
}
