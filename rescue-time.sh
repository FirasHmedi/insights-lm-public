#!/usr/bin/env bash
# Pomwik App Rescue: time log for RESCUE-LOG.md (measured hours drive pricing and the 1.5x stop rule).
# Usage (inside the rescue repo):
#   rescue-time.sh start "what I work on"     starts the clock (state kept in .git/, never committed)
#   rescue-time.sh stop  "result"             adds a row to the Time log table of RESCUE-LOG.md
#   rescue-time.sh total [estimate-high-h]    sums the Hours column; with the high estimate, says when 1.5x is passed
set -u
GD=$(git rev-parse --git-dir 2>/dev/null) || { echo "run inside the rescue repo" >&2; exit 1; }
ST="$GD/rescue-timer"; LOG=RESCUE-LOG.md
case "${1:-}" in
  start) [ -f "$ST" ] && { echo "already running since $(sed -n 2p "$ST"): $(sed -n 3p "$ST")" >&2; exit 1; }
         printf '%s\n%s\n%s\n' "$(date +%s)" "$(date -u '+%F %H:%M')" "${2:-work}" > "$ST"; echo "started: ${2:-work}";;
  stop)  [ -f "$ST" ] || { echo "not running" >&2; exit 1; }
         [ -f "$LOG" ] || { echo "no $LOG here (copy RESCUE-LOG.template.md first)" >&2; exit 1; }
         S0=$(sed -n 1p "$ST"); D0=$(sed -n 2p "$ST"); W=$(sed -n 3p "$ST"); NOW=$(date +%s)
         H=$(awk -v a="$S0" -v b="$NOW" 'BEGIN{printf "%.2f", (b-a)/3600}')
         ROW="| ${D0%% *} | ${D0#* }-$(date -u +%H:%M) | $H | $W | ${2:-} |"
         awk -v row="$ROW" '
           /^## Time log/ {inlog=1}
           inlog && /^\|/ {last=NR}
           inlog && /^## / && !/^## Time log/ {inlog=0}
           {lines[NR]=$0}
           END {for (i=1;i<=NR;i++){print lines[i]; if (i==last) print row} if (!last) {print ""; print "## Time log"; print "| Date | Start-End (UTC) | Hours | What | Result |"; print "|---|---|---|---|---|"; print row}}' "$LOG" > "$LOG.tmp" && mv "$LOG.tmp" "$LOG"
         rm -f "$ST"; echo "logged $H h: $W";;
  total) T=$(awk -F'|' '/^## Time log/{f=1;next} /^## /{f=0} f && $4 ~ /^ *[0-9.]+ *$/ {s+=$4} END{printf "%.2f", s}' "$LOG")
         echo "total: $T h"
         if [ -n "${2:-}" ]; then awk -v t="$T" -v e="$2" 'BEGIN{ if (t > e*1.5) print "STOP: over 1.5x the estimate (" e*1.5 " h): ask Firas"; else if (t > e) print "over the estimate, under 1.5x (" e*1.5 " h)"; else print "within the estimate" }'; fi;;
  *) sed -n '2,6p' "$0"; exit 1;;
esac
