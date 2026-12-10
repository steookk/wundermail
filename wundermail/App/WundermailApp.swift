import SwiftUI
import SwiftData

@main
struct WundermailApp: App {
    @StateObject private var appState = AppState()

    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            Email.self,
            EmailThread.self,
            Feed.self,
            Account.self,
            Attachment.self
        ])
        let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)

        do {
            return try ModelContainer(for: schema, configurations: [modelConfiguration])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            MainContentView()
                .environmentObject(appState)
        }
        .modelContainer(sharedModelContainer)
        #if os(macOS)
        .windowStyle(.automatic)
        .defaultSize(width: 1200, height: 800)
        .commands {
            MailCommands(appState: appState, modelContainer: sharedModelContainer)
        }
        #endif

        #if os(macOS)
        WindowGroup("Email", for: String.self) { $emailId in
            if let emailId {
                EmailDetailWindowView(emailId: emailId)
                    .environmentObject(appState)
            }
        }
        .modelContainer(sharedModelContainer)
        .defaultSize(width: 700, height: 600)

        WindowGroup("New Message", for: ComposeRequest.self) { $request in
            ComposeWindowView(request: request ?? .new())
                .environmentObject(appState)
        }
        .modelContainer(sharedModelContainer)
        .defaultSize(width: 600, height: 500)

        Settings {
            SettingsView()
                .environmentObject(appState)
        }
        #endif
    }
}

#if os(macOS)
/// File menu items. Menu commands sit outside any window, so they get the
/// shared container's main context and their own `openWindow`.
struct MailCommands: Commands {
    @ObservedObject var appState: AppState
    let modelContainer: ModelContainer
    @Environment(\.openWindow) private var openWindow

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("New Message") {
                openWindow(value: ComposeRequest.new())
            }
            .keyboardShortcut("n", modifiers: .command)
        }
        CommandGroup(after: .newItem) {
            Button("Get Mail") {
                Task {
                    await appState.fetchEmails(modelContext: modelContainer.mainContext)
                }
            }
            // ⌘⇧R is Reply All
            .keyboardShortcut("n", modifiers: [.command, .shift])
            .disabled(appState.isLoading)
        }
    }
}
#endif

struct SettingsView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        Form {
            Section("Account") {
                if let account = appState.currentAccount {
                    LabeledContent("Email", value: account.emailAddress)
                    LabeledContent("Name", value: account.displayName ?? "Not set")
                    Button("Sign Out") {
                        Task {
                            await appState.signOut()
                        }
                    }
                } else {
                    Text("Not signed in")
                }
            }

            Section("Sync") {
                LabeledContent("Last Sync", value: appState.currentAccount?.lastSyncDate?.formatted() ?? "Never")
            }
        }
        .padding()
        .frame(width: 400)
    }
}
