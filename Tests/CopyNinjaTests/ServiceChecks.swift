import AppKit
import Foundation
import SQLite3

@main
enum ServiceChecks {
    @MainActor
    static func main() {
        checkSensitivePasteboardMarkers()
        checkSelfWriteGate()
        checkRichTextCaptureAndPlainTextPayload()
        checkDatabaseRichTextMigration()
        checkSearchNormalizationAndIndex()
        checkPasteTransforms()
        print("copyNinja service checks passed")
    }

    private static func checkSensitivePasteboardMarkers() {
        let concealed = NSPasteboardItem()
        concealed.setString("secret", forType: .copyNinjaConcealed)
        require(PasteboardSafety.shouldIgnore(items: [concealed]), "concealed marker")

        let ordinary = NSPasteboardItem()
        ordinary.setString("ordinary", forType: .string)
        require(!PasteboardSafety.shouldIgnore(items: [ordinary]), "ordinary pasteboard item")
    }

    private static func checkSelfWriteGate() {
        let gate = PasteboardWriteGate()
        gate.noteSelfWrite(changeCount: 42)
        require(gate.isSelfWrite(changeCount: 42), "recorded self-write")
        require(!gate.isSelfWrite(changeCount: 43), "unrelated pasteboard write")
    }

    private static func checkRichTextCaptureAndPlainTextPayload() {
        let rtfData = Data("{\\rtf1 rich}".utf8)
        let htmlData = Data("<b>rich</b>".utf8)
        let snapshot = ClipboardSnapshot(
            kind: .text,
            text: "rich",
            imageData: nil,
            rtfData: rtfData,
            htmlData: htmlData
        )
        guard let clip = snapshot.makeClipItem() else {
            fatalError("rich-text snapshot did not produce a clip")
        }

        require(clip.rtfData == rtfData, "RTF capture")
        require(clip.htmlData == htmlData, "HTML capture")

        let options = PasteTransformOptions(
            convertsToHalfWidth: false,
            removesTrackingParameters: false,
            tidiesWhitespace: false
        )
        let standard = PasteboardPayloadBuilder.makeTextItem(
            from: clip,
            mode: .standard,
            transformOptions: options
        )
        let plain = PasteboardPayloadBuilder.makeTextItem(
            from: clip,
            mode: .plainText,
            transformOptions: options
        )

        require(standard?.data(forType: .rtf) == rtfData, "standard paste retains RTF")
        require(standard?.data(forType: .html) == htmlData, "standard paste retains HTML")
        require(plain?.string(forType: .string) == "rich", "plain paste retains string")
        require(plain?.data(forType: .rtf) == nil, "plain paste removes RTF")
        require(plain?.data(forType: .html) == nil, "plain paste removes HTML")
    }

    private static func checkDatabaseRichTextMigration() {
        let directoryURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("copyNinja-tests-\(UUID().uuidString)", isDirectory: true)
        defer {
            try? FileManager.default.removeItem(at: directoryURL)
        }

        try? FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        let databaseURL = directoryURL.appendingPathComponent("clips.sqlite3")
        var database: OpaquePointer?
        require(sqlite3_open(databaseURL.path, &database) == SQLITE_OK, "open legacy database")
        guard let database else {
            fatalError("legacy database handle unavailable")
        }

        let legacySchema = """
            CREATE TABLE clips (
                id TEXT PRIMARY KEY NOT NULL,
                position INTEGER NOT NULL,
                kind TEXT NOT NULL,
                title TEXT NOT NULL,
                preview TEXT NOT NULL,
                text TEXT,
                image_data BLOB,
                created_at REAL NOT NULL,
                last_used_at REAL,
                is_favorite INTEGER NOT NULL,
                use_count INTEGER NOT NULL
            )
            """
        require(sqlite3_exec(database, legacySchema, nil, nil, nil) == SQLITE_OK, "legacy schema")
        sqlite3_close(database)

        let store = SQLiteClipStore(directoryURL: directoryURL)
        require((try? store.load())?.isEmpty == true, "legacy schema migration")

        let richClip = ClipItem(
            kind: .text,
            title: "rich",
            preview: "rich",
            text: "rich",
            rtfData: Data("{\\rtf1 rich}".utf8),
            htmlData: Data("<b>rich</b>".utf8)
        )

        do {
            try store.save([richClip])
            let reloaded = try store.load()
            require(reloaded.first?.rtfData == richClip.rtfData, "persisted RTF")
            require(reloaded.first?.htmlData == richClip.htmlData, "persisted HTML")
        } catch {
            fatalError("rich-text database check failed: \(error)")
        }
    }

    @MainActor
    private static func checkSearchNormalizationAndIndex() {
        require(
            SearchNormalizer.normalize("ＡＢＣ  カタカナ")
                == SearchNormalizer.normalize("abc\nかたかな"),
            "width, case, kana, and whitespace normalization"
        )

        let item = ClipItem(
            kind: .text,
            title: "ＡＢＣ カタカナ",
            preview: "",
            text: "ＡＢＣ カタカナ"
        )
        let index = ClipSearchIndex()
        index.rebuild(with: [item])
        require(
            index.filter([item], query: "abc かたかな").map(\.id) == [item.id],
            "cached normalized search"
        )
    }

    private static func checkPasteTransforms() {
        let cleanURLOptions = PasteTransformOptions(
            convertsToHalfWidth: false,
            removesTrackingParameters: true,
            tidiesWhitespace: false
        )
        require(
            PasteTransformer.transform(
                "参考 https://example.com/a?utm_source=test&keep=yes ，谢谢",
                options: cleanURLOptions
            ) == "参考 https://example.com/a?keep=yes ，谢谢",
            "embedded URL cleanup"
        )

        let textOptions = PasteTransformOptions(
            convertsToHalfWidth: true,
            removesTrackingParameters: false,
            tidiesWhitespace: true
        )
        require(
            PasteTransformer.transform("ＡＢＣ　 １２３", options: textOptions) == "ABC 123",
            "width and whitespace transform"
        )
    }

    private static func require(
        _ condition: @autoclosure () -> Bool,
        _ name: String
    ) {
        guard condition() else {
            fatalError("check failed: \(name)")
        }
    }
}
