# clean paste: verification

Requires Python 3.11 or newer.
Run from the project root:

```sh
python3 verification/verify.py
```

Use `--list` to inspect the checks or `--only <id>` to run one.

The command runs the existing Swift package tests covering three clipboard workflows with synthetic data.

| Check | What must work | Evidence level |
| --- | --- | --- |
| `normalize` | Normalize copied text, HTML, code, and lists | native core |
| `adapt` | Adapt canonical clipboard content to the destination | native core |
| `paste` | Clean and paste with permission and failure handling | native core |

Each run keeps logs and a JSON summary under `verification/evidence/<timestamp>/`.
The most recent summary is `verification/evidence/latest.json`.
Exit codes are 0 for passed, 1 for failed, 2 for blocked, and 130 for an interrupted run.
Interrupting a run stops its remaining checks.
A failure in setup blocks the journeys; it never produces a passing result.

## Existing coverage

Swift package tests cover transform fixtures, canonical contracts, destination capabilities, controller behavior, and pasteboard handling.

## Coverage limits

The tests isolate clipboard and accessibility boundaries; actual paste into third-party desktop apps remains unverified.

## Runtime prerequisites

Requires macOS and the Swift toolchain used by the existing CleanPaste package.
Build products stay under the evidence directory.
