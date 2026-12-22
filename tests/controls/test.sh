#!/bin/sh
# The controls suite: the shared controls (shell/controls/, widgets/Track) in
# a copy of the installed shell, real pointer and key events (QtTest).
#   pieces   controls.qml: NumberField's typing (Enter takes it, clamped and
#            snapped, focus loss too; Esc and no number leave it), the Stepper's
#            typing and keys, IconButton quiet at rest, Chip at the control
#            height with its chevron and menu, Segmented, Slider steps and
#            wheel (natural scrolling too), Button and Field forms, Track a
#            pill, HoverFill's levels
#   hold     hold.qml: a held Stepper button's repeat, its steps and their
#            times (Qt's: 300 ms, then every 100 ms, one more on release)
#   pressout press-out.qml: a press outside a typing NumberField (slider
#            drag, button, empty spot) ends the typing and still acts
T=$(cd "$(dirname "$0")/.." && pwd)
export SUITE=controls
. "$T/lib/suite.sh"
PHASES=${PHASES:-pieces hold pressout}

# qmltest <name> <qml> <timeout s>: the qml as shell.qml of a copy of the
# installed shell, to its DONE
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
