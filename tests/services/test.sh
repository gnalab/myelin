#!/bin/sh
# Services suite: Spectrum (cava) and GnomeTheme (dconf) over fakes/bin/fake, one shell per scen.py
# scenario driven on a timeline by driver.qml; lib/'s Job and Supervised alone (unit.qml). Each shell's
# events are compared with expected/<scenario> (compare.py: same events, as often, each within 250 ms).
# needs: alone (the 250 ms tolerance holds only while no other shells start)
# PHASES: scenario names and unit (default all).
T=$(cd "$(dirname "$0")/.." && pwd)
export SUITE=services
. "$T/lib/suite.sh"
# (No log check of its own: compare.py counts every warning; a QML error is never expected)
PHASES=${PHASES:-$("$PY" -B -c "import sys; sys.path.insert(0, '$S'); from scen import SCEN; print(' '.join(SCEN))") unit}
mkdir -p "$OUT/logs"

# svccfg <out> <svc|unit>: the installed lib/ plus, for svc, driver.qml as shell.qml, Spectrum, GnomeTheme,
# Tools (GnomeTheme asks it for dconf) and cava.conf; for unit, unit.qml as shell.qml
svccfg() {
  rm -rf "$1"
  mkdir -p "$1/services" "$1/theme"
  cp -r "$P/share/myelin/lib" "$1/lib"
  if [ "$2" = svc ]; then
    cp "$S/driver.qml" "$1/shell.qml"
    for f in Spectrum.qml Tools.qml cava.conf; do cp "$P/share/myelin/services/$f" "$1/services/$f"; done
    cp "$P/share/myelin/theme/GnomeTheme.qml" "$1/theme/"
  else
    cp "$S/unit.qml" "$1/shell.qml"
  fi
  chmod -R u+w "$1"
  mutate "$1"
}
svccfg "$W/cfg-svc" svc
svccfg "$W/cfg-unit" unit

# scenario <name>: its shell to its end ("act end" or quit) or timeout, then its events compared
scenario() {
  n=$1 wd=$W/$1
  line=$("$PY" -B "$S/prepare.py" "$wd" "$n") || exit 2
  IFS='|' read -r svc tl to << EOF
$line
EOF
  [ "$n" = unit ] && CFG=$W/cfg-unit || CFG=$W/cfg-svc
  newhome "$W/h-$n"
  L=$OUT/logs/$n.log
  # Only the scenario's fakes, sh and coreutils: a missing tool is missing
  QS_ARGS=--log-times DONE_RE='EV act end$' runqml "$CFG" "$L" "$to" \
    TEST_PATH="$wd/bin:$(dirname "$(command -v sh)"):$(dirname "$(command -v cat)")" \
    FAKEDIR="$wd/fake" FB="$wd/bin" SVC="$svc" TIMELINE="$tl"
  cp "$wd/fake/fake.log" "$OUT/logs/$n.fake" 2> /dev/null || : > "$OUT/logs/$n.fake"
  if [ -n "${UPDATE:-}" ]; then
    "$PY" -B "$S/compare.py" "$OUT/logs" "$n" --write && pass "services: $n: expected/$n written"
  else
    "$PY" -B "$S/compare.py" "$OUT/logs" "$n" >> "$OUT/result.txt" 2> "$OUT/compare-$n.err" ||
      fail "services: $n: compare.py" "$(tail -n 1 "$OUT/compare-$n.err")"
  fi
}

for n in $PHASES; do job "$n" scenario "$n"; done
summary
