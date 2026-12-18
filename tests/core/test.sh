#!/bin/sh
# The core suite.
#   tools    the start-up tool check (services/Tools.qml) in an offscreen
#            copy of the installed shell with tools.qml as shell.qml, its
#            PATH coreutils, sh, the package's tools minus cava and systemd,
#            and a fake nmcli; then the whole shell with the package's tools
#            minus cava: exactly one "tools:" warning, naming cava and the
#            synth; and with all of them: no warning for any
#   lib      lib/ (Format, Markup, Log) against the outputs of the functions
#            it took over (lib.qml over cases.js and expected.js), and
#            Log.warnOnce's lines: each tag and key's first, once, in order
# Run by tests/run.sh (or alone: sh tests/core/test.sh). Phases: $PHASES
# (default all).
T=$(cd "$(dirname "$0")/.." && pwd)
S=$T/core
. "$T/lib/env.sh" core
. "$T/lib/shell.sh"
. "$T/lib/report.sh"
trap cleanup EXIT
: > "$OUT/result.txt"
PHASES=${PHASES:-tools nocava full lib}

# The package's tools (the launcher's PATH list), and that list without
# cava (and without systemd's, which the package doesn't bring)
TOOLS=$(sed -n "s/^prefix PATH '\([^']*\)'\$/\1/p" "$P/bin/myelin")
[ -n "$TOOLS" ] || { fail "core: the launcher's tools" "no prefix PATH line in $P/bin/myelin"; summary; exit 1; }
NOCAVA=$(echo "$TOOLS" | tr ':' '\n' | grep -v -- '-cava-' | tr '\n' ':')
BASE=$(dirname "$(command -v sh)"):$(dirname "$(command -v cat)")

tools() {
  CFG=$W/cfg-tools
  shellcopy "$CFG"
  chmod -R u+w "$CFG"
  testlib "$CFG"
  imports=$(ls "$CFG/modules" | sed 's/^/import qs.modules./')
  "$PY" -B - "$S/tools.qml" "$CFG/shell.qml" "$imports" << 'EOF'
import sys
src, out, imports = sys.argv[1:4]
s = open(src).read()
assert s.count("//MODULEIMPORTS//") == 1
open(out, "w").write(s.replace("//MODULEIMPORTS//", imports))
EOF
  # nmcli: there (Network reads only that it is)
  mkdir -p "$W/nmcli"
  printf '#!/bin/sh\nexit 0\n' > "$W/nmcli/nmcli"
  chmod +x "$W/nmcli/nmcli"
  newhome "$W/h-tools"
  runqml "$CFG" "$OUT/tools.log" 30 TEST_PATH="$NOCAVA$BASE:$W/nmcli"
  qmllog tools "$OUT/tools.log"
}

# whole <name> <PATH>: the whole shell until its tool check has warned (or
# 3 s after it answers: no warning comes)
whole() {
  CFG=$W/cfg-$1
  shellcopy "$CFG"
  newhome "$W/h-$1"
  launch "$CFG" "$OUT/$1.log" TEST_PATH="$2"
  wait_ready >> "$OUT/result.txt" || { stop; return 1; }
  # The look-up runs once at start (a Process per tool): its warnings come
  # within a moment
  poll 3 grep -q 'tools:' "$LOG"
  sleep 1
  stop
}

nocava() {
  whole nocava "$NOCAVA$BASE" || return
  n=$(grep 'tools:' "$LOG" | grep -c cava)
  s=$(grep 'tools:' "$LOG" | grep cava | grep -c synth)
  expect "tools: without cava, one warning names it" "$n" 1
  expect "tools: without cava, the warning names the synth" "$s" 1
  (ALLOW='tools: ' && problems nocava "$LOG")
}

full() {
  whole full "$TOOLS:$BASE" || return
  expect "tools: with the package's tools, no warning for one of them" \
    "$(grep 'tools:' "$LOG" | grep -cE 'cava|qalc|cliphist|wl-copy|wl-paste|wtype|timeout|env|sleep|grep|ddcutil|dconf')" 0
  (ALLOW='tools: ' && problems full "$LOG")
}

lib() {
  CFG=$W/cfg-lib
  rm -rf "$CFG"
  mkdir -p "$CFG"
  cp -r "$P/share/myelin/lib" "$CFG/lib"
  cp "$S/lib.qml" "$CFG/shell.qml"
  cp "$S/cases.js" "$S/expected.js" "$CFG/"
  chmod -R u+w "$CFG"
  mutate "$CFG"
  testlib "$CFG"
  newhome "$W/h-lib"
  runqml "$CFG" "$OUT/lib.log" 30
  qmllog lib "$OUT/lib.log"
  # Log.warnOnce: exactly these warnings, in this order (tag-prefixed)
  expect "lib: warnOnce: each tag and key's first warning, once, in order" \
    "$(sed -n 's/.*WARN.*qml[^:]*: \(.*: w[0-9].*\)/\1/p' "$OUT/lib.log" | tr '\n' '|')" \
    "brightness: w1|wallpaper: w2|brightness: w3|a-b: w4|a: w5|__proto__: w6|t: w7|constructor: w8|"
}

for ph in $PHASES; do
  case $ph in
  tools | nocava | full | lib) job "$ph" "$ph" ;;
  *) fail "core: phase $ph" "no such phase" ;;
  esac
done
summary
