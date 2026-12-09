import SwiftUI
import SwiftData

struct MainContentView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Feed.sortOrder) private var feeds: [Feed]
    @State private var selectedEmail: Email?
    @State private var showingAddFeed = false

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

    private var authenticatedContent: some View {
        NavigationStack {
            FeedColumnsView(selectedEmail: $selectedEmail)
                .toolbar {
                    MainToolbarContent(
                        selectedEmail: $selectedEmail,
                        showingAddFeed: $showingAddFeed
                    )
                }
                .searchable(text: $appState.searchText, prompt: "Search emails")
        }
        .sheet(isPresented: $showingAddFeed) {
            AddFeedSheet(isPresented: $showingAddFeed)
        }
        .onChange(of: selectedEmail?.gmailMessageId) {
            // Previews open on hover without marking read, so selecting an email does it
            if let email = selectedEmail, !email.isRead {
                Task {
                    await appState.markAsRead(email, modelContext: modelContext)
                }
            }
        }
    }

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
