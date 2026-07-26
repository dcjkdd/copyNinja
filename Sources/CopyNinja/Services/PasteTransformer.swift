import Foundation

struct PasteTransformOptions {
    var convertsToHalfWidth: Bool
    var removesTrackingParameters: Bool
    var tidiesWhitespace: Bool
}

enum PasteTransformer {
    private static let linkDetector = try? NSDataDetector(
        types: NSTextCheckingResult.CheckingType.link.rawValue
    )
    private static let trackingParameterNames: Set<String> = [
        "fbclid",
        "gclid",
        "dclid",
        "gbraid",
        "wbraid",
        "mc_cid",
        "mc_eid",
        "mkt_tok",
        "msclkid",
        "ref",
        "ref_src",
        "igshid"
    ]

    static func transform(_ value: String, options: PasteTransformOptions) -> String {
        var result = value

        if options.removesTrackingParameters {
            result = removingTrackingParameters(from: result)
        }

        if options.convertsToHalfWidth {
            result = convertingToHalfWidth(result)
        }

        if options.tidiesWhitespace {
            result = tidyingWhitespace(result)
        }

        return result
    }

    private static func removingTrackingParameters(from value: String) -> String {
        guard let linkDetector else {
            return value
        }

        let fullRange = NSRange(value.startIndex..<value.endIndex, in: value)
        let matches = linkDetector.matches(in: value, options: [], range: fullRange)
        let mutableValue = NSMutableString(string: value)

        for match in matches.reversed() {
            let originalURL = (value as NSString).substring(with: match.range)
            guard let cleanedURL = removingTrackingParameters(fromURLString: originalURL),
                  cleanedURL != originalURL else {
                continue
            }

            mutableValue.replaceCharacters(in: match.range, with: cleanedURL)
        }

        return mutableValue as String
    }

    private static func removingTrackingParameters(fromURLString value: String) -> String? {
        guard var components = URLComponents(string: value),
              let scheme = components.scheme?.lowercased(),
              ["http", "https"].contains(scheme),
              components.host != nil,
              components.queryItems != nil else {
            return nil
        }

        components.queryItems = components.queryItems?.filter { item in
            let name = item.name.lowercased()
            return !name.hasPrefix("utm_") && !trackingParameterNames.contains(name)
        }

        if components.queryItems?.isEmpty == true {
            components.queryItems = nil
        }

        return components.string
    }

    private static func convertingToHalfWidth(_ value: String) -> String {
        String.UnicodeScalarView(
            value.unicodeScalars.map { scalar in
                switch scalar.value {
                case 0x3000:
                    return UnicodeScalar(0x20)!
                case 0xFF01...0xFF5E:
                    return UnicodeScalar(scalar.value - 0xFEE0)!
                default:
                    return scalar
                }
            }
        ).description
    }

    private static func tidyingWhitespace(_ value: String) -> String {
        value
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
    }
}
