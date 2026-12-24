#!/bin/sh
# The controls suite: shell/ui/controls/ and ui/widgets/Track in a copy of the installed shell, real pointer and
# key events (QtTest):
#   pieces   controls.qml: NumberField typing (Enter, clamp, snap, focus loss; Esc keeps), Stepper, IconButton,
#            Chip, Segmented, Slider steps and wheel, Button, Field, Track, HoverFill
#   hold     hold.qml: a held Stepper repeats (Qt's: 300 ms, then every 100 ms, one more on release)
#   pressout press-out.qml: a press outside a typing NumberField ends the typing and still acts
T=$(cd "$(dirname "$0")/.." && pwd)
export SUITE=controls
. "$T/lib/suite.sh"
PHASES=${PHASES:-pieces hold pressout}

# qmltest <name> <qml> <timeout s>: the qml as shell.qml of an installed-shell copy, to its DONE
qmltest() {
  CFG=$W/cfg-$1
  shellcopy "$CFG"
  testlib "$CFG"
  cp "$S/$2" "$CFG/shell.qml"
  newhome "$W/h-$1"
  L=$OUT/$1.log
  runqml "$CFG" "$L" "$3"
  qmllog "$1" "$L"
}

for ph in $PHASES; do
  case $ph in
  pieces) job pieces qmltest pieces controls.qml 60 ;;
  hold) job hold qmltest hold hold.qml 60 ;;
  pressout) job pressout qmltest pressout press-out.qml 60 ;;
  *) fail "controls: phase $ph" "no such phase" ;;
  esac
done
summary
