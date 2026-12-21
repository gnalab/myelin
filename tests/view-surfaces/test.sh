#!/bin/sh
# The view-surfaces suite: the lock screen and the idle dim (design "Lock2")
# in the gallery's offscreen config, its worlds and scenarios (surfaces.qml,
# cut into the gallery shell; GALLERY_HOLD: no walk):
#   sizes    L, the lock's unit, is the screen's height / 60: the field is
#            2.5 L tall and 22 L wide at 1080 and at 1440; island.scale 0.8
#            and 1.5 don't reach it; the column's middle stands 3 L above
#            the screen's, the line under the field counted with one line
#   line     the line under the field keeps its room: as tall empty as with
#            a message, the field where it was with a message, while
#            checking and with a long message (it wraps, growing downward,
#            at most one and a half fields wide); "Checking", no dots
#   caps     Caps Lock said once: the field's glyph, the line empty (a
#            wrong password still says so there)
#   ring     no ring: no ring item on the lock screen, no lock.input key
#   hole     the idle dim's hole while the countdown peeks is the island's
#            own outline (its rounded corners, its fillets at the edge),
#            where the island is
# Run by tests/run.sh (or alone: sh tests/view-surfaces/test.sh).
# needs: gallery
T=$(cd "$(dirname "$0")/.." && pwd)
S=$T/view-surfaces
. "$T/lib/env.sh" view-surfaces
. "$T/lib/shell.sh"
. "$T/lib/report.sh"
trap cleanup EXIT
: > "$OUT/result.txt"

surfaces() {
  CFG=$W/cfg-surfaces
  cfgcopy "$CFG" "$S/surfaces.qml" splice
  testlib "$CFG"
  edit "$CFG/shell.qml" "import qs.widgets
" "import qs.widgets
import qs.testlib
"
  newhome "$W/h-surfaces"
  echo '{}' > "$H/config/myelin/settings.json"
  runqml "$CFG" "$OUT/surfaces.log" 120 GALLERY_HOLD=1 FONTCONFIG_FILE="$CFG/fonts.conf"
  qmllog surfaces "$OUT/surfaces.log"
  # No ring left in the shell: no file, no type, no gallery step
  expect "ring: no lock/Ring.qml" "$(ls "$CFG/lock/Ring.qml" 2> /dev/null | wc -l)" 0
  expect "ring: no Ring in the lock's files" "$(cat "$CFG"/lock/*.qml | grep -c 'Ring {\|lockRing')" 0
}

job surfaces surfaces
summary
