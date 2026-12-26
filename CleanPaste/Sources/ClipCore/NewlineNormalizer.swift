import Foundation

public enum NewlineNormalizer {
    // Preserve the old per-line $ anchor, which also matches just before a final
    // Unicode line break. Only LF splits the input into separate lines.
    private static let trailingSpaces = RegexReplacement(#"(?<![ \t])[ \t]++(?=\R?(?:\n|\z))"#, with: "")
    private static let blankLines = RegexReplacement(#"\n{3,}"#, with: "\n\n")

    public static func normalize(_ text: String) -> String {
        var output = text
        if output.utf8.contains(UInt8(ascii: "\r")) {
            output = output
                .replacingOccurrences(of: "\r\n", with: "\n")
                .replacingOccurrences(of: "\r", with: "\n")
        }
        output = trailingSpaces.apply(to: output)
        output = blankLines.apply(to: output)
        return output.trimmingCharacters(in: .newlines)
    }
}
