import Foundation

/// What a compose window is for: a new message, or a reply / reply all / forward
/// of an email. Passed to the compose `WindowGroup` with `openWindow(value:)`.
struct ComposeRequest: Codable, Hashable {
    enum Mode: String, Codable {
        case new, reply, replyAll, forward
    }

    var mode: Mode
    /// The email being answered or forwarded.
    var gmailMessageId: String?
    /// Makes each request distinct, so every click opens its own window
    /// instead of bringing an earlier one with the same value to the front.
    var id = UUID()

    static func new() -> ComposeRequest { ComposeRequest(mode: .new) }

    static func reply(to email: Email) -> ComposeRequest {
        ComposeRequest(mode: .reply, gmailMessageId: email.gmailMessageId)
    }

    static func replyAll(to email: Email) -> ComposeRequest {
        ComposeRequest(mode: .replyAll, gmailMessageId: email.gmailMessageId)
    }

    static func forward(_ email: Email) -> ComposeRequest {
        ComposeRequest(mode: .forward, gmailMessageId: email.gmailMessageId)
    }
}
