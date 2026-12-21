#!/bin/sh
# The services suite: the installed shell's Spectrum (cava) and GnomeTheme
# (dconf) over the fake tools (fakes/bin/fake as cava, dconf and fake, each
# run following its plan), one shell per scenario of scen.py, driven on a
# timeline by driver.qml; and lib/'s Job and Supervised on their own
# (unit.qml). Each shell's events (driver/unit "EV" lines, warnings, the
# fakes' starts) are compared with expected/<scenario> (compare.py: the same
# events, as often, each within 250 ms).
# needs: alone (the 250 ms tolerance holds only while no other shells start)
# Run by tests/run.sh (or alone: sh tests/services/test.sh). Scenarios:
# $PHASES (default all, and unit).
T=$(cd "$(dirname "$0")/.." && pwd)
S=$T/services
. "$T/lib/env.sh" services
. "$T/lib/shell.sh"
. "$T/lib/report.sh"
# (No log check of its own: compare.py counts every warning, the services'
# own ones expected, a QML error never)
trap cleanup EXIT
: > "$OUT/result.txt"
PHASES=${PHASES:-$("$PY" -B -c "import sys; sys.path.insert(0, '$S'); from scen import SCEN; print(' '.join(SCEN))") unit}
mkdir -p "$OUT/logs"

# svccfg <out> <svc|unit>: a config of the installed shell's lib/ and
#   svc:  driver.qml as shell.qml, services/Spectrum.qml, GnomeTheme.qml and
#         cava.conf, a stub Settings (theme.source from $THEME, writable)
#   unit: unit.qml as shell.qml
svccfg() {
  rm -rf "$1"
  mkdir -p "$1/services"
  cp -r "$P/share/myelin/lib" "$1/lib"
  if [ "$2" = svc ]; then
    cp "$S/driver.qml" "$1/shell.qml"
    for f in Spectrum.qml GnomeTheme.qml cava.conf; do cp "$P/share/myelin/services/$f" "$1/services/$f"; done
    printf '%s\n' 'pragma Singleton' '' 'import QtQuick' 'import Quickshell' '' 'Singleton {' \
      '    property var values: ({ theme: { source: Quickshell.env("THEME") || "x" } })' '}' > "$1/services/Settings.qml"
  else
    cp "$S/unit.qml" "$1/shell.qml"
  fi
  chmod -R u+w "$1"
  mutate "$1"
}
svccfg "$W/cfg-svc" svc
svccfg "$W/cfg-unit" unit

# scenario <name>: its shell to its end (the driver's "act end", the unit's
# quit) or its timeout, then its events compared
scenario() {
  n=$1 wd=$W/$1
  line=$("$PY" -B "$S/setup.py" "$wd" "$n") || exit 2
  IFS='|' read -r svc theme tl to << EOF
$line
EOF
  [ "$n" = unit ] && CFG=$W/cfg-unit || CFG=$W/cfg-svc
  newhome "$W/h-$n"
  L=$OUT/logs/$n.log
  # Only the scenario's fakes, sh and coreutils: a missing tool is missing
  QS_ARGS=--log-times DONE_RE='EV act end$' runqml "$CFG" "$L" "$to" \
    TEST_PATH="$wd/bin:$(dirname "$(command -v sh)"):$(dirname "$(command -v cat)")" \
    FAKEDIR="$wd/fake" FB="$wd/bin" SVC="$svc" THEME="$theme" TIMELINE="$tl"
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
