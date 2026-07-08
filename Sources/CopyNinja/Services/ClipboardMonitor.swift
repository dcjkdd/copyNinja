import AppKit

struct ClipboardSnapshot {
    var kind: ClipKind
    var text: String?
    var imageData: Data?

    func makeClipItem() -> ClipItem? {
        switch kind {
        case .text:
            guard let text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                return nil
            }

            let normalized = text.trimmingCharacters(in: .whitespacesAndNewlines)
            return ClipItem(
                kind: .text,
                title: normalized.singleLinePreview(maxLength: 80),
                preview: normalized.singleLinePreview(maxLength: 220),
                text: text
            )

        case .image:
            guard let imageData else {
                return nil
            }

            return ClipItem(
                kind: .image,
                title: "Image clip",
                preview: ByteCountFormatter.string(fromByteCount: Int64(imageData.count), countStyle: .file),
                imageData: imageData
            )
        }
    }
}

final class ClipboardMonitor {
    private let pasteboard: NSPasteboard
    private let onChange: (ClipboardSnapshot) -> Void
    private var timer: Timer?
    private var lastChangeCount: Int

    var isRunning: Bool {
        timer != nil
    }

    init(pasteboard: NSPasteboard = .general, onChange: @escaping (ClipboardSnapshot) -> Void) {
        self.pasteboard = pasteboard
        self.onChange = onChange
        lastChangeCount = pasteboard.changeCount
    }

    func start() {
        guard timer == nil else {
            return
        }

        timer = Timer.scheduledTimer(withTimeInterval: 0.45, repeats: true) { [weak self] _ in
            self?.checkPasteboard()
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    private func checkPasteboard() {
        guard pasteboard.changeCount != lastChangeCount else {
            return
        }

        lastChangeCount = pasteboard.changeCount

        if let string = pasteboard.string(forType: .string),
           !string.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            onChange(ClipboardSnapshot(kind: .text, text: string, imageData: nil))
            return
        }

        if let imageData = pasteboard.imageDataForCopyNinja {
            onChange(ClipboardSnapshot(kind: .image, text: nil, imageData: imageData))
        }
    }
}

private extension NSPasteboard {
    var imageDataForCopyNinja: Data? {
        data(forType: .png)
            ?? data(forType: .tiff)
            ?? data(forType: NSPasteboard.PasteboardType("public.jpeg"))
    }
}

private extension String {
    func singleLinePreview(maxLength: Int) -> String {
        let collapsed = components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")

        guard collapsed.count > maxLength else {
            return collapsed
        }

        let endIndex = collapsed.index(collapsed.startIndex, offsetBy: maxLength)
        return String(collapsed[..<endIndex]) + "..."
    }
}
