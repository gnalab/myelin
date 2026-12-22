#!/bin/sh
# The listen suite: the sound and media panels (modules/sound/SoundView,
# modules/media/MediaView) in the gallery's offscreen config, its worlds and
# scenarios and its fake Audio and Media (their `calls`: what the view asked
# for), listen.qml cut into the gallery shell (GALLERY_HOLD: no walk):
#   apps      the apps' list takes the room under the volume (its level,
#             cut through a row's middle); the keys reach its last app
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
#   streams   an app's level is its loudest stream's, muted when all are
#             (Sinks.js, the real Audio's rules)
#   disc      the play button lights under the pointer, a click toggles
#             playing, the keyboard stays with the panel
#   seek      the pointer on the seek bar puts the time under it in the
#             elapsed time's place, in the accent
#   help      with the sound panel's key help open, m only closes it
# needs: gallery
T=$(cd "$(dirname "$0")/.." && pwd)
export SUITE=view-listen
. "$T/lib/suite.sh"

listen() {
  CFG=$W/cfg-listen
  galleryqml "$CFG" "$S/listen.qml" qs.modules.media qs.modules.sound
  newhome "$W/h-listen"
  galleryrun listen "$CFG" "$OUT/listen.log" 120
}

job listen listen
summary
