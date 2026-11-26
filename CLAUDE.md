# Pomwik App Rescue — guardrails

This repository is a Pomwik App Rescue case. Read this before any change.

## Rules
1. **Branch**: work only on `rescue/<case>` (e.g. `rescue/w1`). Never commit to `main`, never force-push, never open a PR upstream.
2. **No production access**: no prod databases, prod API keys, store accounts (App Store Connect, Play Console) or live payment keys. Use local or test values only.
3. **Secrets**: never read, print or commit `.env*`, keystores (`*.jks`, `*.keystore`, `*.p12`, `*.mobileprovision`), `google-services.json`, `GoogleService-Info.plist` or any credentials file.
4. **Tests are locked**: do not delete, skip or weaken existing tests or lint rules to make a check pass. New tests are welcome.
5. **Plan first**: before editing, write a short plan (goal, files, risks, how it will be checked) in `RESCUE-LOG.md` and wait for approval on anything beyond the agreed scope.
6. **Log time**: every working session gets a line in `RESCUE-LOG.md` (date, start/end, what was done, checks run, result).
7. **Review before done**: run the `rescue-reviewer` agent on the diff and fix or record its findings before calling the task done.
8. **Stop and ask Firas** for: code signing, certificates, store or cloud accounts, anything touching real users or money, and any case classified RED (old native, RN <= 0.70 bare, hardware SDKs, health/banking, prod-only access).

## Checks (record results in RESCUE-LOG.md)
- Web: install from lockfile, typecheck, lint, build, `npm audit --omit=dev`, open the preview.
- Mobile (Expo): install from lockfile, `npx expo-doctor`, typecheck, native build on emulator/simulator.
