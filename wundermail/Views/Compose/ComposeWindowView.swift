import SwiftUI

struct ComposeWindowView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var toRecipients: [String] = []
    @State private var ccRecipients: [String] = []
    @State private var bccRecipients: [String] = []
    @State private var subject = ""
    @State private var messageBody = ""
    @State private var showCc = false
    @State private var showBcc = false
    @State private var isSending = false
    @State private var errorMessage: String?

    var replyTo: Email?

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
        guard let email = replyTo else { return }

        if let replyTo = email.replyTo {
            toRecipients = [replyTo]
        } else if let from = email.fromAddress {
            toRecipients = [from]
        }

        subject = email.subject?.hasPrefix("Re:") == true
            ? email.subject ?? ""
            : "Re: \(email.subject ?? "")"

        // Add quoted original message
        let date = email.internalDate?.formatted() ?? ""
        let from = email.senderDisplayName
        messageBody = "\n\n\nOn \(date), \(from) wrote:\n\n> \(email.snippet ?? "")"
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
                    threadId: replyTo?.threadId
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
    ComposeWindowView()
        .environmentObject(AppState())
}
