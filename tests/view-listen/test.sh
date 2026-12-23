#!/bin/sh
# The listen suite: the sound and media panels in the gallery's offscreen config with its fake Audio and
# Media (`calls`: what the view asked), listen.qml cut into the gallery shell (GALLERY_HOLD: no walk):
#   apps      the apps' list takes the room under the volume; the keys reach its last app
#   typing    a typed level: 35 sets 0.35, past the top the top, an app's level too
#   outputs   the output chip opens the outputs as a Menu, the one in use checked; a pick sets the default
#   hide      sound.hide leaves outputs out by node or shown name in any case; the one in use stays
#   playon    a right click on an app's row opens Play on; a pick moves the app's stream
#   rows      an app's row never lights under the pointer
#   switch    a menu closes when the island switches panel
#   chips     media chips fold into +n by width, clear of the transport; a pick selects that player
#   streams   an app's level is its loudest stream's, muted when all are (Sinks.js)
#   disc      the play button lights under the pointer, a click toggles, the keyboard stays with the panel
#   seek      the pointer on the seek bar shows its time in the elapsed time's place, in the accent
#   live      LIVE only while a track without a length plays (not idle, paused or untitled)
#   room      "No output" hidden while the panel was closed leaves no room when it opens again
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
