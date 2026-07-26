import Foundation
import SQLite3

protocol ClipStore {
    func load() throws -> [ClipItem]
    func save(_ clips: [ClipItem]) throws
}

enum ClipStoreError: LocalizedError {
    case openDatabase(String)
    case prepareStatement(String)
    case executeStatement(String)
    case bindValue(String)

    var errorDescription: String? {
        switch self {
        case .openDatabase(let message):
            "Could not open clipboard database: \(message)"
        case .prepareStatement(let message):
            "Could not prepare database statement: \(message)"
        case .executeStatement(let message):
            "Could not execute database statement: \(message)"
        case .bindValue(let message):
            "Could not bind database value: \(message)"
        }
    }
}

final class SQLiteClipStore: ClipStore {
    private let directoryURL: URL
    private let databaseURL: URL
    private let legacyJSONURL: URL

    init(fileManager: FileManager = .default) {
        let appSupportURL = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        directoryURL = appSupportURL.appendingPathComponent("copyNinja", isDirectory: true)
        databaseURL = directoryURL.appendingPathComponent("clips.sqlite3")
        legacyJSONURL = directoryURL.appendingPathComponent("clips.json")
    }

    init(directoryURL: URL) {
        self.directoryURL = directoryURL
        databaseURL = directoryURL.appendingPathComponent("clips.sqlite3")
        legacyJSONURL = directoryURL.appendingPathComponent("clips.json")
    }

    func load() throws -> [ClipItem] {
        try withDatabase { database in
            if try isDatabaseEmpty(database), let migratedClips = try migrateLegacyJSONIfNeeded(database) {
                return migratedClips
            }

            return try readClips(from: database)
        }
    }

    func save(_ clips: [ClipItem]) throws {
        try withDatabase { database in
            try execute("BEGIN IMMEDIATE TRANSACTION", database: database)

            do {
                try execute("DELETE FROM clips", database: database)
                try insert(clips, into: database)
                try execute("COMMIT TRANSACTION", database: database)
            } catch {
                try? execute("ROLLBACK TRANSACTION", database: database)
                throw error
            }
        }
    }

    private func withDatabase<T>(_ body: (OpaquePointer) throws -> T) throws -> T {
        try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)

        var database: OpaquePointer?
        guard sqlite3_open(databaseURL.path, &database) == SQLITE_OK, let database else {
            let message = database.map(errorMessage) ?? "unknown error"
            sqlite3_close(database)
            throw ClipStoreError.openDatabase(message)
        }

        do {
            try configure(database)
            let result = try body(database)
            sqlite3_close(database)
            return result
        } catch {
            sqlite3_close(database)
            throw error
        }
    }

    private func configure(_ database: OpaquePointer) throws {
        try execute("PRAGMA journal_mode = WAL", database: database)
        try execute("PRAGMA foreign_keys = ON", database: database)
        try execute(
            """
            CREATE TABLE IF NOT EXISTS clips (
                id TEXT PRIMARY KEY NOT NULL,
                position INTEGER NOT NULL,
                kind TEXT NOT NULL,
                title TEXT NOT NULL,
                preview TEXT NOT NULL,
                text TEXT,
                image_data BLOB,
                rtf_data BLOB,
                html_data BLOB,
                created_at REAL NOT NULL,
                last_used_at REAL,
                is_favorite INTEGER NOT NULL,
                use_count INTEGER NOT NULL
            )
            """,
            database: database
        )
        try addColumnIfNeeded("rtf_data", definition: "BLOB", database: database)
        try addColumnIfNeeded("html_data", definition: "BLOB", database: database)
        try execute("CREATE INDEX IF NOT EXISTS idx_clips_position ON clips(position)", database: database)
        try execute("CREATE INDEX IF NOT EXISTS idx_clips_created_at ON clips(created_at)", database: database)
    }

    private func readClips(from database: OpaquePointer) throws -> [ClipItem] {
        let sql = """
            SELECT id, kind, title, preview, text, image_data, rtf_data, html_data,
                   created_at, last_used_at, is_favorite, use_count
            FROM clips
            ORDER BY position ASC
            """

        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(database, sql, -1, &statement, nil) == SQLITE_OK, let statement else {
            throw ClipStoreError.prepareStatement(errorMessage(database))
        }

        defer {
            sqlite3_finalize(statement)
        }

        var clips: [ClipItem] = []
        var stepResult = sqlite3_step(statement)

        while stepResult == SQLITE_ROW {
            guard
                let idString = sqlite3_column_text(statement, 0).map({ String(cString: $0) }),
                let id = UUID(uuidString: idString),
                let kindString = sqlite3_column_text(statement, 1).map({ String(cString: $0) }),
                let kind = ClipKind(rawValue: kindString),
                let title = sqlite3_column_text(statement, 2).map({ String(cString: $0) }),
                let preview = sqlite3_column_text(statement, 3).map({ String(cString: $0) })
            else {
                continue
            }

            let text = sqlite3_column_text(statement, 4).map { String(cString: $0) }
            let imageData = blobData(from: statement, index: 5)
            let rtfData = blobData(from: statement, index: 6)
            let htmlData = blobData(from: statement, index: 7)
            let createdAt = Date(timeIntervalSince1970: sqlite3_column_double(statement, 8))
            let lastUsedAt = sqlite3_column_type(statement, 9) == SQLITE_NULL
                ? nil
                : Date(timeIntervalSince1970: sqlite3_column_double(statement, 9))
            let isFavorite = sqlite3_column_int(statement, 10) == 1
            let useCount = Int(sqlite3_column_int(statement, 11))

            clips.append(
                ClipItem(
                    id: id,
                    kind: kind,
                    title: title,
                    preview: preview,
                    text: text,
                    imageData: imageData,
                    rtfData: rtfData,
                    htmlData: htmlData,
                    createdAt: createdAt,
                    lastUsedAt: lastUsedAt,
                    isFavorite: isFavorite,
                    useCount: useCount
                )
            )

            stepResult = sqlite3_step(statement)
        }

        guard stepResult == SQLITE_DONE else {
            throw ClipStoreError.executeStatement(errorMessage(database))
        }

        return clips
    }

    private func insert(_ clips: [ClipItem], into database: OpaquePointer) throws {
        let sql = """
            INSERT INTO clips (
                id, position, kind, title, preview, text, image_data, rtf_data, html_data,
                created_at, last_used_at, is_favorite, use_count
            )
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            """

        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(database, sql, -1, &statement, nil) == SQLITE_OK, let statement else {
            throw ClipStoreError.prepareStatement(errorMessage(database))
        }

        defer {
            sqlite3_finalize(statement)
        }

        for (position, clip) in clips.enumerated() {
            sqlite3_reset(statement)
            sqlite3_clear_bindings(statement)

            try bind(clip.id.uuidString, to: statement, at: 1, database: database)
            guard sqlite3_bind_int(statement, 2, Int32(position)) == SQLITE_OK else {
                throw ClipStoreError.bindValue(errorMessage(database))
            }
            try bind(clip.kind.rawValue, to: statement, at: 3, database: database)
            try bind(clip.title, to: statement, at: 4, database: database)
            try bind(clip.preview, to: statement, at: 5, database: database)
            try bindNullable(clip.text, to: statement, at: 6, database: database)
            try bindNullable(clip.imageData, to: statement, at: 7, database: database)
            try bindNullable(clip.rtfData, to: statement, at: 8, database: database)
            try bindNullable(clip.htmlData, to: statement, at: 9, database: database)
            guard sqlite3_bind_double(statement, 10, clip.createdAt.timeIntervalSince1970) == SQLITE_OK else {
                throw ClipStoreError.bindValue(errorMessage(database))
            }

            if let lastUsedAt = clip.lastUsedAt {
                guard sqlite3_bind_double(statement, 11, lastUsedAt.timeIntervalSince1970) == SQLITE_OK else {
                    throw ClipStoreError.bindValue(errorMessage(database))
                }
            } else if sqlite3_bind_null(statement, 11) != SQLITE_OK {
                throw ClipStoreError.bindValue(errorMessage(database))
            }

            guard sqlite3_bind_int(statement, 12, clip.isFavorite ? 1 : 0) == SQLITE_OK,
                  sqlite3_bind_int(statement, 13, Int32(clip.useCount)) == SQLITE_OK else {
                throw ClipStoreError.bindValue(errorMessage(database))
            }

            guard sqlite3_step(statement) == SQLITE_DONE else {
                throw ClipStoreError.executeStatement(errorMessage(database))
            }
        }
    }

    private func isDatabaseEmpty(_ database: OpaquePointer) throws -> Bool {
        let sql = "SELECT COUNT(*) FROM clips"
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(database, sql, -1, &statement, nil) == SQLITE_OK, let statement else {
            throw ClipStoreError.prepareStatement(errorMessage(database))
        }

        defer {
            sqlite3_finalize(statement)
        }

        guard sqlite3_step(statement) == SQLITE_ROW else {
            return true
        }

        return sqlite3_column_int(statement, 0) == 0
    }

    private func addColumnIfNeeded(
        _ columnName: String,
        definition: String,
        database: OpaquePointer
    ) throws {
        guard try !columnNames(in: database).contains(columnName) else {
            return
        }

        try execute(
            "ALTER TABLE clips ADD COLUMN \(columnName) \(definition)",
            database: database
        )
    }

    private func columnNames(in database: OpaquePointer) throws -> Set<String> {
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(database, "PRAGMA table_info(clips)", -1, &statement, nil) == SQLITE_OK,
              let statement else {
            throw ClipStoreError.prepareStatement(errorMessage(database))
        }

        defer {
            sqlite3_finalize(statement)
        }

        var names = Set<String>()
        var stepResult = sqlite3_step(statement)

        while stepResult == SQLITE_ROW {
            if let name = sqlite3_column_text(statement, 1) {
                names.insert(String(cString: name))
            }
            stepResult = sqlite3_step(statement)
        }

        guard stepResult == SQLITE_DONE else {
            throw ClipStoreError.executeStatement(errorMessage(database))
        }

        return names
    }

    private func migrateLegacyJSONIfNeeded(_ database: OpaquePointer) throws -> [ClipItem]? {
        guard FileManager.default.fileExists(atPath: legacyJSONURL.path) else {
            return nil
        }

        let data = try Data(contentsOf: legacyJSONURL)
        let clips = try JSONDecoder.copyNinja.decode([ClipItem].self, from: data)
        try insert(clips, into: database)

        let migratedURL = legacyJSONURL.deletingPathExtension().appendingPathExtension("json.migrated")
        if FileManager.default.fileExists(atPath: migratedURL.path) {
            try FileManager.default.removeItem(at: migratedURL)
        }
        try FileManager.default.moveItem(at: legacyJSONURL, to: migratedURL)

        return clips
    }

    private func execute(_ sql: String, database: OpaquePointer) throws {
        guard sqlite3_exec(database, sql, nil, nil, nil) == SQLITE_OK else {
            throw ClipStoreError.executeStatement(errorMessage(database))
        }
    }

    private func bind(_ value: String, to statement: OpaquePointer, at index: Int32, database: OpaquePointer) throws {
        guard sqlite3_bind_text(statement, index, value, -1, transientDestructor) == SQLITE_OK else {
            throw ClipStoreError.bindValue(errorMessage(database))
        }
    }

    private func bindNullable(_ value: String?, to statement: OpaquePointer, at index: Int32, database: OpaquePointer) throws {
        guard let value else {
            guard sqlite3_bind_null(statement, index) == SQLITE_OK else {
                throw ClipStoreError.bindValue(errorMessage(database))
            }
            return
        }

        try bind(value, to: statement, at: index, database: database)
    }

    private func bindNullable(_ value: Data?, to statement: OpaquePointer, at index: Int32, database: OpaquePointer) throws {
        guard let value else {
            guard sqlite3_bind_null(statement, index) == SQLITE_OK else {
                throw ClipStoreError.bindValue(errorMessage(database))
            }
            return
        }

        let result = value.withUnsafeBytes { buffer in
            sqlite3_bind_blob(statement, index, buffer.baseAddress, Int32(value.count), transientDestructor)
        }

        guard result == SQLITE_OK else {
            throw ClipStoreError.bindValue(errorMessage(database))
        }
    }

    private func blobData(from statement: OpaquePointer, index: Int32) -> Data? {
        guard sqlite3_column_type(statement, index) != SQLITE_NULL,
              let bytes = sqlite3_column_blob(statement, index) else {
            return nil
        }

        return Data(bytes: bytes, count: Int(sqlite3_column_bytes(statement, index)))
    }

    private func errorMessage(_ database: OpaquePointer) -> String {
        sqlite3_errmsg(database).map { String(cString: $0) } ?? "unknown error"
    }
}

private let transientDestructor = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

private extension JSONDecoder {
    static var copyNinja: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
