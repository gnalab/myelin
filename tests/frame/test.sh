#!/bin/sh
# The frame suite: a panel's frame (PanelView) and its lists (ListBox) in the gallery's offscreen config,
# frame.qml cut into the gallery shell (GALLERY_HOLD: no walk):
#   height     clamp(natural, Theme.panelMinHeight, Theme.panelMaxHeight); the minimum is power with its tiles
#              alone; a full panel is exactly the maximum, its list taking all of its room
#   share      lists share the room the body leaves, in whole pixels, the last that scrolls the remainder; a
#              temporary Box changes no list's height; a list at its floor (2.5 rows) with the body scrolling
#              too, each bar in its own place; a list of Boxes groupGap apart, its floor two items and half
#              the third
#   reveal     the selected row stays in view (list scroll, then body); the wheel past a list's end scrolls
#              the body
#   ghost      after a query moves the rows, no row left drawn over another
#   help       F1 key help in place of the body, any key closes it; stays while a panel closes, closed when
#              it opens again
#   shared     a shared panel joins its sections' keys; Tab and Shift+Tab move between sections
#   header     every header ends on one line, the body groupGap under it (60 at 1.15 under a one-row header),
#              no Divider above the first group; the footer's line at its top, groupGap under the body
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
