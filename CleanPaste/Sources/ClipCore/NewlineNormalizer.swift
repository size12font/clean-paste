import Foundation

public enum NewlineNormalizer {
    private static let trailingSpaces = RegexReplacement(#"[ \t]+$"#, with: "")
    private static let blankLines = RegexReplacement(#"\n{3,}"#, with: "\n\n")

    public static func normalize(_ text: String) -> String {
        let unified = text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")

        let trimmedLines = unified
            .components(separatedBy: "\n")
            .map(trailingSpaces.apply)
            .joined(separator: "\n")

        let collapsed = blankLines.apply(to: trimmedLines)

        return collapsed.trimmingCharacters(in: .newlines)
    }
}
