#!/bin/sh
# The view-look suite: the Look panel (wallpaper and display sections) in the gallery's offscreen config,
# look.qml cut into the gallery shell (GALLERY_HOLD: no walk; real keys and clicks, QtTest's):
#   sections   which sections show and which leads, per module on/off
#   ticks      a keyboard light's few steps are ticks
#   linked     a linked row moves the other linked ones by the same delta, an unlinked one alone
#   screens    the screen Chip's Menu: All screens and the monitors, current checked; a pick sets the target
#   tab        Tab and Shift+Tab: strip, screen Chip, levels, between sections
#   typing     a typed level (display, keyboard light with many levels; none for steps)
#   peek       a brightness peek click opens Look with the keys on the levels, its display's row first;
#              a keyboard light's peek on its level, unfocused
#   lead       opened otherwise, the lead takes the keys
#   pick       wallpaper.pick: "move" sets after the pause, "preview" shows each move, Enter keeps it,
#              "enter" sets only on Enter
#   room       the frames size in the panel's room inside its padding
# needs: gallery
T=$(cd "$(dirname "$0")/.." && pwd)
export SUITE=view-look
. "$T/lib/suite.sh"

look() {
  CFG=$W/cfg-look
  galleryqml "$CFG" "$S/look.qml" qs.modules.display qs.modules.wallpaper
  newhome "$W/h-look"
  galleryrun look "$CFG" "$OUT/look.log" 120
}

job look look
summary
