import XCTest
@testable import ClipCore

final class TableExtractionTests: XCTestCase {
    private let rows = [
        ["Where asked", "Prompted", "Accepted", "Rate"],
        ["Onboarding step", "1,200", "456", "38.0%"],
        ["In-app banner", "200", "112", "56.0%"],
        ["Combined", "1,400", "568", "40.6%"]
    ]

    private var expectedTable: String {
        rows.map { $0.joined(separator: "\t") }.joined(separator: "\n")
    }

    private func tableHTML(separator: String = "") -> String {
        let rowHTML = rows.enumerated().map { index, cells in
            let tag = index == 0 ? "th" : "td"
            return "<tr>" + separator + cells.map { "<\(tag)>\($0)</\(tag)>" }
                .joined(separator: separator) + separator + "</tr>"
        }.joined(separator: separator)
        return "<table><tbody>" + separator + rowHTML + separator + "</tbody></table>"
    }

    func testRestoresTableWhenPlainTextHasConcatenatedCellsAndRows() throws {
        let result = try CleanPasteTransform.clean(PasteboardContent(
            plainText: "Push acceptance.\n" + rows.flatMap { $0 }.joined(),
            htmlText: "<p>Push acceptance.</p>" + tableHTML()
        ))

        XCTAssertEqual(result.sourceFlavor, .html)
        XCTAssertEqual(result.previewText, "Push acceptance.\n\n" + expectedTable)
    }

    func testRestoresSingleColumnRowsWithoutTabSeparators() throws {
        let result = try CleanPasteTransform.clean(PasteboardContent(
            plainText: "NorthSouth",
            htmlText: "<table><tr><td>North</td></tr><tr><td>South</td></tr></table>"
        ))

        XCTAssertEqual(result.sourceFlavor, .html)
        XCTAssertEqual(result.previewText, "North\nSouth")
    }

    func testFormattedHTMLKeepsOneLinePerTableRow() throws {
        let result = try CleanPasteTransform.clean(PasteboardContent(
            htmlText: "<p>Push acceptance.</p>\n" + tableHTML(separator: "\n  ") + "\n<p>End.</p>"
        ))

        XCTAssertEqual(result.previewText, "Push acceptance.\n\n" + expectedTable + "\n\nEnd.")
    }

    func testRestoresConcatenatedTableFromFormattedHTML() throws {
        let result = try CleanPasteTransform.clean(PasteboardContent(
            plainText: rows.flatMap { $0 }.joined(),
            htmlText: tableHTML(separator: "\n  ")
        ))

        XCTAssertEqual(result.sourceFlavor, .html)
        XCTAssertEqual(result.previewText, expectedTable)
    }

    func testDoesNotReplacePlainTextWithDifferentTableValues() throws {
        let plain = rows.flatMap { $0 }.joined().replacingOccurrences(of: "456", with: "457")
        let result = try CleanPasteTransform.clean(PasteboardContent(plainText: plain, htmlText: tableHTML()))

        XCTAssertEqual(result.sourceFlavor, .plainText)
        XCTAssertEqual(result.previewText, plain)
    }

    func testDoesNotIgnoreChangedWordSpacingInsideCells() throws {
        let plain = rows.flatMap { $0 }.joined().replacingOccurrences(of: "Onboarding step", with: "Onboardingstep")
        let result = try CleanPasteTransform.clean(PasteboardContent(plainText: plain, htmlText: tableHTML()))

        XCTAssertEqual(result.sourceFlavor, .plainText)
        XCTAssertEqual(result.previewText, plain)
    }

    func testDoesNotIgnoreChangedProseBesideMatchingTable() throws {
        let plain = "Now here.\n" + rows.flatMap { $0 }.joined()
        let result = try CleanPasteTransform.clean(PasteboardContent(
            plainText: plain,
            htmlText: "<p>Nowhere.</p>" + tableHTML()
        ))

        XCTAssertEqual(result.sourceFlavor, .plainText)
        XCTAssertEqual(result.previewText, plain)
    }

    func testEmptyCellsAndInlineFormattingKeepColumnPositions() throws {
        let result = try CleanPasteTransform.previewText(from: PasteboardContent(htmlText: """
            <table>
              <tr><th>Name</th><th>Value</th><th>Note</th></tr>
              <tr><td><strong>A &amp; B</strong></td><td></td><td>Pending<br>review</td></tr>
              <tr><td>C</td><td>2</td><td>Done</td></tr>
            </table>
            """))

        XCTAssertEqual(result, "Name\tValue\tNote\nA & B\t\tPending review\nC\t2\tDone")
    }

    func testTextCellsPreserveEscapedTagsAndEmptyColumns() throws {
        let result = try CleanPasteTransform.previewText(from: PasteboardContent(htmlText: """
            <table><tr><td>A &amp; B</td><td>  1  2 </td><td></td><td>&lt;x&gt;</td></tr>
            <tr><td>Next</td><td>3&#10;4</td><td></td><td>Done</td></tr></table>
            """))

        XCTAssertEqual(result, "A & B\t1 2\t\t<x>\nNext\t3 4\t\tDone")
    }

    func testPlainTextWithoutHTMLIsNotGuessed() throws {
        let plain = rows.flatMap { $0 }.joined()
        XCTAssertEqual(try CleanPasteTransform.previewText(from: PasteboardContent(plainText: plain)), plain)
    }
}
