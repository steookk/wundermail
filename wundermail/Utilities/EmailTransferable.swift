import Foundation
import UniformTypeIdentifiers
import CoreTransferable

struct EmailTransferable: Transferable, Codable, Hashable {
    let gmailMessageId: String
    let threadId: String?
    let subject: String?
    let fromAddress: String?
    let snippet: String?

    init(from email: Email) {
        self.gmailMessageId = email.gmailMessageId
        self.threadId = email.threadId
        self.subject = email.subject
        self.fromAddress = email.fromAddress
        self.snippet = email.snippet
    }

    static var transferRepresentation: some TransferRepresentation {
        CodableRepresentation(contentType: .emailTransferable)
    }
}

extension UTType {
    static var emailTransferable: UTType {
        UTType(exportedAs: "com.wundermail.email")
    }
}
