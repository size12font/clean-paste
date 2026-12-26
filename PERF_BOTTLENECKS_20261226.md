# CleanPaste performance baseline, 26 December 2026

The largest delay was restoring table structure from a clipboard that also supplied concatenated plain text.
For the eight captured clips, constructing regular expressions took 1,674 of 2,313 main-thread samples (72.37%).

## Ranked checklist

Ranks follow the median time for each complete workload on revision `fe3a64f`.
Inputs vary in size, so the ranking describes these cases and makes no assumption about how often people copy them.
Times include the entire transform except for the separate idle poll.
Stack counts include callees and can overlap.

| Rank | Workload | Median (µs) | What to investigate | Baseline source |
| ---: | --- | ---: | --- | --- |
| 1 | `collapsed`, 64 × 5 table with concatenated plain text | 85,516.708 | Table processing appeared in 2,142 of 2,272 samples. The fallback extracts the table twice. | `SourceExtractor.swift:67,81`, `HTMLBlockExtractor.swift:52` |
| 2 | `table`, the same HTML alone | 42,133.792 | Each of 320 text cells runs the HTML extractor recursively. | `HTMLBlockExtractor.swift:42-59` |
| 3 | `lists`, 120 sibling lists | 20,301.250 | List replacement took 1,460 of 2,299 samples. Each scan processes only its last match. | `HTMLBlockExtractor.swift:92-98,131` |
| 4 | `prose`, 1,000 lines | 17,087.104 | Regex initialisation took 1,345 of 2,302 samples. Table, bullet and whitespace rules compile per line. | `CleanPasteTransform.swift:61-72`, `NewlineNormalizer.swift:11`, `RegexReplace.swift:9,18` |
| 5 | `article`, 100 matching paragraphs | 6,307.967 | Domain filtering runs before the direct match is checked. | `SourceExtractor.swift:67-76,98` |
| 6 | `markdown`, 100 four-line sections | 5,934.208 | Each section goes through line cleanup and document-wide substitutions. | `MarkdownStripper.swift:5-16`, `CleanPasteTransform.swift:34-57` |
| 7 | `fallback`, selected text alongside unrelated HTML | 5,040.267 | Mismatches repeat comparisons and HTML extraction even without a table. | `SourceExtractor.swift:73-82` |
| 8 | `fixtures`, all eight checked-in clipboard samples | 3,843.700 | Domain filtering alone appeared in 1,030 of 2,313 samples. | `SourceExtractor.swift:70,98-107`, `RegexReplace.swift:9,18` |
| 9 | `short`, two lines of content and a blank line | 102.110 | A small paste still pays the fixed cost of creating the Markdown expressions. | `MarkdownStripper.swift:7-22` |
| 10 | `poll`, unchanged private pasteboard with both representations | 41.584 | Reading the snapshot accounted for 2,259 of 2,289 samples before the change-count check. | `ClipboardMonitor.swift:40-48`, `PasteboardReader.swift:15-23` |

Core files are under `CleanPaste/Sources/ClipCore/`.
The last row refers to `CleanPaste/CleanPasteMac/CleanPasteMacCore/Clipboard/`.

## Measurement

The benchmark uses release SwiftPM modules on Apple silicon with Swift 6.3.1 and macOS 26.6.2.
It loads fixtures and constructs inputs before timing, warms each workload once, and takes the median of seven batch times divided by the number of operations.
The fixture unit is one pass over eight clips.
The first nine rows use `CleanPasteTransform.previewText`.
The poll exercises AppKit with a private pasteboard and excludes the timer interval.

The first debug build took 8.04 s and the first test command took 5.77 s.
Across five subsequent runs, incremental builds took a median 0.47 s and test commands took 0.63 s, including 0.089 s for the 67 XCTest cases.
The benchmark process used 2.65 s of user CPU and 0.01 s of system CPU, with 38,420,480 bytes maximum resident memory and no reported block I/O operations.
These measurements favour work on the runtime paths above.

Run `./bench_20261226.zsh` from the repository root to repeat the measurements on the current revision.
The launcher acquires the shared benchmark lock.
Raw measurements and separate three-second macOS sample recordings are under `/Users/johnnyquach/codex-logs/perf_20261226/profiles/clean-paste/` in `baseline/` and `baseline-package/`.
The `*.main.svg` graphs exclude idle worker threads.
