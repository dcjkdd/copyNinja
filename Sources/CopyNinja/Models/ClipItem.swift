import Foundation

enum ClipKind: String, Codable, CaseIterable, Identifiable {
    case text
    case image

    var id: String { rawValue }

    var label: String {
        switch self {
        case .text:
            "Text"
        case .image:
            "Image"
        }
    }

    var systemImage: String {
        switch self {
        case .text:
            "text.alignleft"
        case .image:
            "photo"
        }
    }
}

struct ClipItem: Identifiable, Codable, Hashable {
    let id: UUID
    var kind: ClipKind
    var title: String
    var preview: String
    var text: String?
    var imageData: Data?
    var rtfData: Data?
    var htmlData: Data?
    var createdAt: Date
    var lastUsedAt: Date?
    var isFavorite: Bool
    var useCount: Int

    init(
        id: UUID = UUID(),
        kind: ClipKind,
        title: String,
        preview: String,
        text: String? = nil,
        imageData: Data? = nil,
        rtfData: Data? = nil,
        htmlData: Data? = nil,
        createdAt: Date = Date(),
        lastUsedAt: Date? = nil,
        isFavorite: Bool = false,
        useCount: Int = 0
    ) {
        self.id = id
        self.kind = kind
        self.title = title
        self.preview = preview
        self.text = text
        self.imageData = imageData
        self.rtfData = rtfData
        self.htmlData = htmlData
        self.createdAt = createdAt
        self.lastUsedAt = lastUsedAt
        self.isFavorite = isFavorite
        self.useCount = useCount
    }

    var searchableText: String {
        [title, preview, text]
            .compactMap { $0 }
            .joined(separator: " ")
    }

    var storageBytes: Int {
        let titleBytes = title.utf8.count
        let previewBytes = preview.utf8.count
        let plainTextBytes = text?.utf8.count ?? 0
        let imageBytes = imageData?.count ?? 0
        let richTextBytes = rtfData?.count ?? 0
        let htmlBytes = htmlData?.count ?? 0
        return titleBytes + previewBytes + plainTextBytes + imageBytes + richTextBytes + htmlBytes
    }

    func matchesClipboardText(_ value: String) -> Bool {
        kind == .text && text == value
    }

    func matchesImageData(_ data: Data) -> Bool {
        kind == .image && imageData == data
    }
}
