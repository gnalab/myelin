#!/bin/sh
# The frame suite: a panel's frame (island/PanelView) and its lists
# (patterns/ListBox) in the gallery's offscreen config, its worlds and
# scenarios (frame.qml, cut into the gallery shell; GALLERY_HOLD: no walk):
#   height     a panel is clamp(its natural height, Theme.panelMinHeight,
#              Theme.panelMaxHeight): a short world at the minimum (the
#              EmptyState fills the free room), a long one at the maximum
#              (atMax, the list at its room, cut through a row's middle)
#   share      the body's lists share the room its other parts leave: a
#              short one takes its rows, the others what it leaves, each
#              room the panel's level; a temporary Box changes no list's
#              height (the panel grows, then the body scrolls), a list at
#              its floor (two rows and a half of its own rows) with the
#              body scrolling too, each bar in its own place
#   reveal     the selected row stays in view: the list's own scroll, then
#              the body's while that scrolls too; the wheel over a list at
#              its end or too short to scroll scrolls the body
#   ghost      after a query moves the rows, the list draws one row per
#              value: no row left over another (launcher/query)
#   help       the key help, a page of every panel: the view's keys, then
#              the shared ones (Esc, Ctrl+Tab, F1); F1 shows it in place of
#              the body, any key closes it; sound, media, vpn, tray and
#              server take F1 and ? as they open; the help stays while a
#              panel closes and is closed when it opens again
#   shared     a shared panel joins its sections' keys under their titles;
#              Tab and Shift+Tab move between the sections' focus targets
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
