import Foundation

public enum MarkdownStripper {
    private static let headingsAndImages = [
        RegexReplacement(#"(?m)^[ \t]{0,3}#{1,6}[ \t]+"#, with: ""),
        RegexReplacement(#"!\[([^\]]*)\]\(([^)]+)\)"#, with: "$1 ($2)")
    ]

    private static let inlineFormatting = [
        RegexReplacement(#"`([^`\n]+)`"#, with: "$1"),
        RegexReplacement(#"\*\*([^\n*]+?)\*\*"#, with: "$1"),
        RegexReplacement(#"__([^\n_]+?)__"#, with: "$1"),
        RegexReplacement(#"(?<!\w)\*([^\n*]+?)\*(?!\w)"#, with: "$1"),
        RegexReplacement(#"(?<!\w)_([^\n_]+?)_(?!\w)"#, with: "$1"),
        RegexReplacement(#"~~([^\n~]+?)~~"#, with: "$1")
    ]

    private static let links = try! NSRegularExpression(pattern: #"\[([^\]]+)\]\(([^)]+)\)"#)

    public static func strip(_ text: String) -> String {
        guard text.unicodeScalars.contains(where: { scalar in
            switch scalar {
            case "#", "[", "`", "*", "_", "~": true
            default: false
            }
        }) else { return text }

        let blocks = removeFenceLines(from: text).applying(headingsAndImages)
        return replaceLinks(in: blocks).applying(inlineFormatting)
    }

    private static func replaceLinks(in text: String) -> String {
        var output = text
        let matches = links.matches(
            in: text,
            range: NSRange(text.startIndex..<text.endIndex, in: text)
        )

        for match in matches.reversed() {
            guard
                let wholeRange = Range(match.range, in: output),
                let labelRange = Range(match.range(at: 1), in: text),
                let targetRange = Range(match.range(at: 2), in: text)
            else { continue }

            let label = String(text[labelRange])
            let target = String(text[targetRange])
            let replacement = label == target ? label : "\(label) (\(target))"
            output.replaceSubrange(wholeRange, with: replacement)
        }

        return output
    }

    private static func removeFenceLines(from text: String) -> String {
        text
            .components(separatedBy: "\n")
            .filter { line in
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                return !trimmed.hasPrefix("```") && !trimmed.hasPrefix("~~~")
            }
            .joined(separator: "\n")
    }
}
