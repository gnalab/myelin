# tests/lib/report.sh: sourced after env.sh. The result protocol of a suite:
# every assert is one line in $OUT/result.txt, "PASS <name>" or
# "FAIL <name> :: <detail>"; the suite's last line says
# "<suite>: <passed> pass, <failed> fail" and its exit status is non-zero on
# any FAIL. A shell's log fails its run when
#   - it has no "DONE <passed> <failed>" line (a Runner test that didn't finish;
#     "LOAD" too when the config didn't load: a mutation runner counts those apart),
#   - a line (not an assert) matches $FAILS, unless it also matches $ALLOW
#     (a suite's allow-list: an extended regex, e.g. the warnings it provokes).
# (the boot check's list: nix/boot-check/shellenv.sh)
. "$R/nix/boot-check/shellenv.sh"
FAILS=$SHELL_FAILS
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
# qmllog <name> <log> [nodone]: "nodone" for a shell that runs no Runner;
# a Runner test's prefix starts with <name>
qmllog() {
  name=$1 log=$2
  sed -n 's/.*qml: \(PASS .*\)$/\1/p; s/.*qml: \(FAIL .*\)$/\1/p' "$log" >> "$OUT/result.txt"
  if [ "${3:-}" != nodone ] && ! grep -q 'qml: DONE [0-9]* [0-9]*$' "$log"; then
    if grep -q 'Configuration Loaded' "$log"; then
      fail "$name: no DONE" "see $log$(grep -q '^TIMEOUT' "$log" && echo ' (timed out)')"
    else
      fail "$name: LOAD the config did not load" "$(grep -m 3 -E 'ERROR|error|Error' "$log" | tr '\n' ' ')"
    fi
  elif [ "${3:-}" != nodone ] && ! grep -qF "qml: PASS $name" "$log" && ! grep -qF "qml: FAIL $name" "$log"; then
    # A DONE but none of this test's asserts (its Runner's prefix starts
    # with the name): another test ran in its place
    fail "$name: no assert of its own" "see $log"
  fi
  problems "$name" "$log"
}

# problems <name> <log>: the log lines matching $FAILS (not asserts, not
# allowed) as FAILs
problems() {
  grep -E "$FAILS" "$2" | grep -vE 'qml: (PASS|FAIL|DONE) ' | { if [ -n "$ALLOW" ]; then grep -vE "$ALLOW"; else cat; fi; } |
    while IFS= read -r line; do fail "$1: log" "$line"; done
}

# Jobs run in the background whose exit status counts: a job that gives up
# (a setup's `exit 2`) loses its asserts, so it fails the suite.
#   job <name> <command...>     runs the command in a background subshell
#   ( BGJOBS=; ... ) & track <name>   the same for a block (a job starts with
#                               no list of its own: the parent's isn't its)
#   bgwait                      waits for each, a FAIL for one that exited
#                               non-zero
BGJOBS=
track() {
  BGJOBS="$BGJOBS
$! $1"
}
job() {
  n=$1
  shift
  (BGJOBS= && "$@") &
  track "$n"
}
bgwait() {
  while read -r pid name; do
    [ -n "$pid" ] || continue
    wait "$pid"
    rc=$?
    [ "$rc" = 0 ] || fail "$SUITE: $name exited $rc" "its asserts are missing"
  done << EOF
$BGJOBS
EOF
  BGJOBS=
}

# leftovers: a FAIL for every process still running with the work folder in
# its arguments (a shell a test didn't stop), which it then ends
leftovers() {
  command -v pgrep > /dev/null || { fail "$SUITE: leftovers" "no pgrep on PATH"; return; }
  for pid in $(pgrep -f "$W/"); do
    fail "$SUITE: left running" "$(tr '\0' ' ' < "/proc/$pid/cmdline" 2> /dev/null | cut -c 1-200)"
    kill "$pid" 2> /dev/null
  done
}

# summary: the counts, the FAIL lines; non-zero on any FAIL or no assert
# (after waiting for the background jobs, and checking for leftovers)
summary() {
  bgwait
  leftovers
  p=$(grep -c '^PASS ' "$OUT/result.txt" 2> /dev/null)
  f=$(grep -c '^FAIL ' "$OUT/result.txt" 2> /dev/null)
  grep '^FAIL ' "$OUT/result.txt" 2> /dev/null
  [ "${p:-0}" -gt 0 ] || { echo "FAIL $SUITE: no assert ran" >> "$OUT/result.txt"; f=$((${f:-0} + 1)); }
  echo "$SUITE: ${p:-0} pass, ${f:-0} fail" | tee -a "$OUT/result.txt"
  [ "${f:-0}" = 0 ]
}
