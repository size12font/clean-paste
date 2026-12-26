import AppKit
import CleanPasteMacCore
import ClipCore
import Foundation

// Run from the repository root with ./bench_20261226.zsh [workload].
@main @MainActor
struct Benchmark {
    struct Workload {
        let name: String
        let batch: Int
        let run: @MainActor () throws -> String

        init(_ name: String, _ batch: Int, run: @escaping @MainActor () throws -> String) {
            self.name = name
            self.batch = batch
            self.run = run
        }

        init(_ name: String, _ batch: Int, plain: String? = nil, html: String? = nil) {
            let content = PasteboardContent(plainText: plain, htmlText: html)
            self.init(name, batch) { try CleanPasteTransform.previewText(from: content) }
        }
    }

    static func fixtures() throws -> [PasteboardContent] {
        let root = URL(fileURLWithPath: "CleanPaste/qa/fixtures")
        let paths = try FileManager.default.subpathsOfDirectory(atPath: root.path)
        return try paths.filter { $0.hasSuffix("/raw") }.sorted().map { path in
            func read(_ file: String) throws -> String? {
                let url = root.appendingPathComponent(path).appendingPathComponent(file)
                guard FileManager.default.fileExists(atPath: url.path) else { return nil }
                return try String(contentsOf: url, encoding: .utf8)
            }
            return try PasteboardContent(plainText: read("plain.txt"), htmlText: read("source.html"))
        }
    }

    static func main() throws {
        let clips = try fixtures()
        precondition(clips.count == 8)
        let rows = (1...64).map { ["Campaign \($0)", "1,200", "456", "38.0%", "Active"] }
        let table = "<table>" + rows.map { row in
            "<tr>" + row.map { "<td>\($0)</td>" }.joined() + "</tr>"
        }.joined() + "</table>"
        let lists = String(repeating: "<ul><li>Read</li><li>Review</li></ul>", count: 120)
        let line = "The next train to Lisbon leaves at noon.  \n"
        let prose = String(repeating: line, count: 1000)
        let markdown = String(repeating: "### Plan\n\n* **Read** [the notes](https://example.org)\n* Review\n", count: 100)
        let paragraphs = String(repeating: "<p>\(line)</p>", count: 100)

        // A private pasteboard exercises the real AppKit reader without touching user data.
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        board.clearContents()
        precondition(board.setString(prose, forType: .string))
        precondition(board.setString("<p>\(prose)</p>", forType: .html))
        let monitor = ClipboardMonitor(reader: PasteboardReader(pasteboard: board))
        monitor.start { _ in preconditionFailure("The private pasteboard changed") }
        defer { monitor.stop() }

        let workloads = [
            Workload("fixtures", 10) {
                try clips.map { try CleanPasteTransform.previewText(from: $0) }.joined(separator: "\0")
            },
            Workload("short", 200, plain: "Here is the **plan**.\n\n• Review the draft.\n"),
            Workload("prose", 2, plain: prose),
            Workload("markdown", 4, plain: markdown),
            Workload("article", 5, plain: String(repeating: line, count: 100), html: paragraphs),
            Workload("fallback", 5, plain: "Selected excerpt", html: paragraphs),
            Workload("lists", 2, html: lists),
            Workload("table", 1, html: table),
            Workload("collapsed", 1, plain: rows.joined().joined(), html: table),
            Workload("poll", 200) {
                monitor.poll()
                return ""
            }
        ]

        let args = CommandLine.arguments.dropFirst()
        let selected = workloads.filter { args.isEmpty || args.contains($0.name) }
        precondition(!selected.isEmpty, "Unknown workload")
        let env = ProcessInfo.processInfo.environment
        print("workload\tbatch\tmedian_us\tsamples_us")
        for workload in selected {
            let expected = try workload.run()
            if let path = env["BENCH_OUTPUT"] {
                try Data(expected.utf8).write(to: URL(fileURLWithPath: path).appendingPathComponent(workload.name + ".txt"))
            }
            if let seconds = env["BENCH_PROFILE_SECONDS"].flatMap(Int.init) {
                let end = ContinuousClock.now + .seconds(seconds)
                while ContinuousClock.now < end {
                    _ = try autoreleasepool { try workload.run() }
                }
                continue
            }
            var samples = [Double]()
            for _ in 0..<7 {
                var bytes = 0
                let elapsed = try ContinuousClock().measure {
                    for _ in 0..<workload.batch {
                        bytes += try autoreleasepool { try workload.run().utf8.count }
                    }
                }
                precondition(bytes == expected.utf8.count * workload.batch)
                let (seconds, attoseconds) = elapsed.components
                samples.append((Double(seconds) * 1e6 + Double(attoseconds) / 1e12) / Double(workload.batch))
            }
            let values = samples.map { String(format: "%.3f", $0) }
            let median = String(format: "%.3f", samples.sorted()[samples.count / 2])
            print("\(workload.name)\t\(workload.batch)\t\(median)\t\(values.joined(separator: ","))")
        }
    }
}
