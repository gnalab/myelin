#!/bin/sh
# The bar suite: the bar, the dock, the peeks and the tray (island/views/
# BarView and its zones, island/DockItem, island/views/PeekView with the
# notifications module's NotificationPeek, modules/tray/TrayView, TrayItem
# and TrayMenu) in the gallery's offscreen config, its worlds and scenarios
# and its fake Tray (its `calls`: what the items and their menu entries were
# asked), bar.qml cut into the gallery shell (GALLERY_HOLD: no walk):
#   zones    bar/everything-max: the gap (barGroupGap) on both sides of the
#            clock, the bar within its limit; on a narrower output the tray
#            folds all the way first, then the clock elides, the gap stays
#            (the tray in the centre beside an elided clock too)
#   caption  a caption's value (a workspace's windows) as wide as it is;
#            the name, the workspace's own name included, gives way
#   pressed  a held dock icon has the press shade over its disc, only while
#            held
#   dnd      Do not disturb: the moon in the bell's place, the count kept
#   actions  a notification's long actions on a line of their own at the
#            text column, the primary first, the peek one line taller;
#            short ones beside the lines, the primary last
#   status   a status peek's label drops first (layout, output)
#   held     over a fullscreen window a critical notification may peek, a
#            normal one waits (peek.fullscreen "quiet"); without the window
#            it peeks
#   menu     a tray item's menu as the island's Menu at its row, its end on
#            the row's end: the entries' plain labels, separators, disabled,
#            checks on checkable entries only, a submenu; a MenuRow each; a
#            pick (in the submenu too) closes the island and calls the
#            entry's triggered once; disabled entries and Esc call nothing;
#            entries that come after another menu opened don't take its place
#   keyboard a tray icon's menu over the bar the pointer opened (not
#            pinned) has the keyboard while it shows and holds the island;
#            closed, it lets go
# Run by tests/run.sh (or alone: sh tests/view-bar/test.sh).
# needs: gallery
T=$(cd "$(dirname "$0")/.." && pwd)
S=$T/view-bar
. "$T/lib/env.sh" view-bar
. "$T/lib/shell.sh"
. "$T/lib/report.sh"
trap cleanup EXIT
: > "$OUT/result.txt"

bar() {
  CFG=$W/cfg-bar
  cfgcopy "$CFG" "$S/bar.qml" splice
  testlib "$CFG"
  edit "$CFG/shell.qml" "import qs.widgets
" "import qs.widgets
import qs.modules.notifications
import qs.modules.tray
import qs.testlib
"
  newhome "$W/h-bar"
  echo '{}' > "$H/config/myelin/settings.json"
  runqml "$CFG" "$OUT/bar.log" 180 GALLERY_HOLD=1 FONTCONFIG_FILE="$CFG/fonts.conf"
  qmllog bar "$OUT/bar.log"
}

job bar bar
summary
