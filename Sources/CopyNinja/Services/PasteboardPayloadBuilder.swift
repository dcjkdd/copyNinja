import AppKit

enum PasteboardPayloadBuilder {
    static func makeTextItem(
        from item: ClipItem,
        mode: PasteMode,
        transformOptions: PasteTransformOptions
    ) -> NSPasteboardItem? {
        guard item.kind == .text, let text = item.text else {
            return nil
        }

        let pasteboardItem = NSPasteboardItem()

        switch mode {
        case .standard:
            if let rtfData = item.rtfData {
                pasteboardItem.setData(rtfData, forType: .rtf)
            }
            if let htmlData = item.htmlData {
                pasteboardItem.setData(htmlData, forType: .html)
            }
            guard pasteboardItem.setString(text, forType: .string) else {
                return nil
            }

        case .plainText:
            guard pasteboardItem.setString(text, forType: .string) else {
                return nil
            }

        case .transformed:
            let transformedText = PasteTransformer.transform(text, options: transformOptions)
            guard pasteboardItem.setString(transformedText, forType: .string) else {
                return nil
            }
        }

        return pasteboardItem
    }
}
