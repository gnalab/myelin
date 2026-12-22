#!/bin/sh
# The settings suite: services/Settings.qml and its keys.
#   engine   one shell per case (engine.qml) in the settings check's light
#            config, each in a home with its files laid out first (user,
#            system, overrides.json): layers, the overrides file (read,
#            watched, written, refused), issues, entries; plus the lines its
#            log must or must not have
#   ipc      the `settings` IPC target over a running shell
#   stepper  the Stepper control (stepper.qml) in a copy of the shell
#   cases    every case of cases.json and every rule's own cases through
#            the engine (cases.qml), the result compared with golden.txt
#            (UPDATE=1: written to golden.txt instead)
#   probe    the engine with modules of every rule kind and modules that
#            break the key rules (probe/, probe.qml)
T=$(cd "$(dirname "$0")/.." && pwd)
export SUITE=settings
. "$T/lib/suite.sh"
# The warnings Settings gives are what this suite provokes: the cases assert
# them where they matter (ALLOW: read by lib/report.sh)
# shellcheck disable=SC2034
ALLOW=' settings: '
PHASES=${PHASES:-engine ipc stepper cases probe}

# listmodule <shell dir> <name>: the module listed first in the copy's
# modulelist/Modules.qml, as a module added by hand is
listmodule() {
  edit "$1/modulelist/Modules.qml" 'import qs.registry
' "import qs.registry
import qs.modules.$2 as M_$2
"
  edit "$1/modulelist/Modules.qml" 'all: [
' "all: [
        M_$2.Module {},
"
}

# The engine's cases, and the files each lays out in home $2
ENGINE="none first delete bad off usertrue sysoff fileonly unknown broken brokenstart notobject denied shadow later
  set remade back undo debounce own external loaded recheck atomic refuse brokenset offset resetunknown savefail mkdirfail quiet entries issues"
setup() {
  st=$2/state/myelin u=$2/config/myelin sy=$2/xdg/myelin
  case $1 in
  first) mkdir -p "$st"; printf '{"sound":{"step":10}}' > "$st/overrides.json" ;;
  delete) mkdir -p "$st"; printf '{"sound":{"step":7}}' > "$u/settings.json"
    printf '{"sound":{"step":10}}' > "$st/overrides.json" ;;
  bad) mkdir -p "$st"; printf '{"sound":{"max":120}}' > "$u/settings.json"
    printf '{"sound":{"max":300,"step":9}}' > "$st/overrides.json" ;;
  off) mkdir -p "$st"; printf '{"settings":{"overrides":false}}' > "$u/settings.json"
    printf '{"sound":{"step":10},"settings":{"overrides":true}}' > "$st/overrides.json" ;;
  usertrue) mkdir -p "$st"; printf '{"settings":{"overrides":true}}' > "$u/settings.json"
    printf '{"settings":{"overrides":false}}' > "$sy/settings.json"
    printf '{"sound":{"step":10}}' > "$st/overrides.json" ;;
  sysoff) mkdir -p "$st"; printf '{"settings":{"overrides":false}}' > "$sy/settings.json"
    printf '{"sound":{"step":10}}' > "$st/overrides.json" ;;
  fileonly) mkdir -p "$st"; printf '{"settings":{"enable":false,"overrides":false},"sound":{"step":8}}' > "$st/overrides.json" ;;
  unknown|resetunknown) mkdir -p "$st"; printf '{"ghost":{"x":1},"sound":{"step":8}}' > "$st/overrides.json" ;;
  broken) mkdir -p "$st"; printf '{"sound":{"step":11}}' > "$st/overrides.json" ;;
  recheck) mkdir -p "$st"; printf '{"sound":{"step":21}}' > "$st/overrides.json" ;;
  brokenstart|brokenset) mkdir -p "$st"; printf '{"sound":' > "$st/overrides.json" ;;
  notobject) mkdir -p "$st"; printf '[1]' > "$st/overrides.json" ;;
  shadow) mkdir -p "$st"; printf '{"sound":{"max":120}}' > "$u/settings.json"
    printf '{"sound":{"step":15}}' > "$sy/settings.json"
    printf '{"sound":{"step":20,"max":130,"mic":false}}' > "$st/overrides.json" ;;
  refuse|atomic) mkdir -p "$st"; printf '{"sound":{"step":8}}' > "$st/overrides.json" ;;
  offset) mkdir -p "$st"; printf '{"settings":{"overrides":false}}' > "$u/settings.json"
    printf '{"sound":{"step":10,"max":120}}' > "$st/overrides.json" ;;
  # A dangling link: the write fails (root writes any file, so no mode would)
  savefail) mkdir -p "$st"; ln -s /nonexistent/myelin-tests/overrides.json "$st/overrides.json" ;;
  # A file where the state folder goes: it can't be made
  mkdirfail) : > "$2/state/myelin" ;;
  quiet) printf '{"sound":{"max":300}}' > "$u/settings.json" ;;
  issues) mkdir -p "$st"; printf '{"sound":{"max":300,"step":7},"bar":{"left":["clock","ghost","ghost2"]}}' > "$u/settings.json"
    printf '{"sound":{"step":"x","mic":"y"}}' > "$sy/settings.json"
    printf '{"sound":{"step":8,"mic":3}}' > "$st/overrides.json" ;;
  ipc) mkdir -p "$st"; printf '{"sound":{"max":120}}' > "$u/settings.json"
    printf '{"sound":{"step":8}}' > "$st/overrides.json" ;;
  esac
}
# What case $1's log (home $2) must hold once (+) or must not hold (-),
# its asserts aside
want() {
  ov=$2/state/myelin/overrides.json
  case $1 in
  bad) echo "+settings: sound.max should be at most 150, not 300; using the settings files or the default (in $ov)" ;;
  off) echo "+settings: settings.overrides is false (in $2/config/myelin/settings.json); ignoring $ov" ;;
  sysoff) echo "+settings: settings.overrides is false (in $2/xdg/myelin/settings.json); ignoring $ov" ;;
  fileonly) echo "+settings: settings.enable is read from the settings files only; ignored (in $ov)"
    echo "+settings: settings.overrides is read from the settings files only; ignored (in $ov)" ;;
  unknown) echo "+settings: unknown key ghost, ignored (in $ov)" ;;
  broken|brokenstart) echo "+settings: $ov is not valid JSON" ;;
  notobject) echo "+settings: $ov should hold an object, not array" ;;
  shadow) echo "+settings: $ov sets sound.step, sound.max, which win over the settings files" ;;
  none|first|later|set|remade|undo|own|debounce) echo "-settings:" ;;
  quiet) echo "+settings: sound.max should be at most 150, not 300; using the default (in $2/config/myelin/settings.json)" ;;
  savefail) echo "+settings: can't write $ov: " ;;
  esac
}
loglines() { # <name> <log> <home>: the want() lines of case <name>
  want "$1" "$3" | while IFS= read -r w; do
    t=${w#?}
    case $w in
    +*) n=$(grep -cF -- "$t" "$2"); expect "engine/$1: the log has once: $t" "$n" 1 ;;
    -*) hit=$(grep -vE 'qml: (PASS|FAIL|DONE)' "$2" | grep -F -- "$t" | head -n 1)
      expect "engine/$1: the log lacks: $t" "$hit" "" ;;
    esac
  done
}

engine() {
  CFG=$W/cfg-engine
  lightcopy "$CFG"
  testlib "$CFG"
  cp "$S/engine.qml" "$CFG/shell.qml"
  cp "$S/noevent.py" "$CFG/"
  for c in $ENGINE; do
    # (BGJOBS: read by track, lib/report.sh)
    # shellcheck disable=SC2034
    ( BGJOBS=
      newhome "$W/h-$c"
      setup "$c" "$H"
      L=$OUT/engine-$c.log
      runqml "$CFG" "$L" 30 CASE="$c"
      qmllog "engine/$c" "$L"
      loglines "$c" "$L" "$H"
    ) & track "engine/$c"
  done
  bgwait
}

ipcphase() {
  CFG=$W/cfg-ipc
  lightcopy "$CFG"
  testlib "$CFG"
  cp "$S/engine.qml" "$CFG/shell.qml"
  newhome "$W/h-ipc"
  setup ipc "$H"
  L=$OUT/ipc.log
  launch "$CFG" "$L" CASE=ipc
  wait_ready >> "$OUT/result.txt" || { stop; return; }
  TAB=$(printf '\t')
  q() { # <name> <want> <args...>
    n=$1 w=$2
    shift 2
    g=$(ipc call settings "$@")
    case $n in *"first line"*) g=$(printf '%s\n' "$g" | head -n 1) ;; esac
    expect "ipc: $n" "$g" "$w"
  }
  q "get override" "8${TAB}override" get sound.step
  q "get user" "120${TAB}user" get sound.max
  q "get default" "true${TAB}default" get sound.mic
  q "get unknown" "unknown key ghost" get ghost
  q "set" "" set sound.step 12
  q "get after set" "12${TAB}override" get sound.step
  q "set missing arg (refused by quickshell, first line)" "Too few arguments provided (2 required but 1 were provided.)" set sound.step
  q "set text as is" "" set clock.time H:mm
  q "set list" "dock.sections is a list: edit it in the settings file" set dock.sections x
  q "set fileOnly" "settings.enable is read from the settings files only" set settings.enable false
  q "set unknown" "unknown key ghost.x" set ghost.x 1
  q "set range" "sound.max should be at most 150, not 300" set sound.max 300
  q "changes" "sound.step${TAB}12
clock.time${TAB}\"H:mm\"" changes
  q "reset" "" reset sound.step
  q "get after reset" "5${TAB}default" get sound.step
  q "resetAll" "" resetAll
  q "changes empty" "" changes
  q "reload" "" reload
  # The empty overrides written (the debounce, then the write)
  i=0
  until [ "$(cat "$H/state/myelin/overrides.json" 2> /dev/null)" = "{}" ] || [ "$i" -ge 50 ]; do
    i=$((i + 1)); sleep 0.1
  done
  expect "ipc: file {}" "$(cat "$H/state/myelin/overrides.json")" "{}"
  stop
  qmllog ipc "$L" nodone
}

stepper() {
  CFG=$W/cfg-stepper
  shellcopy "$CFG"
  testlib "$CFG"
  cp "$S/stepper.qml" "$CFG/shell.qml"
  newhome "$W/h-stepper"
  L=$OUT/stepper.log
  runqml "$CFG" "$L" 30
  qmllog stepper "$L"
}

cases() {
  CFG=$W/cfg-cases
  lightcopy "$CFG"
  testlib "$CFG"
  cp "$S/cases.qml" "$CFG/shell.qml"
  newhome "$W/h-cases"
  L=$OUT/cases.log
  runqml "$CFG" "$L" 60 CASES="$S/cases.json"
  qmllog cases "$L"
  if [ "${UPDATE:-}" = 1 ]; then
    "$PY" -B "$S/golden.py" "$L" "$H" "$S/golden.txt"
    pass "cases: golden.txt written"
  elif [ ! -f "$S/golden.txt" ]; then
    fail "cases: golden.txt" "missing: tests/run.sh --update settings"
  else
    "$PY" -B "$S/golden.py" "$L" "$H" "$OUT/golden.txt" "$S/golden.txt" >> "$OUT/result.txt" 2> "$OUT/golden.err" ||
      fail "cases: golden.py" "$(tail -n 1 "$OUT/golden.err")"
  fi
}

probe() {
  SRC=$W/probe-src
  pkgcopy "$SRC"
  cp -r "$S/probe/." "$SRC/modules/"
  for m in probe_off probe_dup probe_core probe; do listmodule "$SRC" "$m"; done
  CFG=$W/cfg-probe
  lightcopy "$CFG" "$SRC"
  # The probe modules' other files follow their manifests (a module
  # singleton the test imports)
  for m in "$S"/probe/*/; do cp "$m"*.qml "$CFG/modules/$(basename "$m")/"; done
  testlib "$CFG"
  cp "$S/probe.qml" "$CFG/shell.qml"
  newhome "$W/h-probe"
  L=$OUT/probe.log
  runqml "$CFG" "$L" 30
  qmllog probe "$L"
  # The module problems once at the start, the ids
  for w in \
    'settings: module probe: key other.x is outside its prefixes' \
    'settings: module probe_core: lock belongs to the core settings' \
    "settings: module probe_dup: probe is module probe's too" \
    'settings: probe.interval should be at least 5, not 2; using the default' \
    'settings: unknown key island.states, ignored' \
    'settings: unknown name "ghost" in probe.views, left out'; do
    expect "probe: the log has: $w" "$(grep -cF -- "$w" "$L" | sed 's/^[1-9][0-9]*$/yes/')" yes
  done
  expect "probe: a module problem warned once" "$(grep -c 'module probe: key other.x' "$L")" 1
  expect "probe: ghost warned once in load-ids" \
    "$(sed -n '/STEP load-ids/,/STEP load-states/p' "$L" | grep -c 'unknown name "ghost" in probe.views')" 1
}

for ph in $PHASES; do
  case $ph in
  engine) job engine engine ;;
  ipc) job ipc ipcphase ;;
  stepper) job stepper stepper ;;
  cases) job cases cases ;;
  probe) job probe probe ;;
  *) fail "settings: phase $ph" "no such phase" ;;
  esac
done
summary
