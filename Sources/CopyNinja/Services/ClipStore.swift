import Foundation

protocol ClipStore {
    func load() throws -> [ClipItem]
    func save(_ clips: [ClipItem]) throws
}

final class FileClipStore: ClipStore {
    private let directoryURL: URL
    private let fileURL: URL

    init(fileManager: FileManager = .default) {
        let appSupportURL = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        directoryURL = appSupportURL.appendingPathComponent("copyNinja", isDirectory: true)
        fileURL = directoryURL.appendingPathComponent("clips.json")
    }

    func load() throws -> [ClipItem] {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return []
        }

        let data = try Data(contentsOf: fileURL)
        return try JSONDecoder.copyNinja.decode([ClipItem].self, from: data)
    }

    func save(_ clips: [ClipItem]) throws {
        try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        let data = try JSONEncoder.copyNinja.encode(clips)
        try data.write(to: fileURL, options: [.atomic])
    }
}

private extension JSONEncoder {
    static var copyNinja: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }
}

private extension JSONDecoder {
    static var copyNinja: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
