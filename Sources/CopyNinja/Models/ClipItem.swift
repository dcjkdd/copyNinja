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
        title.utf8.count
            + preview.utf8.count
            + (text?.utf8.count ?? 0)
            + (imageData?.count ?? 0)
    }

    func matchesClipboardText(_ value: String) -> Bool {
        kind == .text && text == value
    }

    func matchesImageData(_ data: Data) -> Bool {
        kind == .image && imageData == data
    }
}
