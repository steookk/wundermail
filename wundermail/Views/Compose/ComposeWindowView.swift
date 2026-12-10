import SwiftUI
import SwiftData

struct ComposeWindowView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var toRecipients: [String] = []
    @State private var ccRecipients: [String] = []
    @State private var bccRecipients: [String] = []
    @State private var subject = ""
    @State private var messageBody = ""
    @State private var showCc = false
    @State private var showBcc = false
    @State private var isSending = false
    @State private var errorMessage: String?

    var request: ComposeRequest = .new()
    /// The email being replied to or forwarded, looked up from `request`.
    @State private var original: Email?
    @State private var didPrefill = false

    var body: some View {
        VStack(spacing: 0) {
            // Header fields
            VStack(spacing: 0) {
                // From
                HStack {
                    Text("From:")
                        .foregroundStyle(.secondary)
                        .frame(width: 50, alignment: .trailing)

                    Text(appState.currentAccount?.emailAddress ?? "")
                        .foregroundStyle(.primary)

                    Spacer()
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)

                Divider()

                // To
                RecipientFieldView(
                    label: "To:",
                    recipients: $toRecipients,
                    showExpandButton: !showCc,
                    onExpand: { showCc = true }
                )

                Divider()

                // Cc (optional)
                if showCc {
                    RecipientFieldView(
                        label: "Cc:",
                        recipients: $ccRecipients,
                        showExpandButton: !showBcc,
                        onExpand: { showBcc = true }
                    )
                    Divider()
                }

                // Bcc (optional)
                if showBcc {
                    RecipientFieldView(
                        label: "Bcc:",
                        recipients: $bccRecipients,
                        showExpandButton: false,
                        onExpand: {}
                    )
                    Divider()
                }

                // Subject
                HStack {
                    Text("Subject:")
                        .foregroundStyle(.secondary)
                        .frame(width: 50, alignment: .trailing)

                    TextField("", text: $subject)
                        .textFieldStyle(.plain)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)

                Divider()
            }
            .background(Color(.textBackgroundColor))

            // Body editor
            TextEditor(text: $messageBody)
                .font(.body)
                .scrollContentBackground(.hidden)
                .padding(12)

            // Error message
            if let error = errorMessage {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 8)
            }

            Divider()

            // Bottom toolbar
            HStack {
                Button {
                    dismiss()
                } label: {
                    Text("Discard")
                }
                .keyboardShortcut(.escape, modifiers: [])

                Spacer()

                Button {
                    send()
                } label: {
                    HStack(spacing: 6) {
                        if isSending {
                            ProgressView()
                                .controlSize(.small)
                        }
                        Text("Send")
                    }
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(toRecipients.isEmpty || isSending)
            }
            .padding(12)
        }
        .frame(minWidth: 500, minHeight: 400)
        .onAppear {
            prefillForReply()
        }
    }

    private func prefillForReply() {
        guard !didPrefill else { return }
        didPrefill = true

        guard request.mode != .new, let messageId = request.gmailMessageId else { return }
        let descriptor = FetchDescriptor<Email>(predicate: #Predicate { $0.gmailMessageId == messageId })
        guard let email = try? modelContext.fetch(descriptor).first else { return }
        original = email

        let originalSubject = email.subject ?? ""
        let date = email.internalDate?.formatted() ?? ""
        let from = email.senderDisplayName
        let quotedBody = (email.bodyPlainText ?? email.snippet ?? "")
            .components(separatedBy: .newlines)
            .map { "> \($0)" }
            .joined(separator: "\n")

        switch request.mode {
        case .new:
            break
        case .reply, .replyAll:
            let sender = email.replyTo.flatMap { GmailMessageParser.parseEmailAddressList($0).first } ?? email.fromAddress
            if let sender {
                toRecipients = [sender]
            }
            if request.mode == .replyAll {
                let me = appState.currentAccount?.emailAddress.lowercased()
                let others = (email.toAddresses + email.ccAddresses).filter {
                    $0.lowercased() != me && !toRecipients.contains($0)
                }
                if !others.isEmpty {
                    ccRecipients = others
                    showCc = true
                }
            }
            subject = originalSubject.lowercased().hasPrefix("re:") ? originalSubject : "Re: \(originalSubject)"
            messageBody = "\n\n\nOn \(date), \(from) wrote:\n\n\(quotedBody)"
        case .forward:
            subject = originalSubject.lowercased().hasPrefix("fwd:") ? originalSubject : "Fwd: \(originalSubject)"
            messageBody = """


            ---------- Forwarded message ---------
            From: \(from)\(email.fromAddress.map { " <\($0)>" } ?? "")
            Date: \(date)
            Subject: \(originalSubject)
            To: \(email.toAddresses.joined(separator: ", "))

            \(email.bodyPlainText ?? email.snippet ?? "")
            """
        }
    }

    private func send() {
        isSending = true
        errorMessage = nil

        Task {
            do {
                try await appState.sendEmail(
                    to: toRecipients,
                    cc: ccRecipients,
                    bcc: bccRecipients,
                    subject: subject,
                    body: messageBody,
                    // A forward starts a new conversation; replies stay in the thread
                    threadId: request.mode == .forward ? nil : original?.threadId
                )
                dismiss()
            } catch {
                errorMessage = error.localizedDescription
                isSending = false
            }
        }
    }
}

#Preview {
    ComposeWindowView(request: .new())
        .environmentObject(AppState())
}
