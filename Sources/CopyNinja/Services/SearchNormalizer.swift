import Foundation

enum SearchNormalizer {
    private static let maximumIndexedCharacters = 8_192

    static func normalize(_ value: String) -> String {
        let compatibilityNormalized = value.precomposedStringWithCompatibilityMapping
        let kanaNormalized = compatibilityNormalized.applyingTransform(
            .hiraganaToKatakana,
            reverse: true
        ) ?? compatibilityNormalized

        return kanaNormalized
            .lowercased()
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
    }

    static func indexString(_ value: String) -> String {
        normalize(String(value.prefix(maximumIndexedCharacters)))
    }
}
