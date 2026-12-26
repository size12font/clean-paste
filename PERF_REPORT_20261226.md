# CleanPaste performance report, 26 December 2026

**The eight captured clipboard samples took 0.331 ms to clean together, down from 3.869 ms (11.70× faster).**
The largest time saving came from restoring a 64-row table when the plain text lacked separators.
That operation fell from 82.70 ms to 4.07 ms.

These are measurements of the cleaning pipeline and a separate idle poll.
The app still checks the clipboard every 200 ms.
The measurements exclude that wait, pasteboard writes, and rendering by the destination app.

## Original and final builds

| Workload | Original median | Final median | Speedup |
| --- | ---: | ---: | ---: |
| All eight captured clips | 3,869.113 µs | 330.755 µs | 11.70× |
| Short note with Markdown and a bullet | 104.920 µs | 20.550 µs | 5.11× |
| 1,000 lines of plain text | 17,116.854 µs | 1,568.458 µs | 10.91× |
| 100 Markdown sections | 5,940.146 µs | 807.021 µs | 7.36× |
| 100 matching HTML paragraphs | 6,320.296 µs | 1,156.155 µs | 5.47× |
| Selected text with unrelated HTML | 5,039.250 µs | 1,141.683 µs | 4.41× |
| 120 sibling lists | 19,573.323 µs | 1,386.334 µs | 14.12× |
| 64 × 5 table, HTML only | 40,786.126 µs | 1,813.417 µs | 22.49× |
| 64 × 5 table, missing plain-text separators | 82,701.125 µs | 4,074.333 µs | 20.30× |
| One unchanged clipboard poll | 39.930 µs | 0.626 µs | 63.79× |

I ran the saved release binaries in the order original, final, final, original under the shared benchmark lock.
The original used `fe3a64f` and the final used `b85716a`.
Each median combines 14 batch measurements per version, with matching output bytes on all four runs.
The first row uses the eight controlled captures in `CleanPaste/qa/fixtures`.
The other cases use synthetic inputs, including a private AppKit pasteboard for polling.

## Where the time went

Regular expression initialisation appeared in 1,674 of 2,313 main-thread samples for the original clips and zero of 2,308 samples for the same clips after warm-up in the final build.
CleanPaste now shares the compiled rules across pastes.
CleanPaste also skips unnecessary HTML and Markdown work, processes sibling lists from right to left, and checks the clipboard change count before reading its contents.

For the table with missing separators, table processing appeared in 94.28% of the original main-thread samples.
Each text-only cell previously ran the same parser as a full HTML document.
The shorter path still decodes entities and normalises newlines.

## Changes measured separately

| Bottleneck | Before Median | After Median | Speedup | Commit | Verification |
| --- | ---: | ---: | ---: | --- | --- |
| Parsing plain cells as HTML, concatenated table | 85,273.542 µs | 10,555.958 µs | 8.08× | `89dff42` | 68 tests + full QA |
| Parsing plain cells as HTML, HTML-only table | 42,609.708 µs | 5,263.500 µs | 8.10× | `89dff42` | 68 tests + full QA |
| Rescanning 120 sibling lists | 20,395.896 µs | 8,797.083 µs | 2.32× | `cdd99e8` | 69 tests + full QA |
| Compiling fixed regexes, eight clips | 3,851.167 µs | 856.029 µs | 4.50× | `48271d4` | 69 tests + full QA |
| Compiling fixed regexes, 1,000 lines | 17,234.417 µs | 5,711.792 µs | 3.02× | `48271d4` | 69 tests + full QA |
| Compiling fixed regexes, Markdown | 6,017.271 µs | 1,354.927 µs | 4.44× | `48271d4` | 69 tests + full QA |
| Reparsing unrelated HTML | 2,684.800 µs | 1,340.558 µs | 2.00× | `e503db8` | 70 tests + full QA |
| Filtering domains before matching paragraphs | 2,766.392 µs | 1,864.575 µs | 1.48× | `e503db8` | 70 tests + full QA |
| Formatting checks on ordinary prose | 5,634.771 µs | 2,972.062 µs | 1.90× | `1b35cd0` | 71 tests + full QA |
| Repeated line checks on Markdown | 1,356.396 µs | 1,194.886 µs | 1.14× | `1b35cd0` | 71 tests + full QA |
| Line-by-line whitespace cleanup, prose | 3,033.021 µs | 2,233.479 µs | 1.36× | `a060e75` | 72 tests + full QA |
| Line-by-line whitespace cleanup, Markdown | 1,177.292 µs | 919.604 µs | 1.28× | `a060e75` | 72 tests + full QA |
| Reading an unchanged clipboard | 41.500 µs | 0.628 µs | 66.08× | `da58896` | 73 tests + full QA |
| Checking for hidden elements, eight clips | 639.504 µs | 548.767 µs | 1.17× | `14b0557` | 74 tests + full QA |
| Parsing inline HTML as blocks, eight clips | 456.946 µs | 339.717 µs | 1.35× | `904663e` | 76 tests + full QA |
| Rebuilding ASCII text one scalar at a time | 2,220.604 µs | 1,548.917 µs | 1.43× | `b85716a` | 76 tests + full QA |

Each row compares the named change with its immediate parent using seven samples per version.
For the inline HTML comparison, both binaries also ran the fixture batch once before measurement.
I reran the parent for each comparison, so consecutive rows can have different starting times.
The final comparison above measures the combined result directly.

The short fixture batch sometimes ran slower immediately after linking a new binary.
I repeated it on the saved binaries in forward and reverse commit order.
For example, the source-selection change initially measured 884 to 928 µs on this batch, then 849 to 781 µs on the repeat.
Its two intended cases, unrelated HTML and matching paragraphs, improved in the original paired run.

## Verification

Each of the ten optimisation commits passed `swift build` and `swift test` inside `CleanPaste/`.
Full QA included all three journeys in `verification/verify.py`, 8/8 source fixtures, 32/32 native and WebKit paste checks, 5/5 Shortcut mirror cases, and `./script/build_and_run.sh --verify`.
I verified the local app process and stopped it after each check.
The Shortcut mirror and target harnesses ran locally on macOS.

All 2,671 synthetic comparisons preserved preview bytes and source selection or returned the same error.
Whitespace cleanup also matched 9,261 combinations of line breaks and spacing.
I rejected the first inline HTML change because it dropped a paragraph break in `A</<br>p>B`.
The revised version passed 4,034 HTML comparisons against its parent and includes two regression tests.

Five incremental debug runs per version gave a median build time of 0.47 s on both versions.
Median `swift test` wall time moved from 0.63 s to 0.61 s.
XCTest execution took 0.089 s for 67 original tests and 0.050 s for 76 final tests.

## Reproduction and evidence

Run `./bench_20261226.zsh` from the repository root, optionally followed by workload names such as `fixtures collapsed poll`.
It acquires `/Users/johnnyquach/codex-logs/perf_20261226/with_bench_lock.zsh` and builds the release modules.
The Swift driver prepares inputs, warms each workload, and uses `ContinuousClock` to time seven batches.
Each sample is the batch time divided by the number of operations.
A separate run of the committed launcher reproduced all ten outputs and measured 347.504 µs for the eight clips.

See [the ranked baseline](PERF_BOTTLENECKS_20261226.md) for original source lines and workload definitions.
Raw evidence is outside Git in `/Users/johnnyquach/codex-logs/perf_20261226/profiles/clean-paste/`.
Open `baseline/fixtures.main.svg` and `final/fixtures.main.svg` to compare the main-thread flame graphs.
The same directories contain macOS sample dumps and folded stacks.
The four comparison runs are in `final/{a1,b1,b2,a2}.tsv`, with A for the original and B for the final build.
Each optimisation directory contains its own timing files, commit ID, and QA logs.
