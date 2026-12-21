#!/bin/sh
# The core suite.
#   tools    the start-up tool check (services/Tools.qml) in an offscreen
#            copy of the installed shell with tools.qml as shell.qml, its
#            PATH coreutils, sh, the package's tools minus cava and systemd,
#            and a fake nmcli; then the whole shell with the package's tools
#            (packaging/deps.json's, the fake dconf first) minus cava: of
#            them only cava warned about, naming the synth; and with all of
#            them: no warning for any
#   lib      lib/ (Format, Markup, Log) against the outputs of the functions
#            it took over (lib.qml over cases.js and expected.js), and
#            Log.warnOnce's lines: each tag and key's first, once, in order
#   sections the repo's gen.py over the installed shell: valid as it is, and
#            with the probe modules of sections/ laid in, it refuses a
#            section for an unknown panel, for one that is not shared and
#            two of the same order, the problems exactly those of
#            sections/expected.txt
# Run by tests/run.sh (or alone: sh tests/core/test.sh). Phases: $PHASES
# (default all).
T=$(cd "$(dirname "$0")/.." && pwd)
S=$T/core
. "$T/lib/env.sh" core
. "$T/lib/shell.sh"
. "$T/lib/report.sh"
trap cleanup EXIT
: > "$OUT/result.txt"
PHASES=${PHASES:-tools nocava full lib sections}

# The package's tools (the launcher's PATH list), and that list without
# cava (and without systemd's, which the package doesn't bring)
TOOLS=$(sed -n "s/^prefix PATH '\([^']*\)'\$/\1/p" "$P/bin/myelin")
[ -n "$TOOLS" ] || { fail "core: the launcher's tools" "no prefix PATH line in $P/bin/myelin"; summary; exit 1; }
NOCAVA=$(echo "$TOOLS" | tr ':' '\n' | grep -v -- '-cava-' | tr '\n' ':')
BASE=$(dirname "$(command -v sh)"):$(dirname "$(command -v cat)")
# The entries of packaging/deps.json whose commands come with the package and
# are checked at start (kind tool, source package, check not false): the
# names the start-up check's warnings end with ("(optional, <id>)")
PKGTOOLS=$("$PY" -B -c '
import json, sys
deps = json.load(open(sys.argv[1]))["deps"]
print(" ".join(d["id"] for d in deps if d.get("kind") == "tool" and d.get("source") == "package" and d.get("check") is not False))
' "$R/packaging/deps.json")
# The fake dconf before the package's: GnomeTheme runs `dconf watch`, which
# would wait on the user's D-Bus (fakes/bin/fake: reads answer nothing, the
# watch waits)
mkdir -p "$W/dconf" "$W/dconf-plans"
ln -sf "$FAKEBIN/dconf" "$W/dconf/dconf"
echo 'exec sleep 600' > "$W/dconf-plans/dconf-watch.plan"
TOOLS=$W/dconf:$TOOLS
NOCAVA=$W/dconf:$NOCAVA
[ -n "$PKGTOOLS" ] || fail "core: the package's tools" "none in packaging/deps.json"
# warned <log>: the entries the start-up check warned about, one per line
warned() { sed -n 's/.*tools: .* not found on PATH ([a-z]*, \([^)]*\)).*/\1/p' "$1" | sort; }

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
  runqml "$CFG" "$OUT/tools.log" 30 TEST_PATH="$NOCAVA$BASE:$W/nmcli" FAKEDIR="$W/dconf-plans"
  qmllog tools "$OUT/tools.log"
}

# whole <name> <PATH>: the whole shell until its tool check has warned (or
# 3 s after it answers: no warning comes)
whole() {
  CFG=$W/cfg-$1
  shellcopy "$CFG"
  newhome "$W/h-$1"
  launch "$CFG" "$OUT/$1.log" TEST_PATH="$2" FAKEDIR="$W/dconf-plans"
  wait_ready >> "$OUT/result.txt" || { stop; return 1; }
  # The look-up runs once at start (a Process per tool): its warnings come
  # within a moment
  poll 3 grep -q 'tools:' "$LOG"
  sleep 1
  stop
}

nocava() {
  whole nocava "$NOCAVA$BASE" || return
  expect "tools: without cava, of the package's tools only cava is warned about" \
    "$(warned "$LOG" | grep -xF "$(echo "$PKGTOOLS" | tr ' ' '\n')" | tr '\n' ' ')" "cava "
  expect "tools: without cava, the warning names the synth" "$(grep 'tools: cava not found' "$LOG" | grep -c synth)" 1
  (ALLOW='tools: ' && problems nocava "$LOG")
}

full() {
  whole full "$TOOLS:$BASE" || return
  expect "tools: with the package's tools, no warning for one of them ($PKGTOOLS)" \
    "$(warned "$LOG" | grep -xF "$(echo "$PKGTOOLS" | tr ' ' '\n')" | tr '\n' ' ')" ""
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

sections() {
  GENR=$W/gen
  rm -rf "$GENR"
  mkdir -p "$GENR/nix" "$GENR/packaging"
  cp -r "$R/nix/modules" "$GENR/nix/modules"
  cp "$R/packaging/deps.json" "$GENR/packaging/deps.json"
  chmod -R u+w "$GENR"
  mutate "$GENR"
  CFG=$W/cfg-sections
  pkgcopy "$CFG"
  gen() { "$PY" -B "$GENR/nix/modules/gen.py" --valid --deps "$GENR/packaging/deps.json" "$CFG" 2>&1; }
  expect "sections: the installed shell is valid" "$(gen; echo "exit $?")" "exit 0"
  for d in "$S"/sections/*/; do cp -r "$d" "$CFG/modules/"; done
  chmod -R u+w "$CFG/modules"
  expect "sections: gen.py's problems with the probe sections" "$(gen | sort)" "$(sort "$S/sections/expected.txt")"
}

for ph in $PHASES; do
  case $ph in
  tools | nocava | full | lib | sections) job "$ph" "$ph" ;;
  *) fail "core: phase $ph" "no such phase" ;;
  esac
done
summary
