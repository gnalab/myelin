#!/bin/sh
# The system suite: the notifications, power and settings panels
# (modules/notifications/NotificationsView and its parts,
# island/views/SettingsView and SettingsRow) in the gallery's offscreen
# config, its worlds and scenarios, system.qml cut into the gallery shell
# (GALLERY_HOLD: no walk):
#   dnd       notifications/dnd-steps-many with thirteen steps: the time
#             buttons that don't fit fold into "+n" (its Menu the rest), the
#             minus stays, ∞ is no step and stays inside the panel; +n
#             opens the island's menu
#   footer    Clear all in the footer with "n notifications"; none while the
#             history is empty; the entries' actions fold into the island's
#             menu
#   muted     a muted app without a name shows its key in the code role, a
#             named one in the body font
#   declared  settings.overrides false: Mute and Unmute greyed out, the
#             muted section's status and Mute's name say "Declared in
#             settings.json"; with overrides Mute works
#   changed   the settings root: a group's changed count in the accent
#             before its count of rows
#   copy      read-only: the notice row "Declared in settings.json",
#             "read-only" (also with settings.overrides false); the selected
#             row's copy button puts the row as JSON on the clipboard
#   choice    choices too wide for half the row are a Chip (two short ones
#             a Segmented); Enter opens their Menu with the value checked, a
#             pick sets the key; island.output's chip opens the monitors
#             with "Largest monitor"
#   sections  a module without a panel takes its group's title, glyph and
#             place from its first titled section, and its <name>.enable
#             label from it (Settings.build)
#   power     the header: below battery.low the status line red, while
#             charging the glyph green, on battery above it neither
# Run by tests/run.sh (or alone: sh tests/view-system/test.sh).
# needs: gallery
T=$(cd "$(dirname "$0")/.." && pwd)
S=$T/view-system
. "$T/lib/env.sh" view-system
. "$T/lib/shell.sh"
. "$T/lib/report.sh"
trap cleanup EXIT
: > "$OUT/result.txt"

system() {
  CFG=$W/cfg-system
  cfgcopy "$CFG" "$S/system.qml" splice
  testlib "$CFG"
  edit "$CFG/shell.qml" "import qs.widgets
" "import qs.widgets
import qs.modules.notifications
import qs.testlib
"
  newhome "$W/h-system"
  echo '{}' > "$H/config/myelin/settings.json"
  runqml "$CFG" "$OUT/system.log" 120 GALLERY_HOLD=1 FONTCONFIG_FILE="$CFG/fonts.conf"
  qmllog system "$OUT/system.log"
}

job system system
summary
