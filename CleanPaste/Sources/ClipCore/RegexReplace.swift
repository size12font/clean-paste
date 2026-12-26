import Foundation

/// A fixed replacement rule. Each static rule compiles its pattern once.
struct RegexReplacement: Sendable {
    private let regex: NSRegularExpression
    private let template: String

    init(_ pattern: String, with template: String) {
        regex = try! NSRegularExpression(pattern: pattern)
        self.template = template
    }

    func apply(to text: String) -> String {
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return regex.stringByReplacingMatches(in: text, range: range, withTemplate: template)
    }
}

extension String {
    func applying(_ rules: [RegexReplacement]) -> String {
        rules.reduce(self) { text, rule in rule.apply(to: text) }
    }

    func matchesRegex(_ regex: NSRegularExpression) -> Bool {
        let range = NSRange(startIndex..<endIndex, in: self)
        return regex.firstMatch(in: self, range: range) != nil
    }
}
