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
# Run by tests/run.sh (or alone: sh tests/frame/test.sh).
# needs: gallery
T=$(cd "$(dirname "$0")/.." && pwd)
S=$T/frame
. "$T/lib/env.sh" frame
. "$T/lib/shell.sh"
. "$T/lib/report.sh"
trap cleanup EXIT
: > "$OUT/result.txt"

frame() {
  CFG=$W/cfg-frame
  cfgcopy "$CFG" "$S/frame.qml" splice
  testlib "$CFG"
  edit "$CFG/shell.qml" "import QtQuick
" "import QtQuick
import QtQuick.Layouts
"
  edit "$CFG/shell.qml" "import qs.widgets
" "import qs.widgets
import qs.patterns
import qs.testlib
"
  newhome "$W/h-frame"
  mkdir -p "$H/state/myelin"
  cp "$CFG/gallery/launcher-usage.json" "$CFG/gallery/launcher-history.json" "$H/state/myelin/"
  echo '{}' > "$H/config/myelin/settings.json"
  runqml "$CFG" "$OUT/frame.log" 120 GALLERY_HOLD=1 FONTCONFIG_FILE="$CFG/fonts.conf"
  qmllog frame "$OUT/frame.log"
}

job frame frame
summary
