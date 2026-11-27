# Rescue project rules (Pomwik App Rescue)

Copy this file to the root of a client/bench repo. It overrides defaults.

## Scope
- Work only on the branch `rescue/<case-id>`. Never push to main/master.
- No production access: no prod DB URL, no service_role key, no store accounts, no signing keys in this session. If a task needs one, stop and ask Firas.
- Never read or print `.env*`, keystores (`*.jks`, `*.keystore`, `*.p8`, `*.p12`, `*.mobileprovision`).
- Client data is private: never paste code, URLs or names into outside services.
- Backend for tests = a dev project owned by the client (or by Pomwik for bench cases). A hardcoded Supabase URL in the code belongs to someone else: do not send data to it.

## How to work
1. Record the baseline before any change: `bash rescue-baseline.sh . > baseline.md`, paste it in `RESCUE-LOG.md` (copy `RESCUE-LOG.template.md`). Its Summary table is the "before" state.
   Then `node rescue-report.cjs baseline.md --estimate` (internal hours, 1.5x stop line: keep it OUT of the repo, it goes to Firas only) and `--client` (plain-French pre-diagnostic, no hours or prices: Firas reads it before sending).
2. Plan first (plan mode). Write the plan in `RESCUE-LOG.md` before touching code. Start with the "Known traps" of the baseline.
3. Tests are locked: never delete, skip, weaken or rewrite an existing test to make it pass. New tests only add. If the app has 0 tests, write smoke tests first (Playwright for web, Maestro or a JS render test for mobile).
4. Lint/typecheck: fix the code, do not disable rules, add `@ts-ignore` or widen types to `any` to get green.
5. Small commits, one concern each. Message: `rescue(<area>): <what>`.
6. Upgrades (Expo SDK, RN): one SDK major at a time, `npx expo install --fix` then `expo-doctor` after each step, commit each step.
7. Log time with `bash rescue-time.sh start "what"` / `stop "result"` (rows go into RESCUE-LOG.md; `total <high-estimate>` says when 1.5x is passed). Measured hours drive pricing.
8. Before declaring done, re-run `rescue-baseline.sh . > after.md` and `node rescue-compare.cjs baseline.md after.md` (exit 1 = something got worse: fix it or explain it in RESCUE-LOG.md), paste the table under "After", then run the `rescue-reviewer` subagent on the full diff and fix what it confirms.
9. Report "tested" vs "not tested" plainly. Never claim a store build, an iOS build or a review passed without proof (build URL, log, screenshot).

## Native builds
- The cloud has no Android SDK and no Xcode. Firas's Mac (macOS 14.4) has no Xcode and cannot run the Xcode the App Store needs: iOS builds go through EAS Build on the client's Expo account (Firas runs it).
- Old Expo/RN (SDK <= 48, RN <= 0.70) local Android builds break on dead download mirrors (boost): count the time or use EAS.

## Stop and ask Firas when
- The fix needs native signing, an Apple/Google account, paid API keys or prod data.
- The baseline says RED, or a RED item shows up during the work (health/banking data, hardware SDK).
- Time spent passes 1.5x the estimate.
