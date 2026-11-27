# RESCUE-LOG <case-id>

Client / case: <name or bench id>   Offer quoted: <Quick Fix / Audit / MVP Completion / Full Rescue>, estimate <h> h, stop at 1.5x = <h> h
Base commit: <sha>   Branch: rescue/<case-id>

## Baseline (before)
Paste the full output of `rescue-baseline.sh <repo> ` here. Keep its Summary table: the reviewer compares against it.

## Plan
1. ...

## Time log (filled by `rescue-time.sh start/stop`; measured hours drive pricing)
| Date | Start-End (UTC) | Hours | What | Result |
|---|---|---|---|---|

## After
Paste the table of `node rescue-compare.cjs baseline.md after.md`. For the client delivery note: `--client`.

## Tested / not tested
- Tested: ...
- Not tested: ... (device, iOS, store review, real backend...)
