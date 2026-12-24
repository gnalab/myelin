#!/bin/sh
# The bar suite: the bar, the dock, the peeks and the tray in the gallery's offscreen config with its fake
# Tray (`calls`: what items and entries were asked), bar.qml cut into the gallery shell (GALLERY_HOLD: no walk):
#   zones    barGap between parts, a status divider in it, and both sides of the clock; narrower: the tray
#            folds first, then the clock elides; a part's hit area reaches hitMargin around it
#   caption  a caption's value keeps its width; the name gives way
#   pressed  a held dock icon has the press shade, only while held
#   dnd      the moon in the bell's place, the count kept
#   actions  long notification actions on their own line, primary first; short ones beside, primary last
#   wheel    a notch up ends a peek (half notches add up), a notch down doesn't
#   status   a status peek's label drops first
#   held     over fullscreen a critical notification peeks, a normal one waits (peek.fullscreen "quiet")
#   menu     a tray menu as the island's Menu: labels, separators, checks, submenu; a pick calls triggered
#            once and closes; disabled entries and Esc call nothing
#   names    a tray item's name and detail (TrayItems.js); tray.hide by id or title in any case
#   keyboard a tray menu opened by pointer has the keyboard while it shows; closed, it lets go
# needs: gallery
T=$(cd "$(dirname "$0")/.." && pwd)
export SUITE=view-bar
. "$T/lib/suite.sh"

bar() {
  CFG=$W/cfg-bar
  galleryqml "$CFG" "$S/bar.qml" qs.modules.notifications qs.modules.tray
  newhome "$W/h-bar"
  galleryrun bar "$CFG" "$OUT/bar.log" 180
}

job bar bar
summary
