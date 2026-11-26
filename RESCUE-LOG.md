# RESCUE-LOG — W1 InsightsLM

Fork of theaiautomators/insights-lm-public (MIT), upstream commit 76cf9d8. Stack: Vite + React + TS (Lovable), Supabase, n8n.

## Baseline (measured 2026-11-26 on Firas's Mac, no code changed)
Node 22.19.0, npm 10.9.3, macOS 14.4.

| Check | Result |
|---|---|
| `npm ci` | OK (38 s) |
| `npx tsc -p tsconfig.app.json --noEmit` | OK, 0 errors |
| `npm run lint` | FAIL: 56 problems (45 errors, 11 warnings) |
| `npm run build` | OK (warning: chunk > 500 kB) |
| `npm audit --omit=dev` | 18 vulns: 13 high, 3 moderate, 2 low, 0 critical |
| Tests | none in repo |
| `npx vite preview` in browser | FAIL: blank white page, console `Uncaught Error: supabaseUrl is required` (no .env, no Supabase project). Login page does not render; auth untestable. |

## Sessions
| Date | Start–end | Who | What | Checks | Result |
|---|---|---|---|---|---|
| 2026-11-26 | — | Claude (Mac) | Fork, kit, baseline only. No app code touched. | see baseline | — |
