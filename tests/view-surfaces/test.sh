#!/bin/sh
# The view-surfaces suite: the lock screen and the idle dim in the gallery's offscreen config, surfaces.qml
# cut into the gallery shell (GALLERY_HOLD: no walk):
#   sizes    L (lock unit) = screen height / 84 x lock.scale: field 2.5 L x 22 L at 1080 and 1440 and at
#            lock.scale 1.4, island.scale doesn't reach it; the column's middle 3 L above the screen's
#   line     the line under the field keeps its room empty, with a message, checking; long ones wrap down
#   caps     Caps Lock: the field's glyph, the line empty
#   ring     no ring item, no lock.input key
#   keys     at rest the first key (Space, Enter) types nothing, once prompted a key types
#   hole     the idle dim's hole during the countdown peek is the island's own outline
# needs: gallery
T=$(cd "$(dirname "$0")/.." && pwd)
export SUITE=view-surfaces
. "$T/lib/suite.sh"

surfaces() {
  CFG=$W/cfg-surfaces
  galleryqml "$CFG" "$S/surfaces.qml"
  newhome "$W/h-surfaces"
  galleryrun surfaces "$CFG" "$OUT/surfaces.log" 120
  expect "ring: no lock/Ring.qml" "$(ls "$CFG/lock/Ring.qml" 2> /dev/null | wc -l)" 0
  expect "ring: no Ring in the lock's files" "$(cat "$CFG"/lock/*.qml | grep -c 'Ring {\|lockRing')" 0
}

job surfaces surfaces
summary
