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
            CommandGroup(replacing: .newItem) {
                Button("New Message") {
                    appState.showComposeWindow = true
                }
                .keyboardShortcut("n", modifiers: .command)
            }
            CommandGroup(after: .newItem) {
                Button("Get Mail") {
                    Task {
                        await appState.syncEmails()
                    }
                }
                .keyboardShortcut("r", modifiers: [.command, .shift])
            }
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

        WindowGroup("New Message", id: "compose") {
            ComposeWindowView()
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
