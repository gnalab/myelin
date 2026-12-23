#!/bin/sh
# The options suite: the settings page's Key-driven parts (SettingsView, SettingsRow, Settings' needsMet,
# toShown, fromShown) in the gallery's offscreen config, options.qml cut into the gallery shell
# (GALLERY_HOLD: no walk):
#   advanced  the Advanced row: opened by Enter, Right or click (Enter closes, Right never), closed on each
#             group opening; search finds advanced keys; changed ones count on the group and the row
#   off       a module that is off shows only its switch; vpn.command.* hidden until vpn.sources has "command"
#   needs     unmet needs: greyed, reason in place of the path, control disabled; met: no rebuild
#   units     idle seconds as minutes (max 1440), fractions as percents, written back as stored; ms as is
# needs: gallery
T=$(cd "$(dirname "$0")/.." && pwd)
export SUITE=view-options
. "$T/lib/suite.sh"

options() {
  CFG=$W/cfg-options
  galleryqml "$CFG" "$S/options.qml"
  newhome "$W/h-options"
  galleryrun options "$CFG" "$OUT/options.log" 120
}

job options options
summary
