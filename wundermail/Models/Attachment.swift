import Foundation
import SwiftData

@Model
final class Attachment {
    @Attribute(.unique) var attachmentId: UUID
    var filename: String
    var mimeType: String
    var size: Int64
    var gmailAttachmentId: String?

    var email: Email?

    init(
        attachmentId: UUID = UUID(),
        filename: String,
        mimeType: String,
        size: Int64,
        gmailAttachmentId: String? = nil
    ) {
        self.attachmentId = attachmentId
        self.filename = filename
        self.mimeType = mimeType
        self.size = size
        self.gmailAttachmentId = gmailAttachmentId
    }

    var formattedSize: String {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        return formatter.string(fromByteCount: size)
    }

    var iconName: String {
        switch mimeType.lowercased() {
        case let type where type.contains("pdf"):
            return "doc.fill"
        case let type where type.contains("image"):
            return "photo.fill"
        case let type where type.contains("video"):
            return "video.fill"
        case let type where type.contains("audio"):
            return "music.note"
        case let type where type.contains("zip") || type.contains("compressed"):
            return "doc.zipper"
        case let type where type.contains("text"):
            return "doc.text.fill"
        default:
            return "doc.fill"
        }
    }
}
