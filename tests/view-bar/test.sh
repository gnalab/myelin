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
#   wheel    a notch up on a peek ends it (half notches add up; natural
#            scrolling: the fingers up), a notch down doesn't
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
#   names    a tray item's name and detail (TrayItems.js, the real Tray's
#            rules); tray.hide by id or title in any case
#   keyboard a tray icon's menu over the bar the pointer opened (not
#            pinned) has the keyboard while it shows and holds the island;
#            closed, it lets go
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
