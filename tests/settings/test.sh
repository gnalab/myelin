#!/bin/sh
# The settings suite: services/Settings.qml, its keys and the key reference.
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
#   docs     the key reference's generator (nix/settings-check/docs.py):
#            what must fail, says why; what must pass
# Run by tests/run.sh (or alone: sh tests/settings/test.sh). Phases: $PHASES
# (default all).
T=$(cd "$(dirname "$0")/.." && pwd)
S=$T/settings
. "$T/lib/env.sh" settings
. "$T/lib/shell.sh"
. "$T/lib/report.sh"
# The warnings Settings gives are what this suite provokes: the cases assert
# them where they matter
ALLOW=' settings: '
trap cleanup EXIT
: > "$OUT/result.txt"
PHASES=${PHASES:-engine ipc stepper cases probe docs}

# The engine's cases, and the files each lays out in home $2
ENGINE="none first delete bad off usertrue sysoff fileonly unknown broken brokenstart notobject denied shadow later
  set back undo debounce own external loaded recheck atomic refuse brokenset offset resetunknown savefail mkdirfail quiet entries issues"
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
  none|first|set|undo|own|debounce) echo "-settings:" ;;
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
  "$PY" -B "$R/nix/modules/gen.py" "$SRC" > /dev/null || { fail "probe: gen.py" "the probe modules broke the module rules"; return; }
  CFG=$W/cfg-probe
  lightcopy "$CFG" "$SRC"
  # The probe modules' other files follow their manifests (a module
  # singleton the test imports), but not their bar parts (they import the
  # bar, which the light config has not; they exist for gen.py)
  for m in "$S"/probe/*/; do
    for f in "$m"*.qml; do
      case $f in *Part.qml) ;; *) cp "$f" "$CFG/modules/$(basename "$m")/" ;; esac
    done
  done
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

# docs: the generator over copies of the installed shell and README.md
docs() {
  D=$W/docs
  rm -rf "$D"; mkdir -p "$D"
  newhome "$W/h-docs"
  dcopy() { # <dir>: a fresh shell, README.md and generator (laid out as
    # the repo has it, nix/settings-check/, so a mutation of docs.py applies)
    rm -rf "$1"; mkdir -p "$1/nix"
    cp -r "$P/share/myelin" "$1/shell"; cp -r "$R/nix/settings-check" "$1/nix/"; cp "$R/README.md" "$1/README.md"
    chmod -R u+w "$1"
    mutate "$1/shell"
    mutate "$1"
  }
  gen() { # <dir> <args...>: (its quickshell in a shell slot)
    dd=$1; shift
    slot_take
    (inhome "$PY" -B "$dd/nix/settings-check/docs.py" --quickshell "$W/myelin" "$@") &
    gp=$!
    slot_give "$gp"
    wait "$gp"
  }
  # <name> <want text> <args...>: must fail, saying <want text>
  must_fail() {
    n=$1 w=$2 dd=$D/$1
    shift 2
    if gen "$dd" "$@" > "$OUT/docs-$n.log" 2>&1; then fail "docs: $n must fail" "it passed"
    elif grep -qF -- "$w" "$OUT/docs-$n.log"; then pass "docs: $n fails: $w"
    else fail "docs: $n fails saying: $w" "see $OUT/docs-$n.log"; fi
  }
  must_pass() {
    n=$1 dd=$D/$1
    shift
    if gen "$dd" "$@" > "$OUT/docs-$n.log" 2>&1; then pass "docs: $n passes"; else fail "docs: $n passes" "see $OUT/docs-$n.log"; fi
  }
  A() { echo "--shell $D/$1/shell --readme $D/$1/README.md"; }
  CS=registry/CoreSettings.qml

  dcopy "$D/baseline"
  must_pass baseline --check $(A baseline) --save-dump "$D/dump.json"
  # The dump: every key once, the defaults, the modules, no problems
  "$PY" -B - "$D/dump.json" "$P/share/myelin/modules" > "$OUT/docs-dump.log" 2>&1 <<'EOF' && pass "docs: the dump has every key once, the defaults, the modules" || fail "docs: the dump" "see $OUT/docs-dump.log"
import json, os, sys
d = json.load(open(sys.argv[1]))
keys = [k["key"] for k in d["entries"]]
assert len(keys) == len(set(keys)) and len(keys) > 140, len(keys)
assert d["problems"] == [], d["problems"]
assert d["modules"] == sorted(os.listdir(sys.argv[2])), d["modules"]
assert d["defaults"]["island"]["closeDelay"] == 3000
EOF
  # The reference marks advanced keys and says what a key needs (the words
  # as README.md wraps them, joined)
  "$PY" -B - "$D/baseline/README.md" > "$OUT/docs-marks.log" 2>&1 <<'EOF' && pass "docs: README marks advanced keys and writes what a key needs" || fail "docs: README's advanced marks and needs" "see $OUT/docs-marks.log"
import re, sys
t = re.sub(r"\s+", " ", open(sys.argv[1]).read())
for w in ["- `island.speed` (advanced): divides", "- `idle.lock`: seconds",
          "Needs `idle.lock` other than `0`; the settings page greys it until then.",
          "Needs `bluetooth.enable` on; the settings page greys it",
          'Needs `wallpaper.rotate` set to `"timed"`; the settings page greys it',
          "- `vpn.command.name` (advanced): the command source's title, beside other sources. "
          'Needs `vpn.sources` holding `"command"`; the settings page hides it until then.']:
    assert w in t, w
assert t.count("(advanced): ") == 24, t.count("(advanced): ")
assert t.count("the settings page greys it until then.") == 8, t.count("the settings page greys it until then.")
EOF
  ( BGJOBS=
    # In the Keys (a quickshell run each)
    dcopy "$D/doc-missing"; edit "$D/doc-missing/shell/$CS" '            label: "Main monitor"
            doc: "the monitor' '            label: "Main monitor"
            hint: "the monitor'
    must_fail doc-missing "key island.output has no doc" --check $(A doc-missing)
  ) & track "docs/doc-missing"
  ( BGJOBS=
    dcopy "$D/label-missing"; edit "$D/label-missing/shell/$CS" 'label: "Main monitor"' 'hint: "Main monitor"'
    must_fail label-missing "key island.output has no label" --check $(A label-missing)
  ) & track "docs/label-missing"
  ( BGJOBS=
    # A needs naming no key: the schema's problem (the settings check fails
    # on the same Settings.schema.problems)
    dcopy "$D/needs-unknown"; edit "$D/needs-unknown/shell/$CS" 'needs: ({ key: "idle.lock", not: 0 })' 'needs: ({ key: "idle.ghost", not: 0 })'
    must_fail needs-unknown "key idle.dim needs idle.ghost, which is no key" --check $(A needs-unknown)
  ) & track "docs/needs-unknown"
  ( BGJOBS=
    dcopy "$D/no-step"; edit "$D/no-step/shell/$CS" '            value: 3000
            step: 100' '            value: 3000'
    must_fail no-step "key island.closeDelay is a number without \`integer\` or \`step\`" --check $(A no-step)
  ) & track "docs/no-step"
  ( BGJOBS=
    dcopy "$D/doc-changed"; edit "$D/doc-changed/shell/$CS" 'doc: "lock before the system sleeps (see Lock)."' 'doc: "lock before the system sleeps."'
    must_fail doc-changed "is not what the Keys say" --check $(A doc-changed)
    # Write mode writes what the check wants
    gen "$D/doc-changed" $(A doc-changed) > "$OUT/docs-write.log" 2>&1
    must_pass doc-changed --check $(A doc-changed)
    expect "docs: write puts the new doc in README.md" \
      "$(grep -cF -- '- `lock.beforeSleep`: lock before the system sleeps.' "$D/doc-changed/README.md")" 1
  ) & track "docs/doc-changed"
  ( BGJOBS=
    dcopy "$D/default-changed"; edit "$D/default-changed/shell/$CS" '            value: 3000
            step: 100' '            value: 3001
            step: 100'
    must_fail default-changed '"closeDelay": 3001' --check $(A default-changed)
  ) & track "docs/default-changed"
  ( BGJOBS=
    # A module added: its keys go into the modules block, its derived
    # enable first, with no README text of its own; a key without a doc fails
    dcopy "$D/module"
    mkdir -p "$D/module/shell/modules/probe"
    cat > "$D/module/shell/modules/probe/Module.qml" <<'EOF'
import QtQuick
import qs.registry

ModuleSpec {
    name: "probe"
    settings: Key {
        key: "probe.interval"
        value: 30
        min: 5
        integer: true
        label: "Interval"
        doc: "seconds between two reads."
    }
}
EOF
    "$PY" -B "$R/nix/modules/gen.py" "$D/module/shell" > /dev/null
    must_fail module "is not what the Keys say" --check $(A module)
    gen "$D/module" $(A module) > "$OUT/docs-module-write.log" 2>&1
    must_pass module --check $(A module)
    for w in '#### probe' '- `probe.enable`: the probe module; `false` turns it off.' \
      '- `probe.interval`: seconds between two reads.' '"probe": { "enable": true, "interval": 30 }'; do
      expect "docs: module: README.md has $w" "$(grep -cF -- "$w" "$D/module/README.md" | sed 's/^[1-9][0-9]*$/yes/')" yes
    done
    edit "$D/module/shell/modules/probe/Module.qml" 'doc: "seconds between two reads."' 'hint: "x"'
    must_fail module "key probe.interval has no doc" --check $(A module)
  ) & track "docs/module"
  # In the README (each on the saved dump: no quickshell)
  rd() { # <name> <old> <new> <want>
    dcopy "$D/$1"; edit "$D/$1/README.md" "$2" "$3"
    must_fail "$1" "$4" --check --dump "$D/dump.json" --readme "$D/$1/README.md"
  }
  rd readme-edited '- `idle.dimOpacity`: how dark the dim gets (0 to 1).' '- `idle.dimOpacity`: how dark the dim gets.' "is not what the Keys say"
  rd readme-no-block '<!-- keys: idle -->' '<!-- idle -->' "the keys idle.* have no block"
  rd readme-twice '<!-- keys: idle -->' '<!-- keys: idle lock -->' "lock has a block already"
  rd readme-unknown '<!-- keys: idle -->' '<!-- keys: idle ghost -->' "no key starts with ghost"
  rd readme-no-defaults '<!-- keys: defaults -->' '<!-- defaults -->' "needs one <!-- keys: defaults --> block, not 0"
  rd readme-no-modules '<!-- keys: modules -->' '<!-- modules -->' "needs one <!-- keys: modules --> block, not 0"
  rd readme-nested '<!-- keys: idle -->
' '<!-- keys: idle -->
<!-- keys: lock -->
' "a block starts inside another"
  # In the generator
  gd() { # <name> <old> <new> <want>
    dcopy "$D/$1"; edit "$D/$1/nix/settings-check/docs.py" "$2" "$3"
    must_fail "$1" "$4" --check --dump "$D/dump.json" --readme "$D/$1/README.md"
  }
  gd gen-width 'WIDTH = 100' 'WIDTH = 90' "is not what the Keys say"
  gd gen-defaults 'def inline(v):
    if isinstance(v, dict):' 'def inline(v):
    if False:' "is not what the Keys say"
  # A key without a doc in the dump: named; and with that check gone the
  # README still differs
  "$PY" -B - "$D/dump.json" "$D/dump-nodoc.json" <<'EOF'
import json, sys
d = json.load(open(sys.argv[1]))
next(e for e in d["entries"] if e["key"] == "fonts.ui")["doc"] = ""
json.dump(d, open(sys.argv[2], "w"))
EOF
  dcopy "$D/dump-nodoc"
  must_fail dump-nodoc "key fonts.ui has no doc" --check --dump "$D/dump-nodoc.json" --readme "$D/dump-nodoc/README.md"
  dcopy "$D/gen-nodoc-off"; edit "$D/gen-nodoc-off/nix/settings-check/docs.py" '        if not doc:
            problems.append' '        if False:
            problems.append'
  must_fail gen-nodoc-off "is not what the Keys say" --check --dump "$D/dump-nodoc.json" --readme "$D/gen-nodoc-off/README.md"
  "$PY" -B - "$D/dump.json" "$D/dump-problem.json" <<'EOF'
import json, sys
d = json.load(open(sys.argv[1]))
d["problems"] = ["module x: key x.y has no default (value)"]
json.dump(d, open(sys.argv[2], "w"))
EOF
  dcopy "$D/dump-problems"
  must_fail dump-problems "the keys break the settings rules" --check --dump "$D/dump-problem.json" --readme "$D/dump-problems/README.md"
  bgwait
}

for ph in $PHASES; do
  case $ph in
  engine) job engine engine ;;
  ipc) job ipc ipcphase ;;
  stepper) job stepper stepper ;;
  cases) job cases cases ;;
  probe) job probe probe ;;
  docs) job docs docs ;;
  *) fail "settings: phase $ph" "no such phase" ;;
  esac
done
summary
