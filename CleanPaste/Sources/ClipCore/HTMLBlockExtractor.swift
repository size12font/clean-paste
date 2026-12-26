import Foundation

public enum HTMLBlockExtractor {
    public static func extract(from html: String) -> String {
        extract(from: html, collapseTableSeparators: false).text
    }

    static func extract(
        from html: String,
        collapseTableSeparators: Bool
    ) -> (text: String, hasTableRows: Bool) {
        // Most table cells contain only text. They still need entity and newline handling.
        guard html.utf8.contains(UInt8(ascii: "<")) else {
            return (NewlineNormalizer.normalize(decodeEntities(in: html)), false)
        }

        var text = html.matchesRegex(removalMarker) ? html.applying(removedElements) : html
        var hasTableRows = false
        if text.matchesRegex(blockElement) {
            let rows = replaceTableRows(in: text, collapseSeparators: collapseTableSeparators)
            hasTableRows = rows.hasTableRows
            text = replaceLists(in: rows.text).applying(blockSeparators)
        } else {
            text = lineBreak.apply(to: text)
        }
        text = stripTags.apply(to: text)
        return (NewlineNormalizer.normalize(decodeEntities(in: text)), hasTableRows)
    }

    // Skip the attribute patterns on visible markup, including long inline styles.
    // Every rule below requires at least one of these markers.
    private static let removalMarker = try! NSRegularExpression(
        pattern: #"(?i)<(?:script|style)\b|hidden|display\s*:\s*none"#
    )
    private static let removedElements = [
        RegexReplacement(#"(?is)<script\b[^>]*>.*?</script>"#, with: ""),
        RegexReplacement(#"(?is)<style\b[^>]*>.*?</style>"#, with: ""),
        RegexReplacement(#"(?is)<([a-z][a-z0-9:-]*)\b(?=[^>]*\shidden(?:\s|=|>))[^>]*>.*?</\1\s*>"#, with: ""),
        RegexReplacement(#"(?is)<([a-z][a-z0-9:-]*)\b(?=[^>]*\saria-hidden\s*=\s*(?:\"true\"|'true'|true))[^>]*>.*?</\1\s*>"#, with: ""),
        RegexReplacement(#"(?is)<([a-z][a-z0-9:-]*)\b(?=[^>]*\sstyle\s*=\s*(?:\"[^\"]*(?:display\s*:\s*none|visibility\s*:\s*hidden)[^\"]*\"|'[^']*(?:display\s*:\s*none|visibility\s*:\s*hidden)[^']*'))[^>]*>.*?</\1\s*>"#, with: "")
    ]

    // Inline selections only need line breaks and tag stripping. Keep malformed
    // tag prefixes on the full path since replacing a break can expose a tag.
    private static let blockElement = try! NSRegularExpression(
        pattern: #"(?i)</?\s*(?:<|(?:li|ul|ol|p|div|section|article|header|footer|blockquote|h[1-6]|table|thead|tbody|tfoot|tr|td|th)\b)"#
    )
    private static let lineBreak = RegexReplacement(#"(?i)<\s*br\s*/?\s*>"#, with: "\n")
    private static let stripTags = RegexReplacement(#"(?s)<[^>]+>"#, with: "")
    private static let blockSeparators = [
        lineBreak,
        RegexReplacement(#"(?i)<\s*li\b[^>]*>"#, with: "- "),
        RegexReplacement(#"(?i)</\s*li\s*>"#, with: "\n"),
        RegexReplacement(#"(?i)</\s*(p|div|section|article|header|footer|blockquote|h[1-6])\s*>"#, with: "\n\n"),
        RegexReplacement(#"(?i)</\s*(td|th)\s*>"#, with: "\t"),
        RegexReplacement(#"(?i)</\s*tr\s*>"#, with: "\n"),
        RegexReplacement(#"(?i)</\s*(table|thead|tbody|tfoot|ul|ol)\s*>"#, with: "\n")
    ]

    private static let rowRegex = try! NSRegularExpression(pattern: #"(?is)<tr\b[^>]*>(.*?)</tr\s*>"#)
    private static let cellRegex = try! NSRegularExpression(pattern: #"(?is)<(td|th)\b[^>]*>(.*?)</\1\s*>"#)
    // Ignore whitespace between table tags, which comes from source formatting.
    private static let tableFormatting = [
        RegexReplacement(
            #"(?is)(</?(?:table|thead|tbody|tfoot|tr|td|th)\b[^>]*>)\s+(?=<(?:table|thead|tbody|tfoot|tr|td|th|/table|/thead|/tbody|/tfoot|/tr|/td|/th)\b)"#,
            with: "$1"
        ),
        RegexReplacement(#"(?i)</?(thead|tbody|tfoot)\b[^>]*>"#, with: "")
    ]

    private static func replaceTableRows(
        in html: String,
        collapseSeparators: Bool
    ) -> (text: String, hasTableRows: Bool) {
        var output = html.applying(tableFormatting)
        let matches = rowRegex.matches(in: output, range: NSRange(output.startIndex..<output.endIndex, in: output))
        for match in matches.reversed() {
            guard let rowRange = Range(match.range, in: output),
                  let contentsRange = Range(match.range(at: 1), in: output) else { continue }
            let contents = String(output[contentsRange])
            let cells = cellRegex.matches(
                in: contents,
                range: NSRange(contents.startIndex..<contents.endIndex, in: contents)
            ).compactMap { cell -> String? in
                guard let range = Range(cell.range(at: 2), in: contents) else { return nil }
                // Keep each cell on one line, including cells with paragraphs or lists.
                return extract(from: String(contents[range]))
                    .split(whereSeparator: { $0.isWhitespace })
                    .joined(separator: " ")
                    // Extraction below will decode entities once, after removing the remaining tags.
                    .replacingOccurrences(of: "&", with: "&amp;")
                    .replacingOccurrences(of: "<", with: "&lt;")
                    .replacingOccurrences(of: ">", with: "&gt;")
            }
            guard !cells.isEmpty else { continue }
            let row = cells.joined(separator: collapseSeparators ? "" : "\t")
            output.replaceSubrange(rowRange, with: row + (collapseSeparators ? "" : "\n"))
        }
        return (output, !matches.isEmpty)
    }

    private static let listOpening = try! NSRegularExpression(pattern: #"(?i)<(?:ul|ol)\b"#)
    private static let listRegex = try! NSRegularExpression(
        pattern: #"(?is)<(ul|ol)\b([^>]*)>(?:(?!<\s*/?\s*(?:ul|ol)\b).)*?</\1\s*>"#
    )
    private static let itemRegex = try! NSRegularExpression(pattern: #"(?is)<li\b[^>]*>(.*?)</li\s*>"#)

    private static func replaceLists(in html: String) -> String {
        var output = html
        var pending: [NSTextCheckingResult] = []
        while true {
            if pending.isEmpty {
                pending = listRegex.matches(
                    in: output,
                    range: NSRange(output.startIndex..<output.endIndex, in: output)
                )
            }
            guard let match = pending.popLast() else { break }

            // Replacing right to left keeps earlier ranges valid. Rescan if this
            // replacement could expose a parent list before the next sibling.
            if let previous = pending.last {
                let start = NSMaxRange(previous.range)
                let gap = NSRange(location: start, length: match.range.location - start)
                if listOpening.firstMatch(in: output, range: gap) != nil {
                    pending.removeAll()
                }
            }

            guard
                let listRange = Range(match.range, in: output),
                let kindRange = Range(match.range(at: 1), in: output),
                let attributesRange = Range(match.range(at: 2), in: output),
                let contentsRange = Range(match.range, in: output)
            else { break }

            let listHTML = String(output[contentsRange])
            let contentsStart = listHTML.range(of: ">")?.upperBound ?? listHTML.startIndex
            let contentsEnd = listHTML.range(of: #"</\s*(?:ul|ol)\s*>"#, options: .regularExpression)?.lowerBound ?? listHTML.endIndex
            let contents = String(listHTML[contentsStart..<contentsEnd])
            let items = itemRegex.matches(
                in: contents,
                range: NSRange(contents.startIndex..<contents.endIndex, in: contents)
            ).compactMap { itemMatch -> String? in
                Range(itemMatch.range(at: 1), in: contents).map { String(contents[$0]) }
            }

            guard !items.isEmpty else { break }

            let ordered = String(output[kindRange]).lowercased() == "ol"
            let attributes = String(output[attributesRange])
            let start = ordered ? orderedStart(in: attributes) : nil
            let replacement = items.enumerated().map { offset, itemHTML in
                let itemText = stripTags.apply(to: itemHTML)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                let number = (start ?? 1) + offset
                let marker = ordered ? "\(number). " : "- "
                let lines = itemText.components(separatedBy: "\n")
                return marker + lines[0] + lines.dropFirst().map { "\n  \($0)" }.joined()
            }.joined(separator: "\n")

            output.replaceSubrange(listRange, with: "\n\(replacement)\n\n")
        }

        return output
    }

    private static func orderedStart(in attributes: String) -> Int? {
        guard let match = attributes.firstMatch(of: /(?i)\bstart\s*=\s*["']?(\d+)/),
              let value = Int(match.1) else {
            return nil
        }
        return value
    }

    private static func decodeEntities(in text: String) -> String {
        guard text.utf8.contains(UInt8(ascii: "&")) else { return text }

        var decoded = text
            .replacingOccurrences(of: "&nbsp;", with: " ")
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#39;", with: "'")
            .replacingOccurrences(of: "&apos;", with: "'")

        decoded = decodeNumericEntities(decoded, radix: 16)
        decoded = decodeNumericEntities(decoded, radix: 10)
        return decoded
    }

    private static let hexEntity = try! NSRegularExpression(pattern: #"&#x([0-9A-Fa-f]+);"#)
    private static let decimalEntity = try! NSRegularExpression(pattern: #"&#([0-9]+);"#)

    private static func decodeNumericEntities(_ text: String, radix: Int) -> String {
        let regex = radix == 16 ? hexEntity : decimalEntity
        var output = ""
        var cursor = text.startIndex
        let nsRange = NSRange(text.startIndex..<text.endIndex, in: text)

        for match in regex.matches(in: text, range: nsRange) {
            guard
                let matchRange = Range(match.range(at: 0), in: text),
                let valueRange = Range(match.range(at: 1), in: text)
            else { continue }

            output += text[cursor..<matchRange.lowerBound]
            if
                let scalarValue = UInt32(text[valueRange], radix: radix),
                let scalar = UnicodeScalar(scalarValue)
            {
                output.append(Character(scalar))
            }
            cursor = matchRange.upperBound
        }

        output += text[cursor..<text.endIndex]
        return output
    }
}
