#!/bin/sh
# The frame suite: a panel's frame (island/PanelView) and its lists
# (patterns/ListBox) in the gallery's offscreen config, its worlds and
# scenarios (frame.qml, cut into the gallery shell; GALLERY_HOLD: no walk):
#   height     a panel is clamp(its natural height, Theme.panelMinHeight,
#              Theme.panelMaxHeight): a short world at the minimum (the
#              EmptyState fills the free room), a long one at the maximum
#              (atMax, the list at its room, cut through a row's middle)
#   unfold     a list in a mixed body keeps its fold under the maximum; past
#              it the list unfolds (as tall as its rows, no scroll of its
#              own) and the body is the one scroll
#   reveal     the selected row stays in view: the list's own scroll, or the
#              body's when the list is unfolded
#   ghost      after a query moves the rows, the list draws one row per
#              value: no row left over another (launcher/query)
#   help       the key help, a page of every panel: the view's keys, then
#              the shared ones (Esc, Ctrl+Tab, F1); F1 shows it in place of
#              the body, any key closes it
#   shared     a shared panel joins its sections' keys under their titles;
#              Tab and Shift+Tab move between the sections' focus targets
# needs: gallery
T=$(cd "$(dirname "$0")/.." && pwd)
. "$T/lib/suite.sh" frame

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
