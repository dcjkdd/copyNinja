import Foundation

@MainActor
final class ClipSearchIndex {
    private var normalizedTextByID: [ClipItem.ID: String] = [:]

    func rebuild(with clips: [ClipItem]) {
        normalizedTextByID = Dictionary(
            uniqueKeysWithValues: clips.map { item in
                (item.id, SearchNormalizer.indexString(item.searchableText))
            }
        )
    }

    func insertOrUpdate(_ item: ClipItem) {
        normalizedTextByID[item.id] = SearchNormalizer.indexString(item.searchableText)
    }

    func remove(_ item: ClipItem) {
        normalizedTextByID.removeValue(forKey: item.id)
    }

    func retain(ids: Set<ClipItem.ID>) {
        normalizedTextByID = normalizedTextByID.filter { ids.contains($0.key) }
    }

    func filter(_ clips: [ClipItem], query: String) -> [ClipItem] {
        let normalizedQuery = SearchNormalizer.normalize(query)
        guard !normalizedQuery.isEmpty else {
            return clips
        }

        return clips.filter { item in
            let indexedText: String

            if let cachedText = normalizedTextByID[item.id] {
                indexedText = cachedText
            } else {
                let normalizedText = SearchNormalizer.indexString(item.searchableText)
                normalizedTextByID[item.id] = normalizedText
                indexedText = normalizedText
            }

            return indexedText.contains(normalizedQuery)
        }
    }
}
