#!/bin/sh
# The test lib itself (tests/lib): what every suite relies on.
#   stop     a launched shell's pid is quickshell's own; after stop it is gone,
#            and so is the tool it started, and nothing runs with the config
#            in its arguments
#   strays   a process that left the run (its parent gone, nothing of the
#            work folder in its arguments) is found by its H and ended
#   runner   lib/Runner.qml's asserts, waitFor, hold, find, piece, run and DONE
#            (runner.qml); a test that never ends is stopped at runqml's
#            timeout and reported as no DONE
#   jobs     a background job that exits non-zero is a FAIL (job, track,
#            bgwait)
#   secrets  secret_check: a trace, no trace, a missing path
#   fakes    the launcher copy has the fakes first; the python fakes start
#            this run's python3
#   pam      PAM as the test user (fakes/nss.sh, pam.sh): a service that lets
#            in, one that refuses (pam.qml)
#   bus      a private D-Bus (fakes/dbus.sh): a NotificationServer owns its
#            name there (bus.qml)
# pam and bus need NSSW and DBUS, the nss_wrapper and dbus packages (run.sh
# builds them).
# Run by tests/run.sh (or alone: sh tests/selftest/test.sh).
T=$(cd "$(dirname "$0")/.." && pwd)
S=$T/selftest
. "$T/lib/env.sh" selftest
. "$T/lib/shell.sh"
. "$T/lib/report.sh"
. "$T/lib/secrets.sh"
. "$T/fakes/nss.sh"
. "$T/fakes/pam.sh"
. "$T/fakes/dbus.sh"
trap cleanup EXIT
: > "$OUT/result.txt"

# sub <name> <command...>: the command's results in a result file of its
# own ($W/sub-<name>/result.txt), not the suite's
sub() {
  n=$1
  shift
  mkdir -p "$W/sub-$n"
  : > "$W/sub-$n/result.txt"
  (OUT=$W/sub-$n && "$@")
}
has() { # <name> <sub> <extended regex>: the sub's results have a line
  if grep -qE -- "$3" "$W/sub-$2/result.txt"; then pass "$1"; else fail "$1" "no line /$3/ in $W/sub-$2/result.txt"; fi
}

# mkcfg <dir> [qml]: a config of the qml (default runner.qml) (one per
# phase: the phases run at once and look for their own shells by it)
mkcfg() {
  rm -rf "$1"
  mkdir -p "$1"
  testlib "$1"
  cp "$S/${2:-runner.qml}" "$1/shell.qml"
}

stopcheck() {
  CFG=$W/cfg-stop
  mkcfg "$CFG"
  newhome "$W/h-stop"
  launch "$CFG" "$OUT/stop.log" MODE=hang
  wait_ready >> "$OUT/result.txt" || { stop; return; }
  expect "stop: ipc answers" "$(ipc call probe ping)" pong
  expect "stop: the shell started its tool" "$(for p in $(below "$QS_PID"); do tr '\0' ' ' < "/proc/$p/cmdline"; done | sed 's|^/[^ ]*/||')" "sleep 600 "
  args=$(tr '\0' ' ' < "/proc/$QS_PID/cmdline")
  case $args in
  *"-p $CFG"*) pass "stop: QS_PID runs the config" ;;
  *) fail "stop: QS_PID runs the config" "pid $QS_PID: $args" ;;
  esac
  stop
  if kill -0 "$QS_PID" 2> /dev/null; then fail "stop: the pid is gone" "pid $QS_PID still runs"; else pass "stop: the pid is gone"; fi
  expect "stop: nothing runs the config" "$(pgrep -f -- "-p $CFG" | tr '\n' ' ')" ""
  expect "stop: nothing runs from its home (its tool ended too)" "$(strays "$H")" ""
}

hasstrays() { [ -n "$(strays "$1")" ]; }
gone() { ! kill -0 "$1" 2> /dev/null; }
straycheck() {
  # Started and left: its parent (the subshell) ends at once
  (env H="$W/stray/h" HOME="$W/stray/h/home" sleep 600 > /dev/null 2>&1 &)
  poll 5 hasstrays "$W/stray"
  p=$(strays "$W/stray")
  expect "strays: found by its H" "$(tr '\0' ' ' < "/proc/$p/cmdline" 2> /dev/null)" "sleep 600 "
  expect "strays: endstrays names it" "$(endstrays "$W/stray")" "sleep 600 "
  poll 5 gone "$p"
  expect "strays: ended" "$(strays "$W/stray")" ""
}

runner() {
  CFG=$W/cfg-runner
  mkcfg "$CFG"
  newhome "$W/h-runner"
  runqml "$CFG" "$OUT/runner.log" 30
  qmllog runner "$OUT/runner.log"
  expect "runner: DONE counts" "$(sed -n 's/.*qml: DONE //p' "$OUT/runner.log")" "10 0"
  # A test that never ends: stopped at the timeout, reported
  newhome "$W/h-hang"
  sub hang runqml "$CFG" "$OUT/hang.log" 3 MODE=hang
  expect "runner: a hanging test is stopped" "$(pgrep -f -- "-p $CFG" | tr '\n' ' ')" ""
  sub hang qmllog hang "$OUT/hang.log"
  has "runner: a hanging test is no DONE (timed out)" hang '^FAIL hang: no DONE :: .*\(timed out\)'
  # Another test's log (a config that ran the wrong shell.qml): no assert
  # of this one's
  sub other qmllog other "$OUT/runner.log"
  has "runner: a log without the test's own asserts fails" other '^FAIL other: no assert of its own'
}

jobcheck() {
  sub jobs sh -c '. "$T/lib/report.sh"
    job ok true
    job broken sh -c "exit 2"
    ( BGJOBS=
      exit 3 ) & track block
    bgwait'
  has "jobs: a job that exits 2 fails" jobs '^FAIL selftest: broken exited 2 '
  has "jobs: a tracked block that exits 3 fails" jobs '^FAIL selftest: block exited 3 '
  expect "jobs: a job that exits 0 passes" "$(grep -c 'selftest: ok exited' "$W/sub-jobs/result.txt")" 0
}

secrets() {
  mkdir -p "$W/sec/a"
  echo "the pw-S3CRET here" > "$W/sec/a/log"
  sub sec secret_check hit pw-S3CRET "$W/sec"
  has "secrets: a trace fails" sec '^FAIL hit: the secret left a trace :: .*sec/a/log'
  sub sec2 secret_check clean other-SECRET "$W/sec"
  has "secrets: no trace passes" sec2 '^PASS clean'
  sub sec3 secret_check gone pw-S3CRET "$W/sec" "$W/no-such-folder"
  has "secrets: a missing path fails" sec3 '^FAIL gone :: no .*no-such-folder'
}

fakes() {
  expect "fakes: the launcher puts the fakes first" "$(grep -c "^PATH=\"\${TEST_PATH:-$FAKEBIN" "$QS")" 1
  for f in "$FAKEBIN"/*; do
    [ -L "$f" ] && continue
    line=$(head -n 1 "$f")
    case $line in
    "#!$PY"* | "#!/bin/sh") ;;
    *) fail "fakes: $(basename "$f") starts sh or this python3" "$line" ;;
    esac
  done
  pass "fakes: every fake starts sh or this python3"
  newhome "$W/h-fakes"
  mkdir -p "$W/fake"
  echo '{"mode": "running"}' > "$W/fake/ts.json"
  (inhome FAKE="$W/fake" tailscale status --json) > "$OUT/fake-tailscale.txt" 2>&1
  expect "fakes: a python fake runs (tailscale)" "$?" 0
  expect "fakes: the fake logged its call" "$(grep -c 'status' "$W/fake/calls.log" 2> /dev/null)" 1
}

pamcheck() {
  CFG=$W/cfg-pam
  mkcfg "$CFG" pam.qml
  newhome "$W/h-pam"
  nss_setup "$W/nss-pam"
  pam_dir "$W/pam"
  # (NSS_ENV: assignments, split on purpose)
  # shellcheck disable=SC2086
  runqml "$CFG" "$OUT/pam.log" 30 $NSS_ENV PAMDIR="$W/pam"
  qmllog pam "$OUT/pam.log"
}

buscheck() {
  CFG=$W/cfg-bus
  mkcfg "$CFG" bus.qml
  newhome "$W/h-bus"
  nss_setup "$W/nss-bus"
  dbus_start "$RT/bus" || { fail "bus: dbus-daemon starts" "see $RT/bus.log"; return; }
  q="$DBUS/bin/dbus-send --session --print-reply --dest=org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus.GetNameOwner string:org.freedesktop.Notifications"
  # shellcheck disable=SC2086
  runqml "$CFG" "$OUT/bus.log" 30 $NSS_ENV DBUS_SESSION_BUS_ADDRESS="$BUS" BUS_CHECK="$q"
  dbus_stop
  qmllog bus "$OUT/bus.log"
}

for ph in stopcheck straycheck runner jobcheck secrets fakes pamcheck buscheck; do job "$ph" "$ph"; done
summary
