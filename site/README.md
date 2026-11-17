# CleanPaste landing page

A static landing page with an interactive before-and-after demo.
No build step or package installation is required.

```sh
python3 -m http.server 4318 --bind 127.0.0.1 --directory site
```

Open [the local preview](http://127.0.0.1:4318).
Run the command from the workspace root.

## Files

- `index.html` contains the page, sample text, and FAQ answers.
- `styles.css` contains responsive layouts, focus states, and reduced-motion styles.
- `app.js` handles sample tabs, the cleanup switch, clipboard copying, and section entrances.
- `clean-text.mjs` provides the small browser-only Markdown demo.
- `assets/fonts/` contains self-hosted Manrope and Caveat fonts with their OFL licenses.

The demo uses example content and processes visitor-entered text in the browser.
It does not call a service, save text, or use the Swift clipboard engine.
Pasted markup is rendered as text.
The page makes no external font, analytics, or API requests.

The calls to action open the demo.
Connect a verified public installer before adding a download button.
The existing macOS app is unchanged by this page.

## Verification

Checked the rendered page at desktop, tablet, and phone widths, including 320 and 390 pixels.
Verified sample switching, arrow-key tab navigation, the cleanup switch, empty input, local Markdown cleanup, clipboard readback, and FAQ expansion.
Checked that pasted HTML is displayed as text and that the browser reports no JavaScript errors.
Twelve cleanup checks cover lists, links, inline and fenced code, whitespace, Unicode, and literal punctuation.
