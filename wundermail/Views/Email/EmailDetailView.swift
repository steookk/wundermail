import SwiftUI
import WebKit

struct EmailDetailView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.modelContext) private var modelContext

    let email: Email
    /// The click preview passes `false` because selecting the email already marks it read.
    var marksAsReadOnAppear = true
    @State private var showQuickLook = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                // Header
                emailHeader

                Divider()

                // Body
                emailBody
                    .padding(16)

                // Attachments
                if !email.attachments.isEmpty {
                    Divider()
                    attachmentsSection
                }
            }
        }
        .background(Color(.textBackgroundColor))
        .onAppear {
            if marksAsReadOnAppear {
                markAsRead()
            }
        }
    }

    private var emailHeader: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Subject
            Text(email.subject ?? "(No Subject)")
                .font(.title2)
                .fontWeight(.semibold)

            // From/To info
            HStack(alignment: .top, spacing: 12) {
                // Avatar placeholder
                Circle()
                    .fill(Color.accentColor.opacity(0.2))
                    .frame(width: 44, height: 44)
                    .overlay {
                        Text(email.senderDisplayName.prefix(1).uppercased())
                            .font(.headline)
                            .foregroundStyle(.accent)
                    }

                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(email.senderDisplayName)
                            .font(.headline)

                        if let address = email.fromAddress {
                            Text("<\(address)>")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }

                    HStack(spacing: 4) {
                        Text("To:")
                            .foregroundStyle(.secondary)

                        Text(email.toAddresses.joined(separator: ", "))
                            .lineLimit(1)
                    }
                    .font(.caption)

                    if !email.ccAddresses.isEmpty {
                        HStack(spacing: 4) {
                            Text("Cc:")
                                .foregroundStyle(.secondary)

                            Text(email.ccAddresses.joined(separator: ", "))
                                .lineLimit(1)
                        }
                        .font(.caption)
                    }
                }

                Spacer()

                // Date
                VStack(alignment: .trailing, spacing: 4) {
                    Text(email.internalDate?.formatted(date: .abbreviated, time: .shortened) ?? "")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    // Star button
                    Button {
                        Task {
                            await appState.starEmail(email, modelContext: modelContext)
                        }
                    } label: {
                        Image(systemName: email.isStarred ? "star.fill" : "star")
                            .foregroundStyle(email.isStarred ? .yellow : .secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(16)
    }

    private var emailBody: some View {
        Group {
            if let html = email.bodyHTML {
                HTMLView(htmlContent: html)
                    .frame(minHeight: 300)
            } else if let plainText = email.bodyPlainText {
                Text(plainText)
                    .font(.body)
                    .textSelection(.enabled)
            } else {
                Text("No content")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var attachmentsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Attachments")
                .font(.headline)
                .padding(.horizontal, 16)
                .padding(.top, 12)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(email.attachments) { attachment in
                        AttachmentCard(attachment: attachment)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
            }
        }
    }

    private func markAsRead() {
        if !email.isRead {
            Task {
                await appState.markAsRead(email, modelContext: modelContext)
            }
        }
    }
}

struct AttachmentCard: View {
    let attachment: Attachment

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: attachment.iconName)
                .font(.title)
                .foregroundStyle(.secondary)
                .frame(width: 48, height: 48)
                .background(Color.secondary.opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 8))

            VStack(spacing: 2) {
                Text(attachment.filename)
                    .font(.caption)
                    .lineLimit(1)

                Text(attachment.formattedSize)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: 100)
        .padding(8)
        .background(Color(.textBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.secondary.opacity(0.2), lineWidth: 1)
        }
    }
}

// MARK: - HTML View

/// Shared setup for the HTML email web views.
///
/// Email HTML is untrusted, so scripts are off, and clicking a link opens it in
/// the default browser instead of navigating inside the preview. The page is only
/// reloaded when the HTML actually changes, so unrelated SwiftUI updates (like
/// starring the email) don't flicker it or reset its scroll position.
@MainActor
final class HTMLViewCoordinator: NSObject, WKNavigationDelegate {
    var loadedHTML: String?

    static func makeWebView(coordinator: HTMLViewCoordinator) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.defaultWebpagePreferences.allowsContentJavaScript = false
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = coordinator
        return webView
    }

    func load(_ htmlContent: String, into webView: WKWebView, darkModeColor: String?) {
        guard htmlContent != loadedHTML else { return }
        loadedHTML = htmlContent
        let darkModeRule = darkModeColor.map { "@media (prefers-color-scheme: dark) { body { color: \($0); } }" } ?? ""
        let styledHTML = """
        <!DOCTYPE html>
        <html>
        <head>
            <meta name="viewport" content="width=device-width, initial-scale=1">
            <style>
                body {
                    font-family: -apple-system, BlinkMacSystemFont, sans-serif;
                    font-size: 14px;
                    line-height: 1.5;
                    color: #333;
                    padding: 0;
                    margin: 0;
                }
                \(darkModeRule)
                img { max-width: 100%; height: auto; }
                a { color: #007AFF; }
            </style>
        </head>
        <body>\(htmlContent)</body>
        </html>
        """
        webView.loadHTMLString(styledHTML, baseURL: nil)
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction
    ) async -> WKNavigationActionPolicy {
        // Allow the initial loadHTMLString; send anything the user clicks to the browser
        if navigationAction.navigationType == .linkActivated, let url = navigationAction.request.url {
            #if os(macOS)
            NSWorkspace.shared.open(url)
            #else
            await UIApplication.shared.open(url)
            #endif
            return .cancel
        }
        let url = navigationAction.request.url
        let isInitialLoad = url == nil || url?.absoluteString == "about:blank"
        return isInitialLoad ? .allow : .cancel
    }
}

#if os(macOS)
struct HTMLView: NSViewRepresentable {
    let htmlContent: String

    func makeCoordinator() -> HTMLViewCoordinator { HTMLViewCoordinator() }

    func makeNSView(context: Context) -> WKWebView {
        let webView = HTMLViewCoordinator.makeWebView(coordinator: context.coordinator)
        webView.setValue(false, forKey: "drawsBackground")
        return webView
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        context.coordinator.load(htmlContent, into: webView, darkModeColor: "#eee")
    }
}
#else
struct HTMLView: UIViewRepresentable {
    let htmlContent: String

    func makeCoordinator() -> HTMLViewCoordinator { HTMLViewCoordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let webView = HTMLViewCoordinator.makeWebView(coordinator: context.coordinator)
        webView.isOpaque = false
        webView.backgroundColor = .clear
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        context.coordinator.load(htmlContent, into: webView, darkModeColor: "#eee")
    }
}
#endif
