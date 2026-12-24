#!/bin/sh
# The system suite: the notifications, power and settings panels in the gallery's offscreen config,
# system.qml cut into the gallery shell (GALLERY_HOLD: no walk):
#   dnd       thirteen time steps: the ones that don't fit fold into "+n", which opens the island's menu
#   footer    Clear all with "n notifications", none while empty; entry actions fold into the menu
#   cards     the groups a ListBox of GroupBoxes, groupGap apart, scrolling in the body's room
#   reveal    the selected entry scrolls into view whole with its padding, Theme.scrollAhead rows past it
#   fold      muted apps' Section and a group's FoldHeader: hover lights, click opens; one-entry groups don't
#   muted     a muted app without a name shows its key in the code role
#   declared  settings.overrides false: Mute/Unmute greyed out, "Declared in settings.json"
#   changed   a settings group's changed count in the accent before its row count
#   copy      read-only notice row; the copy button puts the row as JSON on the clipboard
#   choice    choices too wide for half the row are a Chip; Enter opens their Menu, a pick sets the key
#   sections  a module without a panel takes its group, glyph and enable label from its first section
#   power     header: status line red below battery.low, glyph green while charging
# needs: gallery
T=$(cd "$(dirname "$0")/.." && pwd)
export SUITE=view-system
. "$T/lib/suite.sh"

system() {
  CFG=$W/cfg-system
  galleryqml "$CFG" "$S/system.qml" qs.modules.notifications
  newhome "$W/h-system"
  galleryrun system "$CFG" "$OUT/system.log" 120
}

job system system
summary
