#!/usr/bin/env bash
# Pomwik App Rescue: one-command intake (27 Nov 2026).
# Usage: rescue-intake.sh <git-url | local dir | .zip> [out-dir]
# Makes a read-only copy of the client repo in a temp folder (shallow clone, or copy / unzip),
# runs the static baseline (nothing installed or built) and writes to out-dir (default ./intake-<name>-<date>):
#   baseline.md  (technical, internal)   estimate.md  (hours, internal)   prediagnostic.md  (plain French, for the client after Firas rereads)
# The client's repo is never modified. Add --full to also install/build/test (slower, runs the project's build scripts).
set -u
KIT=$(cd "$(dirname "$0")" && pwd)
FULL=""; [ "${1:-}" = "--full" ] && { FULL=1; shift; }
SRC=${1:?usage: rescue-intake.sh [--full] <git-url|dir|zip> [out-dir]}
NAME=$(basename "${SRC%.git}" .zip); NAME=${NAME:-app}
OUT=${2:-./intake-$NAME-$(date -u +%F)}
mkdir -p "$OUT" && OUT=$(cd "$OUT" && pwd)
WORK=$(mktemp -d 2>/dev/null || mktemp -d -t ri); trap 'rm -rf "$WORK"' EXIT
case "$SRC" in
  http*://*|git@*) git clone -q --depth 200 "$SRC" "$WORK/$NAME" || { echo "clone failed: $SRC" >&2; exit 1; };;
  *.zip) mkdir -p "$WORK/$NAME" && unzip -q "$SRC" -d "$WORK/$NAME" || exit 1
         D=$(ls -A "$WORK/$NAME"); [ "$(echo "$D" | wc -l)" -eq 1 ] && [ -d "$WORK/$NAME/$D" ] && mv "$WORK/$NAME/$D" "$WORK/$NAME.x" && rm -rf "$WORK/$NAME" && mv "$WORK/$NAME.x" "$WORK/$NAME";;
  *) [ -d "$SRC" ] || { echo "not found: $SRC" >&2; exit 1; }
     if [ -d "$SRC/.git" ]; then git clone -q "$SRC" "$WORK/$NAME"; else cp -R "$SRC" "$WORK/$NAME"; fi;;
esac
if [ -n "$FULL" ]; then bash "$KIT/rescue-baseline.sh" "$WORK/$NAME" > "$OUT/baseline.md"
else bash "$KIT/rescue-baseline.sh" --static "$WORK/$NAME" > "$OUT/baseline.md"; fi
node "$KIT/rescue-report.cjs" "$OUT/baseline.md" --estimate > "$OUT/estimate.md"
node "$KIT/rescue-report.cjs" "$OUT/baseline.md" --client > "$OUT/prediagnostic.md"
LIGHT=$(grep -m1 -oE '^\*\*(GREEN|ORANGE|RED)\*\*$' "$OUT/baseline.md" | tr -d '*')
TOTAL=$(grep -oE '\*\*[0-9.]+-[0-9.]+\*\* \| \*\*total' "$OUT/estimate.md" | grep -oE '[0-9.]+-[0-9.]+')
echo "$NAME: ${LIGHT:-?}, first estimate ${TOTAL:-?} h. Files in $OUT (baseline.md, estimate.md, prediagnostic.md)."
