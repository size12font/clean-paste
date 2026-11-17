# Copied tables

Reported: 2026-10-21.

Copying a Claude table into Slack could concatenate its headings, values, and rows.
CleanPaste preferred the plain-text clipboard representation when its missing table separators made it appear different from the HTML.
Source line breaks between HTML table tags could also split individual cells across lines.

The extractor now reconstructs table rows independently of HTML indentation.
It accepts a table with missing plain-text separators only when all cell contents still match.
The writer keeps tab-separated plain text and adds a preformatted HTML block for supported rich editors, including when a table appears alongside a list.

Regression tests use synthetic values and cover concatenated cells, formatted HTML, empty interior cells, changed values, changed word spacing, escaping, and mixed tables and lists.
Existing clipboard fixtures and native/browser paste harnesses provide additional coverage.
