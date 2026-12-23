#!/bin/sh
# The frame suite: a panel's frame (PanelView) and its lists (ListBox) in the gallery's offscreen config,
# frame.qml cut into the gallery shell (GALLERY_HOLD: no walk):
#   height     clamp(natural, Theme.panelMinHeight, Theme.panelMaxHeight); at the max the list cuts mid-row
#   share      lists share the room the body leaves; a temporary Box changes no list's height; a list at its
#              floor (2.5 rows) with the body scrolling too, each bar in its own place
#   reveal     the selected row stays in view (list scroll, then body); the wheel past a list's end scrolls
#              the body
#   ghost      after a query moves the rows, no row left drawn over another
#   help       F1 key help in place of the body, any key closes it; stays while a panel closes, closed when
#              it opens again
#   shared     a shared panel joins its sections' keys; Tab and Shift+Tab move between sections
# needs: gallery
T=$(cd "$(dirname "$0")/.." && pwd)
export SUITE=frame
. "$T/lib/suite.sh"

frame() {
  CFG=$W/cfg-frame
  galleryqml "$CFG" "$S/frame.qml" qs.patterns qs.island.views
  edit "$CFG/shell.qml" "import QtQuick
" "import QtQuick
import QtQuick.Layouts
"
  newhome "$W/h-frame"
  mkdir -p "$H/state/myelin"
  cp "$CFG/gallery/launcher-usage.json" "$CFG/gallery/launcher-history.json" "$H/state/myelin/"
  galleryrun frame "$CFG" "$OUT/frame.log" 120
}

job frame frame
summary
