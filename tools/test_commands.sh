#!/bin/bash
# Tries each command once, asks what happened, and logs it to test-results.log.
# Play some music at a moderate volume first.
cd "$(dirname "$0")/.." || exit 1
Z=.build/release/zcinema
LOG=test-results.log
[ -x "$Z" ] || { echo "Build it first: swift build -c release"; exit 1; }
{ date; "$Z" list; "$Z" status; "$Z" tone; } > "$LOG" 2>&1

try() { # what to expect, command to send, [command that undoes it]
  echo
  echo "> zcinema $2: $1"
  read -r -p "  Enter to send (x = skip): " go
  if [ "$go" = "x" ]; then echo "$2 | skipped" >> "$LOG"; return; fi
  # $2 and $3 are split on purpose: "set bass -10" is three arguments.
  out=$("$Z" $2 2>&1); echo "$out"
  read -r -p "  Did it work? y/n, plus any notes: " answer
  echo "$2 | $answer | $out" >> "$LOG"
  if [ -n "$3" ]; then "$Z" $3 > /dev/null 2>&1; echo "  (undone with: $3)"; fi
}

# Put the bass back where it was at the end.
BASS=$("$Z" tone | sed -n 's/^bass: \(-*[0-9]*\) dB.*/\1/p')

try "less bass"               "set bass -15" "set bass ${BASS:-0}"
try "silence"                 "mute on"      "mute off"
try "music stops (AUX input)" "input"        "input"
try "the sound may change"    "srs"          "srs"
try "the speakers turn off"   "power"        "power"

echo
echo "Done. Results in $LOG"
