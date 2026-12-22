#!/bin/sh
# The listen suite: the sound and media panels (modules/sound/SoundView,
# modules/media/MediaView) in the gallery's offscreen config, its worlds and
# scenarios and its fake Audio and Media (their `calls`: what the view asked
# for), listen.qml cut into the gallery shell (GALLERY_HOLD: no walk):
#   typing    a level's value takes typing: 35 sets the volume to 0.35,
#             past the top the top, an app's level too
#   outputs   the output chip opens the outputs as the island's Menu under
#             it, the one in use checked, the chip lit while it shows; a
#             pick sets the default output
#   hide      sound.hide leaves outputs out by node name or shown name in
#             any case; the one in use stays
#   playon    a right click on an app's row opens Play on as a Menu at the
#             click, "Play on" its first line, the app's output checked; a
#             pick moves the app's stream there
#   rows      an app's row never lights under the pointer
#   switch    a menu closes when the island switches to another panel
#   chips     media/chips-long: the last chips fold into +2 by width, clear
#             of the transport; media/more: media.players chips and the rest
#             in "+n", whose Menu shows them with their state; a pick
#             selects that player
#   seek      the pointer on the seek bar puts the time under it in the
#             elapsed time's place, in the accent
# Run by tests/run.sh (or alone: sh tests/view-listen/test.sh).
# needs: gallery
T=$(cd "$(dirname "$0")/.." && pwd)
S=$T/view-listen
. "$T/lib/env.sh" view-listen
. "$T/lib/shell.sh"
. "$T/lib/report.sh"
trap cleanup EXIT
: > "$OUT/result.txt"

listen() {
  CFG=$W/cfg-listen
  cfgcopy "$CFG" "$S/listen.qml" splice
  testlib "$CFG"
  edit "$CFG/shell.qml" "import qs.widgets
" "import qs.widgets
import qs.modules.media
import qs.modules.sound
import qs.testlib
"
  newhome "$W/h-listen"
  echo '{}' > "$H/config/myelin/settings.json"
  runqml "$CFG" "$OUT/listen.log" 120 GALLERY_HOLD=1 FONTCONFIG_FILE="$CFG/fonts.conf"
  qmllog listen "$OUT/listen.log"
}

job listen listen
summary
