import SwiftUI
import SwiftData

struct EmailDetailWindowView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openWindow) private var openWindow

    let emailId: String
    @Query private var emails: [Email]

    init(emailId: String) {
        self.emailId = emailId
        let predicate = #Predicate<Email> { $0.gmailMessageId == emailId }
        _emails = Query(filter: predicate)
    }

    var body: some View {
        Group {
            if let email = emails.first {
                EmailDetailView(email: email)
                    .toolbar {
                        ToolbarItemGroup(placement: .primaryAction) {
                            Button {
                                reply(to: email)
                            } label: {
                                Label("Reply", systemImage: "arrowshape.turn.up.left")
                            }

                            Button {
                                replyAll(to: email)
                            } label: {
                                Label("Reply All", systemImage: "arrowshape.turn.up.left.2")
                            }

                            Button {
                                forward(email: email)
                            } label: {
                                Label("Forward", systemImage: "arrowshape.turn.up.right")
                            }

                            Divider()

                            Button {
                                Task {
                                    await appState.archiveEmail(email, modelContext: modelContext)
                                    dismiss()
                                }
                            } label: {
                                Label("Archive", systemImage: "archivebox")
                            }

                            Button {
                                Task {
                                    await appState.deleteEmail(email, modelContext: modelContext)
                                    dismiss()
                                }
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                    }
            } else {
                ContentUnavailableView(
                    "Email Not Found",
                    systemImage: "envelope.badge.shield.half.filled",
                    description: Text("The email may have been deleted or moved.")
                )
            }
        }
        .frame(minWidth: 600, minHeight: 400)
    }

    private func reply(to email: Email) {
        openWindow(value: ComposeRequest.reply(to: email))
    }

    private func replyAll(to email: Email) {
        openWindow(value: ComposeRequest.replyAll(to: email))
    }

    private func forward(email: Email) {
        openWindow(value: ComposeRequest.forward(email))
    }
}
