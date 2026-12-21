#!/bin/sh
# The lock suite: the lock screen fails closed, and the idle dim and side
# strip around it. Each phase runs an offscreen copy of the installed shell
# with its own test as shell.qml.
#   service  the Lock service (service.qml): typing, a wrong password, the
#            rest, a slow check, the leave delay, and what must never unlock:
#            lock() during the delay, the unlock that waits for secure
#            cancelled by lock() and by sleep, sleep during the delay
#            (secure or not), the lock lost during the delay or at rest
#            (the retry locks again), a compositor that refuses the lock
#            a few times or for good (tried on, never given up, one
#            notification and one log line per streak; unlock() ends the
#            tries), the lock lost during a check; the password in no log,
#            file of the home (state, cache, config) or process's
#            arguments or environment (lib/secrets.sh)
#   giveup   a check PAM never answers (giveup.qml, the "hang" service):
#            given up after lock.checkTimeout, still locked, the next Enter
#            checks anew; 0 waits; the password in no log or file
#   flow     the lock screen over a fake session lock (flow.qml): the
#            curtains and the fill before the unlock, lock() during the fill,
#            the unlock that waits for secure, the lock the compositor ends
#   ipc      the whole shell: its lock target has lock and isLocked, no
#            unlock; a call of unlock is refused, nothing unlocks
#   keyboard the plugin's Keyboard offscreen (keyboard.qml)
#   idle     the idle dim and the countdown peek (idle.qml)
#   side     the side strip and workspace stepping (side.qml)
# service, giveup, flow and ipc are the fail-closed cases the flake check
# runs (checks.tests-lock). Run by tests/run.sh (or alone: sh
# tests/lock/test.sh); service, giveup and flow need NSSW (PAM as the test
# user). Phases: $PHASES (default all).
T=$(cd "$(dirname "$0")/.." && pwd)
S=$T/lock
. "$T/lib/env.sh" lock
. "$T/lib/shell.sh"
. "$T/lib/report.sh"
. "$T/lib/secrets.sh"
. "$T/fakes/nss.sh"
. "$T/fakes/pam.sh"
ALLOW=
trap cleanup EXIT
: > "$OUT/result.txt"
PHASES=${PHASES:-service giveup flow ipc keyboard idle side}
SECRET=hunter2Secret

# lockcopy <out> <qml>: the installed shell offscreen, <qml> as shell.qml,
# the test lib
lockcopy() {
  shellcopy "$1"
  cp "$S/$2" "$1/shell.qml"
  chmod u+w "$1/shell.qml"
  testlib "$1"
}

# pamrun <name> <secs>: the phase's config ($CFG) with PAM as the test user
# over the test services, to its DONE
pamrun() {
  nss_setup "$W/nss-$1"
  pam_dir "$W/pam-$1"
  # (NSS_ENV: assignments, split on purpose)
  # shellcheck disable=SC2086
  runqml "$CFG" "$OUT/$1.log" "$2" $NSS_ENV PAMDIR="$W/pam-$1" ARGV="$OUT/$1-argv.txt"
  qmllog "$1" "$OUT/$1.log"
}

service() {
  CFG=$W/cfg-service
  lockcopy "$CFG" service.qml
  # The rest after 400 ms, not 30 s
  edit "$CFG/services/Lock.qml" '        interval: 30000' '        interval: 400'
  # The retry after a second loss after 500 ms, not 5 s
  edit "$CFG/services/Lock.qml" '        readonly property int later: 5000' '        readonly property int later: 500'
  newhome "$W/h-service"
  pamrun service 90
  # Each streak of losses logs its first, and its second (with the
  # notification), never more: 6 streaks, 3 of them with a second loss
  expect "service: a lost lock's first try again logged once per streak" \
    "$(grep -c 'qml: lock: .*; trying again in a second$' "$OUT/service.log")" 6
  expect "service: a lost lock's second loss logged once per streak" \
    "$(grep -c 'qml: lock: .* again; the session is not locked, trying every 0.5 s until it is$' "$OUT/service.log")" 3
  secret_check "service: the password" "$SECRET" "$OUT/service.log" "$OUT/service-argv.txt" "$H"
}

giveup() {
  CFG=$W/cfg-giveup
  lockcopy "$CFG" giveup.qml
  newhome "$W/h-giveup"
  pamrun giveup 60
  secret_check "giveup: the password" "$SECRET" "$OUT/giveup.log" "$H"
}

flow() {
  CFG=$W/cfg-flow
  lockcopy "$CFG" flow.qml
  cp "$FAKES/qml/FakeSessionLock.qml" "$CFG/lock/"
  cp "$FAKES/qml/FakeCtl.qml" "$CFG/services/"
  chmod u+w "$CFG/lock/FakeSessionLock.qml" "$CFG/services/FakeCtl.qml"
  L=$CFG/lock/LockScreen.qml
  edit "$L" '    WlSessionLock {
        id: session

        locked: wish.locked' '    FakeSessionLock {
        id: session

        wanted: wish.locked'
  edit "$L" '        WlSessionLockSurface {' '        FloatingWindow {'
  newhome "$W/h-flow"
  pamrun flow 60
  secret_check "flow: the password" "$SECRET" "$OUT/flow.log" "$H"
}

ipcphase() {
  CFG=$W/cfg-ipc
  shellcopy "$CFG"
  newhome "$W/h-ipc"
  launch "$CFG" "$OUT/ipc.log"
  wait_ready >> "$OUT/result.txt" || { stop; return; }
  show=$(ipc show)
  printf '%s\n' "$show" > "$OUT/ipc-show.txt"
  # The lock target's functions: the lines after "target lock" up to the
  # next target
  fns=$(printf '%s\n' "$show" | sed -n '/^target lock$/,/^target /{/^  function /s/^  function \([a-zA-Z]*\).*/\1/p}' | sort | tr '\n' ' ')
  expect "ipc: the lock target has lock and isLocked, nothing else" "$fns" "isLocked lock "
  expect "ipc: no target has an unlock function" "$(printf '%s\n' "$show" | grep -ci unlock)" 0
  out=$(ipc call lock unlock)
  case $out in
  *"No function"* | *"no function"* | *"not found"* | *"Not found"*) pass "ipc: call lock unlock is refused" ;;
  *) fail "ipc: call lock unlock is refused" "got [$out]" ;;
  esac
  expect "ipc: not locked (nothing locked or unlocked it)" "$(ipc call lock isLocked)" false
  stop
  problems ipc "$OUT/ipc.log"
}

keyboard() {
  CFG=$W/cfg-keyboard
  rm -rf "$CFG"
  mkdir -p "$CFG"
  cp "$S/keyboard.qml" "$CFG/shell.qml"
  chmod u+w "$CFG/shell.qml"
  testlib "$CFG"
  newhome "$W/h-keyboard"
  runqml "$CFG" "$OUT/keyboard.log" 30
  qmllog keyboard "$OUT/keyboard.log"
  expect "keyboard: logs nothing of its own" \
    "$(grep -i 'keyboard\|xkb\|wayland' "$OUT/keyboard.log" | grep -vc 'qml: \(PASS\|FAIL\|DONE\)\|Launching config\|cfg-keyboard')" 0
}

idle() {
  CFG=$W/cfg-idle
  lockcopy "$CFG" idle.qml
  # The dim stage is the test's (no idle-notify offscreen); IdleDim's
  # windows within its reach
  edit "$CFG/services/Idle.qml" '    readonly property bool dimmed: dimStage.isIdle && !Lock.active' '    property bool testIdle: false
    readonly property bool dimmed: testIdle && !Lock.active'
  edit "$CFG/lock/IdleDim.qml" '    id: root
' '    id: root

    readonly property var testInstances: testVariants.instances
'
  edit "$CFG/lock/IdleDim.qml" '    Variants {
' '    Variants {
        id: testVariants
'
  newhome "$W/h-idle"
  runqml "$CFG" "$OUT/idle.log" 60
  qmllog idle "$OUT/idle.log"
}

side() {
  CFG=$W/cfg-side
  lockcopy "$CFG" side.qml
  cp "$FAKES/qml/FakeCompositorIpc.qml" "$CFG/services/Niri.qml"
  chmod u+w "$CFG/services/Niri.qml"
  newhome "$W/h-side"
  runqml "$CFG" "$OUT/side.log" 30 NIRI_SOCKET="$W/no-niri"
  qmllog side "$OUT/side.log"
}

for ph in $PHASES; do
  case $ph in
  service | giveup | flow | keyboard | idle | side) job "$ph" "$ph" ;;
  ipc) job ipc ipcphase ;;
  *) fail "lock: phase $ph" "no such phase" ;;
  esac
done
summary
