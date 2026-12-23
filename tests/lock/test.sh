#!/bin/sh
# The lock suite: the lock screen fails closed, and the idle dim and side
# strip around it. Each phase runs an offscreen copy of the installed shell
# with its own test as shell.qml.
#   service  the Lock service (service.qml): typing, a wrong password, the
#            rest, a slow check, and what must never unlock: the unlock
#            that waits for secure cancelled by lock(), by sleep and by the
#            lock lost, the lock lost at rest (the retry locks again), a compositor that refuses the lock
#            a few times or for good (tried on, never given up, one
#            notification and one log line per streak; unlock() ends the
#            tries), the lock lost during a check; the password in no log,
#            file of the home (state, cache, config) or process's
#            arguments or environment (lib/secrets.sh); Caps Lock from a
#            fake LED (fakes/sysfs.sh), read when the lock appears and when
#            the prompt wakes
#   giveup   a check PAM never answers (giveup.qml, the "hang" service):
#            given up after lock.checkTimeout, still locked, the next Enter
#            checks anew; 0 waits; the password in no log or file
#   flow     the lock screen over a fake session lock (flow.qml): the
#            curtains while PAM checks and their fade after the unlock, a
#            wrong password and Escape taking them down, the unlock that
#            waits for secure, the lock lost while it waits, the lock the
#            compositor ends
#   ipc      the whole shell: its lock target has lock and get, no
#            unlock; a call of unlock is refused, nothing unlocks; every
#            target's functions (the names keybinds call); idle get
#   idle     the idle dim and the countdown peek (idle.qml)
#   side     the side strip and workspace stepping (side.qml)
# service, giveup, flow and ipc are the fail-closed cases (checks.tests-lock);
# service, giveup and flow need NSSW (PAM as the test user).
T=$(cd "$(dirname "$0")/.." && pwd)
export SUITE=lock
. "$T/lib/suite.sh"
. "$T/lib/secrets.sh"
. "$T/fakes/nss.sh"
. "$T/fakes/pam.sh"
. "$T/fakes/sysfs.sh"
# (ALLOW: read by lib/report.sh)
# shellcheck disable=SC2034
ALLOW=
PHASES=${PHASES:-service giveup flow ipc idle side}
SECRET=hunter2Secret

# lockcopy <out> <qml>: the installed shell offscreen, <qml> as shell.qml,
# the test lib
lockcopy() {
  shellcopy "$1"
  cp "$S/$2" "$1/shell.qml"
  chmod u+w "$1/shell.qml"
  testlib "$1"
}

# pamrun <name> <secs> [assignment...]: the phase's config ($CFG) with PAM
# as the test user over the test services, to its DONE
pamrun() {
  pam_name=$1 pam_secs=$2
  shift 2
  nss_setup "$W/nss-$pam_name"
  pam_dir "$W/pam-$pam_name"
  # (NSS_ENV: assignments, split on purpose)
  # shellcheck disable=SC2086
  runqml "$CFG" "$OUT/$pam_name.log" "$pam_secs" $NSS_ENV PAMDIR="$W/pam-$pam_name" ARGV="$OUT/$pam_name-argv.txt" "$@"
  qmllog "$pam_name" "$OUT/$pam_name.log"
}

service() {
  CFG=$W/cfg-service
  lockcopy "$CFG" service.qml
  # The rest after 400 ms, not 30 s
  edit "$CFG/services/Lock.qml" '        interval: 30000' '        interval: 400'
  # The retry after a second loss after 500 ms, not 5 s
  edit "$CFG/services/Lock.qml" '        readonly property int later: 5000' '        readonly property int later: 500'
  newhome "$W/h-service"
  sysfs_caps "$W/sys-service" 1
  pamrun service 90 MYELIN_SYSFS="$W/sys-service"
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
  expect "ipc: the lock target has lock and get, nothing else" "$fns" "get lock "
  expect "ipc: no target has an unlock function" "$(printf '%s\n' "$show" | grep -ci unlock)" 0
  out=$(ipc call lock unlock)
  case $out in
  *"No function"* | *"no function"* | *"not found"* | *"Not found"*) pass "ipc: call lock unlock is refused" ;;
  *) fail "ipc: call lock unlock is refused" "got [$out]" ;;
  esac
  expect "ipc: not locked (nothing locked or unlocked it)" "$(ipc call lock get)" false
  # Every target's functions as "target function", sorted
  table=$(printf '%s\n' "$show" | sed -n '/^target /{s/^target //;h;};/^  function /{s/^  function \([a-zA-Z]*\).*/\1/;H;x;s/\n/ /;p;s/ .*//;x;}' | sort | tr '\n' ' ')
  expect "ipc: every target's functions" "$table" "display down display get display keyboardDown display keyboardUp display set display up \
idle allowSleep idle get idle keepAwake idle toggle island close island dismissPeek island get island hide island list island open island show island toggle island toggleHidden \
lock get lock lock media next media previous media toggle network acceptPairing network rejectPairing network submitPairing \
notifications clear notifications dismiss notifications get notifications invoke notifications off notifications on notifications toggle \
settings get settings list settings reload settings reset settings resetAll settings set sound down sound set sound toggle sound up \
tray list wallpaper get wallpaper next wallpaper previous wallpaper random wallpaper set wallpaper setOutput "
  expect "ipc: idle get: not kept awake" "$(ipc call idle get)" false
  ipc call idle toggle > /dev/null
  expect "ipc: idle get after toggle: kept awake" "$(ipc call idle get)" true
  stop
  problems ipc "$OUT/ipc.log"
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
  service | giveup | flow | idle | side) job "$ph" "$ph" ;;
  ipc) job ipc ipcphase ;;
  *) fail "lock: phase $ph" "no such phase" ;;
  esac
done
summary
