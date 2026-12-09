import SwiftUI

struct MainToolbarContent: ToolbarContent {
    @EnvironmentObject var appState: AppState
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openWindow) private var openWindow

    @Binding var selectedEmail: Email?
    @Binding var showingAddFeed: Bool

    var body: some ToolbarContent {
        #if os(macOS)
        ToolbarItemGroup(placement: .primaryAction) {
            // Sync button
            Button {
                Task {
                    await appState.fetchEmails(modelContext: modelContext)
                }
            } label: {
                Label("Get Mail", systemImage: "arrow.clockwise")
            }
            .disabled(appState.isLoading)

            Divider()

            // New message
            Button {
                openWindow(id: "compose")
            } label: {
                Label("New Message", systemImage: "square.and.pencil")
            }
            .keyboardShortcut("n", modifiers: .command)

            // New feed column
            Button {
                showingAddFeed = true
            } label: {
                Label("Add Feed", systemImage: "rectangle.stack.badge.plus")
            }
            .help("Add Feed")

            Divider()

            // Email actions (only when email selected)
            Group {
                Button {
                    archiveSelected()
                } label: {
                    Label("Archive", systemImage: "archivebox")
                }
                .disabled(selectedEmail == nil)

                Button {
                    deleteSelected()
                } label: {
                    Label("Delete", systemImage: "trash")
                }
                .disabled(selectedEmail == nil)

                Button {
                    markAsJunk()
                } label: {
                    Label("Junk", systemImage: "xmark.bin")
                }
                .disabled(selectedEmail == nil)
            }

            Divider()

            // Reply actions
            Group {
                Button {
                    reply()
                } label: {
                    Label("Reply", systemImage: "arrowshape.turn.up.left")
                }
                .disabled(selectedEmail == nil)
                .keyboardShortcut("r", modifiers: .command)

                Button {
                    replyAll()
                } label: {
                    Label("Reply All", systemImage: "arrowshape.turn.up.left.2")
                }
                .disabled(selectedEmail == nil)
                .keyboardShortcut("r", modifiers: [.command, .shift])

                Button {
                    forward()
                } label: {
                    Label("Forward", systemImage: "arrowshape.turn.up.right")
                }
                .disabled(selectedEmail == nil)
                .keyboardShortcut("f", modifiers: [.command, .shift])
            }
        }

        // Loading indicator
        ToolbarItem(placement: .status) {
            if appState.isLoading {
                ProgressView()
                    .controlSize(.small)
            }
        }
        #else
        // iOS toolbar
        ToolbarItem(placement: .primaryAction) {
            Button {
                Task {
                    await appState.fetchEmails(modelContext: modelContext)
                }
            } label: {
                Label("Get Mail", systemImage: "arrow.clockwise")
            }
            .disabled(appState.isLoading)
        }

        ToolbarItem(placement: .primaryAction) {
            Button {
                appState.showComposeWindow = true
            } label: {
                Label("New Message", systemImage: "square.and.pencil")
            }
        }

        ToolbarItem(placement: .primaryAction) {
            Button {
                showingAddFeed = true
            } label: {
                Label("Add Feed", systemImage: "rectangle.stack.badge.plus")
            }
        }
        #endif
    }

    private func archiveSelected() {
        guard let email = selectedEmail else { return }
        Task {
            await appState.archiveEmail(email, modelContext: modelContext)
            selectedEmail = nil
        }
    }

    private func deleteSelected() {
        guard let email = selectedEmail else { return }
        Task {
            await appState.deleteEmail(email, modelContext: modelContext)
            selectedEmail = nil
        }
    }

    private func markAsJunk() {
        guard let email = selectedEmail else { return }
        Task {
            // Move to spam
            if let service = try? KeychainManager.shared.getTokens() {
                // Would need to call Gmail API to mark as spam
            }
        }
    }

    private func reply() {
        guard let email = selectedEmail else { return }
        #if os(macOS)
        openWindow(id: "compose")
        #else
        appState.showComposeWindow = true
        #endif
    }

    private func replyAll() {
        guard let email = selectedEmail else { return }
        #if os(macOS)
        openWindow(id: "compose")
        #else
        appState.showComposeWindow = true
        #endif
    }

    private func forward() {
        guard let email = selectedEmail else { return }
        #if os(macOS)
        openWindow(id: "compose")
        #else
        appState.showComposeWindow = true
        #endif
    }
}
