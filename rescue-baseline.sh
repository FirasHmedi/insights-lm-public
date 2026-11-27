#!/usr/bin/env bash
# Pomwik App Rescue: read-only triage snapshot of a repo (v2, 27 Nov 2026).
# Usage: rescue-baseline.sh [--static] <repo-dir> > baseline.md
#   --static  no install/build: stack, traffic light, toolchain, env and risk checks only (~10 s, for intake).
# Full mode installs deps with --ignore-scripts, then runs typecheck/lint/build/tests/audit/expo checks.
# Changes no tracked file (build outputs go to a temp dir when the tool allows it).
# Portable: bash 3.2 (macOS) and Linux. No GNU-only flags.
set -u
STATIC=0; [ "${1:-}" = "--static" ] && { STATIC=1; shift; }
KIT=$(cd "$(dirname "$0")" && pwd)
D=${1:-.}; cd "$D" || { echo "no such dir: $D" >&2; exit 1; }
TMP=$(mktemp -d 2>/dev/null || mktemp -d -t rb); trap 'rm -rf "$TMP"' EXIT
if command -v timeout >/dev/null; then TO="timeout 900"; elif command -v gtimeout >/dev/null; then TO="gtimeout 900"; elif command -v perl >/dev/null; then TO="perl -e alarm(shift);exec(@ARGV) 900"; else TO=""; fi

LIGHT=GREEN; WHY=""; TRAPS=""; SUMMARY=""
bump(){ # bump <GREEN|ORANGE|RED> <reason>
  case "$1:$LIGHT" in RED:*|ORANGE:GREEN) LIGHT=$1;; esac; WHY="$WHY
- $1: $2"; }
trap_(){ TRAPS="$TRAPS
- $1"; }
add(){ SUMMARY="$SUMMARY
| $1 | $2 |"; }
pkg(){ [ -f package.json ] && node -e "const p=require('./package.json');const d={...p.dependencies,...p.devDependencies};process.stdout.write(d['$1']||'')" 2>/dev/null; }
major(){ echo "$1" | sed -E 's/^[^0-9]*([0-9]+).*/\1/;s/^[^0-9].*//'; }
minor(){ echo "$1" | sed -E 's/^[^0-9]*[0-9]+\.([0-9]+).*/\1/;s/^[^0-9].*//'; }
code_grep(){ git grep -nIE "$1" -- ':!*.lock' ':!*lock.json' ':!*lock.yaml' ':!node_modules' ':!dist' ':!build' ':!rescue-baseline.sh' ':!rescue-smoke.cjs' ':!CLAUDE.md' ':!RESCUE-LOG*' ':!.claude' ':!INTAKE-CHECKLIST.md' ':!SETUP.md' 2>/dev/null; }

echo "# Baseline $(basename "$PWD"): $(date -u +%F)"; [ $STATIC = 1 ] && echo "_static mode: nothing installed or built_"; echo
echo "## Repo"
git log -1 --format='- last commit: %ci %s' 2>/dev/null || echo "- not a git repo (zip?): git-based checks are skipped"
echo "- commits: $(git rev-list --count HEAD 2>/dev/null || echo ?), license: $(head -1 LICENSE* 2>/dev/null || echo none)"
echo "- files ts/tsx/js/jsx/dart/kt/swift: $(git ls-files '*.ts' '*.tsx' '*.js' '*.jsx' '*.dart' '*.kt' '*.swift' 2>/dev/null | grep -v node_modules | wc -l | tr -d ' '), lines ts/tsx/dart: $(git ls-files '*.ts' '*.tsx' '*.dart' 2>/dev/null | xargs cat 2>/dev/null | wc -l | tr -d ' ')"
NTEST=$(git ls-files 2>/dev/null | grep -Ec '\.(test|spec)\.|__tests__|(^|/)e2e/|\.maestro/|_test\.dart$'); echo "- test files: $NTEST"

echo; echo "## Stack"
PM=npm; LOCKS=$(ls package-lock.json yarn.lock pnpm-lock.yaml bun.lockb bun.lock 2>/dev/null | tr '\n' ' ')
if [ -f package-lock.json ]; then PM=npm; elif [ -f yarn.lock ]; then PM=yarn; elif [ -f pnpm-lock.yaml ]; then PM=pnpm; elif [ -n "$LOCKS" ]; then PM=bun; fi
[ -f package.json ] && echo "- package manager: $PM$( [ -f .yarnrc.yml ] && echo ' (yarn berry)'), lockfiles: ${LOCKS:-none}$( [ "$(echo $LOCKS | wc -w)" -gt 1 ] && echo '(several: npm wins, as Lovable ships bun + npm)')"
for p in expo react-native react next vite @supabase/supabase-js stripe @stripe/stripe-react-native lovable-tagger @capacitor/core cordova typescript firebase @react-navigation/native expo-router; do
  v=$(pkg $p); [ -n "$v" ] && echo "- $p $v"; done
EXPO=$(pkg expo); RN=$(pkg react-native); CAP=$(pkg @capacitor/core)
HAS_ANDROID=0; [ -d android ] && HAS_ANDROID=1; HAS_IOS=0; [ -d ios ] && HAS_IOS=1
[ $HAS_ANDROID = 1 ] && echo "- android/ native folder present"; [ $HAS_IOS = 1 ] && echo "- ios/ native folder present"
[ -f pubspec.yaml ] && echo "- flutter: $(grep -m1 -E '^\s+sdk:' pubspec.yaml | tr -s ' ')"
[ -d supabase ] && echo "- supabase/: $(ls supabase/migrations 2>/dev/null | wc -l | tr -d ' ') migrations, $(ls -d supabase/functions/*/ 2>/dev/null | grep -v _shared | wc -l | tr -d ' ') edge functions"
APPCFG=""; for f in app.json app.config.ts app.config.js; do [ -f "$f" ] && APPCFG="$APPCFG $f"; done
[ -n "$APPCFG" ] && echo "- expo config:$APPCFG"

echo; echo "## Traffic light (feasibility grid of 27 Nov 2026)"
MOBILE=0
if [ -f pubspec.yaml ]; then MOBILE=1; bump ORANGE "Flutter"
elif [ -f config.xml ] || [ -n "$(pkg cordova)" ] || [ -n "$(pkg cordova-android)" ]; then MOBILE=1; bump RED "Cordova (check version; old Cordova = refuse)"
elif [ -n "$CAP" ]; then MOBILE=1; bump ORANGE "Capacitor wrap ($CAP)"
elif [ -n "$EXPO" ]; then MOBILE=1; SDK=$(major "$EXPO"); echo "- Expo SDK $SDK (managed$( [ $HAS_ANDROID = 1 ] || [ $HAS_IOS = 1 ] && echo ', native folders committed: treat like bare'))"
  if [ -n "$SDK" ] && [ "$SDK" -ge 55 ]; then bump GREEN "Expo SDK $SDK >= 55"; else bump ORANGE "Expo SDK $SDK < 55: SDK upgrade of $((55 - ${SDK:-55})) majors to plan"; fi
  if [ $HAS_ANDROID = 1 ] || [ $HAS_IOS = 1 ]; then M=$(minor "$RN"); [ -n "$M" ] && [ "$M" -le 70 ] && bump RED "native folders + RN 0.$M <= 0.70 (bare)"; fi
elif [ -n "$RN" ]; then MOBILE=1; M=$(minor "$RN"); echo "- bare React Native 0.$M"
  if [ -z "$M" ]; then bump ORANGE "RN version unreadable: $RN"; elif [ "$M" -le 70 ]; then bump RED "bare RN 0.$M <= 0.70"; elif [ "$M" -ge 74 ]; then bump ORANGE "bare RN 0.$M >= 0.74"; else bump ORANGE "bare RN 0.$M (0.71-0.73: upgrade first)"; fi
elif [ ! -f package.json ] && { [ -f build.gradle ] || [ -f build.gradle.kts ] || [ -f app/build.gradle ] || ls -d *.xcodeproj >/dev/null 2>&1; }; then MOBILE=1; bump RED "pure native app (Kotlin/Java/Swift): check age, old native = refuse"
elif [ -f package.json ]; then
  if [ -n "$(pkg lovable-tagger)" ] || grep -qis lovable index.html 2>/dev/null; then bump GREEN "Lovable web app (stabilization)"
  elif [ -n "$(pkg vite)$(pkg next)$(pkg react)" ]; then bump GREEN "JS web app (Bolt/Replit/other)"; else bump ORANGE "unknown JS project"; fi
else bump ORANGE "stack not recognised"; fi
HW=$(code_grep 'react-native-ble|ble-plx|nfc-manager|react-native-health|health-connect|HealthKit|expo-sensors|react-native-bluetooth|usb-serial|zebra|honeywell' | cut -d: -f1 | sort -u | head -5 | tr '\n' ' ')
[ -n "$HW" ] && bump RED "hardware/health SDK used in: $HW(confirm with client; health/banking = refuse)"
echo; echo "**$LIGHT**"; echo "$WHY" | sed '/^$/d'
echo "- Not checkable here: health/banking domain, prod-only access, client owns store accounts. Ask at intake."

echo; echo "## Store and native prerequisites"
if [ $MOBILE = 1 ]; then
  PKGID=$(grep -hoE '"package"[[:space:]]*:[[:space:]]*"[^"]+"' app.json 2>/dev/null | head -1 | sed -E 's/.*"([^"]+)"$/\1/')
  [ -z "$PKGID" ] && PKGID=$(grep -hoE "applicationId[[:space:]]*=?[[:space:]]*['\"][^'\"]+['\"]" android/app/build.gradle* 2>/dev/null | head -1 | sed -E "s/.*['\"]([^'\"]+)['\"]$/\1/")
  BUNDLE=$(grep -hoE '"bundleIdentifier"[[:space:]]*:[[:space:]]*"[^"]+"' app.json 2>/dev/null | head -1 | sed -E 's/.*"([^"]+)"$/\1/')
  echo "- Android package: ${PKGID:-MISSING} / iOS bundle id: ${BUNDLE:-MISSING} (a fork or new owner needs its own ids)"
  TSDK=$(grep -hoE 'targetSdkVersion[^0-9]{0,6}[0-9]+' app.json app.config.* android/build.gradle android/app/build.gradle 2>/dev/null | grep -oE '[0-9]+$' | head -1)
  if [ -z "$TSDK" ] && [ -n "$EXPO" ]; then case $(major "$EXPO") in 4[6-8]) TSDK="33 (SDK default)";; 49|50|51) TSDK="34 (SDK default)";; 52|53) TSDK="35 (SDK default)";; 5[4-9]) TSDK="36 (SDK default)";; esac; fi
  echo "- Android targetSdk: ${TSDK:-unknown}. Google Play needs 35+ for updates since Aug 2025 (check the current minimum)."
  case "${TSDK%% *}" in 2*|3[0-4]) trap_ "targetSdk ${TSDK%% *} is below the Play minimum: no store update possible before the SDK bump.";; esac
  grep -qE 'READ_EXTERNAL_STORAGE|WRITE_EXTERNAL_STORAGE|MANAGE_EXTERNAL_STORAGE' app.json android/app/src/main/AndroidManifest.xml 2>/dev/null && trap_ "legacy storage permissions: Android 13+ needs granular media permissions; MANAGE_EXTERNAL_STORAGE needs a Play declaration."
  [ -n "$EXPO" ] && [ -n "$(major "$EXPO")" ] && [ "$(major "$EXPO")" -le 48 ] && trap_ "Expo SDK <= 48: local Android build downloads boost 1.76 from a dead mirror (bench M1: :expo-modules-core:prepareBoost 'Not in GZIP format'). Count time for it or build with EAS."
  [ -n "$RN" ] && M=$(minor "$RN") && [ -n "$M" ] && [ "$M" -le 70 ] && [ $HAS_ANDROID = 1 ] && trap_ "RN 0.$M bare Android: same dead boost/jcenter downloads in ReactAndroid."
  OLD=$(code_grep 'expo-barcode-scanner|rn-pdf-reader-js|expo-app-loading|expo-permissions|@react-native-community/async-storage' | cut -d: -f1 | sort -u | head -5 | tr '\n' ' ')
  [ -n "$OLD" ] && echo "- removed or unmaintained Expo/RN module used in: $OLD"
  [ -z "$BUNDLE" ] && trap_ "no iOS bundleIdentifier: iOS was probably never shipped; count the first App Store setup."
  [ -n "$(pkg expo-media-library)$(pkg react-native-fs)" ] && trap_ "media/file access: Android 13+ granular media permissions and Play's photo/video permission declaration to fill."
  [ -n "$(pkg expo-local-authentication)" ] && trap_ "biometrics: iOS needs NSFaceIDUsageDescription in the config."
fi
echo "### This machine"
echo "- OS: $(uname -s) $(sw_vers -productVersion 2>/dev/null || uname -r)"
NODEV=$(node -v 2>/dev/null); WANT=$(cat .nvmrc .node-version 2>/dev/null | head -1); [ -z "$WANT" ] && WANT=$(node -e "process.stdout.write(require('./package.json').engines?.node||'')" 2>/dev/null)
echo "- node: ${NODEV:-missing}$( [ -n "$WANT" ] && echo ", repo asks for $WANT")"
if [ $MOBILE = 1 ]; then
  JV=$(java -version 2>&1 | grep -v 'Picked up' | head -1); echo "- java: ${JV:-missing}"
  SDKDIR=${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}; [ -z "$SDKDIR" ] && [ -d "$HOME/Library/Android/sdk" ] && SDKDIR="$HOME/Library/Android/sdk"
  if [ -n "$SDKDIR" ] && [ -d "$SDKDIR" ]; then echo "- Android SDK: $SDKDIR (platforms: $(ls "$SDKDIR/platforms" 2>/dev/null | tr '\n' ' '))"; AND=yes; else echo "- Android SDK: missing -> local Android build impossible, use EAS or the Mac"; AND=no; fi
  if command -v xcodebuild >/dev/null && xcodebuild -version >/dev/null 2>&1; then echo "- Xcode: $(xcodebuild -version | head -1), CocoaPods: $(pod --version 2>/dev/null || echo missing)"; IOS=yes
  else echo "- Xcode: missing -> iOS NOT testable here. App Store uploads need a recent Xcode (16+ since Apr 2025, check Apple's current minimum); macOS 14.4 cannot run it: use EAS Build."; IOS=no; fi
  EASV=$(eas --version 2>/dev/null | head -1); echo "- eas-cli: ${EASV:-not installed (npx eas-cli works)}"
  add "Android local build possible" "$AND"; add "iOS local build possible" "$IOS"
fi

echo; echo "## Runtime config (why a build can show a blank page)"
VARS=$(code_grep 'import\.meta\.env\.[A-Z_]+|process\.env\.(EXPO_PUBLIC|NEXT_PUBLIC|REACT_APP|VITE)_[A-Z_]+|Deno\.env\.get\(.[A-Z_]+' | grep -oE '(import\.meta\.env|process\.env)\.[A-Z_]+|Deno\.env\.get\(.[A-Z_]+' | sed -E 's/.*[.(]["'"'"']?//' | grep -vE '^(MODE|DEV|PROD|SSR|BASE_URL|NODE_ENV)$' | sort -u | tr '\n' ' ')
EXAMPLE=$(ls .env.example .env.sample .env.template 2>/dev/null | head -1)
CLIENT=""; SERVER=""; for v in $VARS; do case $v in VITE_*|EXPO_PUBLIC_*|NEXT_PUBLIC_*|REACT_APP_*) CLIENT="$CLIENT$v ";; *) SERVER="$SERVER$v ";; esac; done
echo "- client env vars (needed to start the app): ${CLIENT:-none}"
[ -n "$SERVER" ] && echo "- server / edge function secrets (set in Supabase or the host, never in the app): $SERVER"
VARS=$CLIENT
if [ -n "$VARS" ]; then
  if [ -n "$EXAMPLE" ]; then MISS=""; for v in $VARS; do grep -q "^$v=" "$EXAMPLE" || MISS="$MISS $v"; done; echo "- $EXAMPLE present; not documented in it:${MISS:- none}"
    ls .env .env.local 2>/dev/null | grep -q . || trap_ "no .env: the app starts blank until a dev backend (Supabase project) is set up (bench W1: 'supabaseUrl is required')."
  else echo "- no .env.example: the app needs these values to start. Bench W1 rendered a blank page ('supabaseUrl is required')."; trap_ "env vars without .env.example: plan a dev Supabase/backend before any UI test."; fi
fi
HARD=$(code_grep 'https://[a-z0-9]{20}\.supabase\.co' | cut -d: -f1 | sort -u | head -3 | tr '\n' ' ')
[ -n "$HARD" ] && { echo "- hardcoded Supabase project URL in: $HARD(points to the author's project; swap for the client's dev project)"; trap_ "hardcoded Supabase URL: data goes to whoever owns that project."; }
[ -f patch-supabase.js ] && echo "- patch-supabase.js rewrites the Supabase URL at runtime: audit it"
EXT=$(code_grep 'n8n|webhook\.site|OPENAI_API_KEY|GEMINI|ANTHROPIC_API_KEY|RESEND|TWILIO|STRIPE_SECRET' | grep -oiE 'n8n|openai|gemini|anthropic|resend|twilio|stripe' | tr 'A-Z' 'a-z' | sort -u | tr '\n' ' ')
[ -n "$EXT" ] && echo "- external services the app depends on: $EXT(client must provide accounts/keys for a full test)"

echo; echo "## Risk flags"
code_grep 'eyJhbGciOi|sk_live_|rk_live_|service_role|AIza[0-9A-Za-z_-]{35}|-----BEGIN (RSA |EC )?PRIVATE KEY' | grep -vE 'Deno\.env|auth\.role\(\)|\.md:' | head -5 | cut -c1-140 | sed 's/^/- possible secret: /'
for f in $(git ls-files '.env*' '*.jks' '*.keystore' '*.p8' '*.p12' '*.mobileprovision' 'google-services.json' 'GoogleService-Info.plist' 2>/dev/null | grep -vE 'example|sample|template'); do echo "- committed sensitive file: $f"; done
if [ -d supabase/migrations ]; then
  NT=$(cat supabase/migrations/*.sql 2>/dev/null | grep -ciE 'create table'); NR=$(cat supabase/migrations/*.sql 2>/dev/null | grep -ciE 'enable row level security')
  echo "- Supabase: $NT 'create table', $NR 'enable row level security'$( [ "$NR" -lt "$NT" ] && echo ' -> some tables may lack RLS')"
  grep -liE 'disable row level security' supabase/migrations/*.sql 2>/dev/null | sed 's/^/- RLS disabled in: /'
  grep -lE 'using \(true\)|USING \(true\)' supabase/migrations/*.sql 2>/dev/null | sed 's/^/- policy using (true) in: /'
fi
code_grep 'service_role|SERVICE_ROLE' | grep -vE '^supabase/functions/|\.md:|\.sql:' | cut -d: -f1 | sort -u | head -3 | sed 's/^/- service_role outside edge functions: /'

if [ $STATIC = 0 ] && [ -f package.json ]; then
  echo; echo "## Commands"
  node -e "process.exit(require('./package.json').scripts?.postinstall?0:1)" 2>/dev/null && echo "_postinstall skipped by --ignore-scripts: \`$(node -e "process.stdout.write(require('./package.json').scripts.postinstall)")\`_"
  run(){ echo "### $1"; echo '```'; $TO bash -c "$2" > "$TMP/$1.log" 2>&1; c=$?; tail -n 12 "$TMP/$1.log" | cut -c1-200; echo "exit $c"; echo '```'; return $c; }
  ok(){ [ "$1" = 0 ] && echo OK || echo "FAIL ($1)"; }
  case $PM in
    yarn) if [ -f .yarnrc.yml ]; then I="yarn install --immutable --mode=skip-build"; else I="yarn install --frozen-lockfile --ignore-scripts"; fi;;
    pnpm) I="pnpm install --frozen-lockfile --ignore-scripts";; bun) I="bun install --frozen-lockfile --ignore-scripts";;
    *) if [ -f package-lock.json ]; then I="npm ci --ignore-scripts --no-audit --no-fund"; else I="npm install --ignore-scripts --no-audit --no-fund"; fi;;
  esac
  run install "$I"; add install "$(ok $?)"
  if [ -f tsconfig.json ]; then TSC=tsconfig.json; [ -f tsconfig.app.json ] && TSC=tsconfig.app.json
    if [ -x node_modules/.bin/tsc ]; then run typecheck "node_modules/.bin/tsc --noEmit -p $TSC"; c=$?; add typecheck "$(ok $c), $(grep -c 'error TS' "$TMP/typecheck.log") errors"; else add typecheck "typescript not installed"; fi; fi
  if node -e "process.exit(require('./package.json').scripts?.lint?0:1)" 2>/dev/null; then run lint "npm run -s lint"; c=$?; add lint "$(ok $c), $(grep -oE '[0-9]+ problems? \([0-9]+ errors?, [0-9]+ warnings?\)' "$TMP/lint.log" | tail -1)"; fi
  if node -e "process.exit(require('./package.json').scripts?.build?0:1)" 2>/dev/null; then run build "npm run -s build"; c=$?; add build "$(ok $c)"
    OUT=""; for o in dist build out; do [ -f "$o/index.html" ] && { OUT=$o; break; }; done
    if [ $c = 0 ] && [ -n "$OUT" ] && [ -f "$KIT/rescue-smoke.cjs" ]; then echo "### smoke (built $OUT/ opened in Chromium)"; node -e "require('playwright')" 2>/dev/null || node -e "require('playwright-core')" 2>/dev/null || $TO npx -y -p playwright-core@1.49.1 true >/dev/null 2>&1; node "$KIT/rescue-smoke.cjs" "$OUT" "$TMP/smoke.png" > "$TMP/smoke.log" 2>&1; sc=$?; cat "$TMP/smoke.log"
      case $sc in 0) add "smoke (page renders)" "OK";; 1) add "smoke (page renders)" "BLANK PAGE"; trap_ "built app shows a blank page or crashes: see the smoke JS errors (missing env or backend?).";; *) add "smoke (page renders)" "skipped";; esac; fi; fi
  if node -e "const t=require('./package.json').scripts?.test||'';process.exit(t&&!/no test specified/.test(t)?0:1)" 2>/dev/null; then run test "CI=1 npm test -s"; add tests "$(ok $?)"; else add tests "no test script ($NTEST test files)"; fi
  if [ -n "$EXPO" ]; then
    run expo-doctor "CI=1 npx -y expo-doctor@latest"; c=$?; add expo-doctor "$(ok $c), $(grep -oE '[0-9]+/[0-9]+ checks (passed|failed)' "$TMP/expo-doctor.log" | tail -1)"
    run expo-export "CI=1 npx --no-install expo export --platform android --output-dir $TMP/export"; add "expo export android (JS bundle)" "$(ok $?)"
  fi
  if [ -f package-lock.json ]; then run audit "npm audit --omit=dev"; A=$(grep -oE '[0-9]+ vulnerabilit[a-z]+ \(.*\)|found 0 vulnerabilities' "$TMP/audit.log" | tail -1); add "npm audit (prod)" "${A:-FAIL (network or registry error, re-run)}"
  elif [ $PM = yarn ] && [ ! -f .yarnrc.yml ]; then run audit "yarn audit --groups dependencies --summary"; A=$(grep -oE '[0-9]+ vulnerabilities found' "$TMP/audit.log" | tail -1); [ -n "$A" ] && A="$A ($(grep -oE 'Severity: .*' "$TMP/audit.log" | tail -1 | sed 's/Severity: //;s/ | /, /g'))"; add "yarn audit (prod)" "${A:-FAIL (network or registry error, re-run)}"
  elif [ $PM = pnpm ]; then run audit "pnpm audit --prod"; add "pnpm audit (prod)" "$(tail -1 "$TMP/audit.log")"; fi
fi

echo; echo "## Summary"; echo "| Check | Result |"; echo "|---|---|"
echo "| Traffic light | **$LIGHT** |"; echo "| Test files | $NTEST |"; echo "$SUMMARY" | sed '/^$/d'
[ -n "$TRAPS" ] && { echo; echo "## Known traps (add time to the quote)"; echo "$TRAPS" | sed '/^$/d'; }
echo; echo "_Not tested by this script: device run, native store build, store review, real backend._"
