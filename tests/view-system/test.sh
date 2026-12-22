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
#   reveal    the selected entry scrolls into view with its card's padding
#             under it, a move with Theme.scrollAhead tall rows past it, the
#             first entry with the list at its top
#   fold      the muted apps' folding Section and a notification group's
#             header (FoldHeader): the pointer lights it (a group's shows Mute
#             and Clear), a click opens it, the chevron follows; a group of
#             one entry doesn't open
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
