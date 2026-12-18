# tests/lib/report.sh: sourced after env.sh. The result protocol of a suite:
# every assert is one line in $OUT/result.txt, "PASS <name>" or
# "FAIL <name> :: <detail>"; the suite's last line says
# "<suite>: <passed> pass, <failed> fail" and its exit status is non-zero on
# any FAIL. A shell's log fails its run when
#   - it has no "DONE <passed> <failed>" line (a Runner test that didn't finish;
#     "LOAD" too when the config didn't load: a mutation runner counts those apart),
#   - a line (not an assert) matches $FAILS, unless it also matches $ALLOW
#     (a suite's allow-list: an extended regex, e.g. the warnings it provokes).
FAILS='TypeError|ReferenceError|Binding loop|is not a type|failed to load|Failed to load| island: | settings: |will not be used'
ALLOW=${ALLOW:-}

# pass <name> / fail <name> <detail>: one assert from a script
pass() { echo "PASS $1" >> "$OUT/result.txt"; }
fail() { echo "FAIL $1 :: ${2:-}" >> "$OUT/result.txt"; }
# expect <name> <got> <want>
expect() {
  if [ "$2" = "$3" ]; then pass "$1"; else fail "$1" "got [$2] want [$3]"; fi
}

# The asserts of a shell's log (a Runner test's or any shell's that prints
# PASS/FAIL lines) into result.txt, plus its problems.
# qmllog <name> <log> [nodone]: "nodone" for a shell that runs no Runner
qmllog() {
  name=$1 log=$2
  sed -n 's/.*qml: \(PASS .*\)$/\1/p; s/.*qml: \(FAIL .*\)$/\1/p' "$log" >> "$OUT/result.txt"
  if [ "${3:-}" != nodone ] && ! grep -q 'qml: DONE [0-9]* [0-9]*$' "$log"; then
    if grep -q 'Configuration Loaded' "$log"; then
      fail "$name: no DONE" "see $log$(grep -q '^TIMEOUT' "$log" && echo ' (timed out)')"
    else
      fail "$name: LOAD the config did not load" "$(grep -m 3 -E 'ERROR|error|Error' "$log" | tr '\n' ' ')"
    fi
  fi
  problems "$name" "$log"
}

# problems <name> <log>: the log lines matching $FAILS (not asserts, not
# allowed) as FAILs
problems() {
  grep -E "$FAILS" "$2" | grep -vE 'qml: (PASS|FAIL|DONE) ' | { if [ -n "$ALLOW" ]; then grep -vE "$ALLOW"; else cat; fi; } |
    while IFS= read -r line; do fail "$1: log" "$line"; done
}

# summary: the counts, the FAIL lines; non-zero on any FAIL or no assert
summary() {
  p=$(grep -c '^PASS ' "$OUT/result.txt" 2> /dev/null)
  f=$(grep -c '^FAIL ' "$OUT/result.txt" 2> /dev/null)
  grep '^FAIL ' "$OUT/result.txt" 2> /dev/null
  [ "${p:-0}" -gt 0 ] || { echo "FAIL $SUITE: no assert ran" >> "$OUT/result.txt"; f=$((${f:-0} + 1)); }
  echo "$SUITE: ${p:-0} pass, ${f:-0} fail" | tee -a "$OUT/result.txt"
  [ "${f:-0}" = 0 ]
}
