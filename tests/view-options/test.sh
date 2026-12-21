#!/bin/sh
# The options suite: the settings page's Key-driven parts
# (island/views/SettingsView and SettingsRow, Settings' needsMet, toShown
# and fromShown) in the gallery's offscreen config, its scenarios,
# options.qml cut into the gallery shell (GALLERY_HOLD: no walk):
#   advanced  a group's advanced keys under its Advanced row at its end,
#             closed (its count, a chevron), opened by Enter, Right or a
#             click (Enter closes it again, Right never), closed on each
#             opening of the group; a search finds advanced keys (in a group
#             and across all, Right opening the group with the row
#             selected); a changed advanced key counts on its group and on
#             the Advanced row
#   off       a module that is off shows only its switch, no search finds
#             its keys; vpn.command.* hidden until vpn.sources holds
#             "command"
#   needs     a key whose needs isn't met: greyed, the reason in place of
#             the key path, its control disabled, Ctrl+Right does nothing;
#             met, the same row as any other (no rebuild); a needs' own text
#   units     idle seconds shown, stepped and typed as minutes (max 1440),
#             fractions as percents, written back as the file holds them; a
#             value change keeps the row (a held stepper goes on); ms as is
# Run by tests/run.sh (or alone: sh tests/view-options/test.sh).
# needs: gallery
T=$(cd "$(dirname "$0")/.." && pwd)
S=$T/view-options
. "$T/lib/env.sh" view-options
. "$T/lib/shell.sh"
. "$T/lib/report.sh"
trap cleanup EXIT
: > "$OUT/result.txt"

options() {
  CFG=$W/cfg-options
  cfgcopy "$CFG" "$S/options.qml" splice
  testlib "$CFG"
  edit "$CFG/shell.qml" "import qs.widgets
" "import qs.widgets
import qs.testlib
"
  newhome "$W/h-options"
  echo '{}' > "$H/config/myelin/settings.json"
  runqml "$CFG" "$OUT/options.log" 120 GALLERY_HOLD=1 FONTCONFIG_FILE="$CFG/fonts.conf"
  qmllog options "$OUT/options.log"
}

job options options
summary
