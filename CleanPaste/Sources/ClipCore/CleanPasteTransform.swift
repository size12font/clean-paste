import Foundation

public enum CleanPasteTransform {
    public static let version = "1"

    public static func clean(
        _ content: PasteboardContent,
        using extractionPipeline: SourceExtractionPipeline = .default
    ) throws -> CanonicalPaste {
        let selection = try extractionPipeline.extract(from: content)
        var text = selection.text

        text = UnicodeCleaner.clean(text)
        text = MarkdownStripper.strip(text)
        text = degradeTablesAndLists(in: text)
        text = NewlineNormalizer.normalize(text)

        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw CleanPasteTransformError.emptyOutput
        }

        return CanonicalPaste(
            previewText: text,
            sourceFlavor: selection.flavor,
            observedTypeIdentifiers: content.availableTypeIdentifiers,
            transformVersion: version
        )
    }

    public static func previewText(from content: PasteboardContent) throws -> String {
        try clean(content).previewText
    }

    private static func degradeTablesAndLists(in text: String) -> String {
        guard text.unicodeScalars.contains(where: { scalar in
            switch scalar {
            case "|", "*", "•", "‣", "◦": true
            default: false
            }
        }) else { return text }

        return text
            .components(separatedBy: "\n")
            .compactMap { line in
                let trimmed = line.trimmingCharacters(in: .whitespaces)

                if trimmed.utf8.contains(UInt8(ascii: "|")), trimmed.matchesRegex(tableSeparator) {
                    return nil
                }

                if trimmed.hasPrefix("|"), trimmed.hasSuffix("|") {
                    let cells = trimmed
                        .split(separator: "|", omittingEmptySubsequences: false)
                        .map { $0.trimmingCharacters(in: .whitespaces) }
                        .filter { !$0.isEmpty }

                    if cells.count > 1 {
                        return cells.joined(separator: "\t")
                    }
                }

                guard trimmed.matchesRegex(bullet) else { return line }
                let indent = line.prefix { $0 == " " || $0 == "\t" }
                return String(indent) + "- " + trimmed.dropFirst().trimmingCharacters(in: .whitespaces)
            }
            .joined(separator: "\n")
    }

    private static let tableSeparator = try! NSRegularExpression(pattern: #"^\|?\s*:?-{3,}:?\s*(\|\s*:?-{3,}:?\s*)+\|?$"#)
    private static let bullet = try! NSRegularExpression(pattern: #"^[*•‣◦]\s+"#)
}
