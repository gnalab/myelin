#!/bin/sh
# The view-find suite: the launcher and the clipboard in the gallery's offscreen config, find.qml cut into
# the gallery shell (GALLERY_HOLD: no walk; real pointer moves and keys, QtTest's):
#   pointer    moving onto a row selects it (the first position only counts as the start); actions follow
#   empty      the EmptyState wordings: no apps, no match, clipboard history off
#   escape     Esc follows island.escape ("clear" empties then closes, "close" closes); actions go back first
#   back       an app's actions: the back button on the field's lead column
#   divider    a Divider between Pinned and History, and between a calculation and Apps
#   lead       every clipboard entry has a lead
#   open       a pointer pick selects without opening or scrolling; key or click opens; the open image
#              keeps its first line, the preview under it
#   hide       launcher.hide leaves an app out by id in any case
# needs: gallery
T=$(cd "$(dirname "$0")/.." && pwd)
export SUITE=view-find
. "$T/lib/suite.sh"

find_() {
  CFG=$W/cfg-find
  galleryqml "$CFG" "$S/find.qml"
  newhome "$W/h-find"
  mkdir -p "$H/state/myelin"
  cp "$CFG/gallery/launcher-usage.json" "$CFG/gallery/launcher-history.json" "$H/state/myelin/"
  galleryrun find "$CFG" "$OUT/find.log" 120
}

job find find_
summary
