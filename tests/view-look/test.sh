#!/bin/sh
# The view-look suite: the Look panel (design "Look"), the wallpaper's and
# the display's sections, in the gallery's offscreen config, its worlds and
# scenarios (look.qml, cut into the gallery shell; GALLERY_HOLD: no walk;
# real keys and clicks, QtTest's):
#   sections   which sections show and which leads: both modules on (the
#              wallpaper the lead), a laptop's keyboard light, display off,
#              wallpaper off (the levels lead; with nothing to adjust, why),
#              both off (the panel off)
#   ticks      a keyboard light's few steps are ticks, its value the step
#   linked     the link lit on the linked rows; a linked row moves the
#              other linked ones by the same delta, an unlinked one moves
#              alone; its link button links it
#   screens    the screen Chip's Menu: All screens and the monitors, the
#              current one checked, the Chip lit; a pick sets the target
#   tab        Tab: the strip, the screen Chip, the levels; between the
#              sections and back with Shift+Tab
#   typing     a level's value typed (display, keyboard light with many
#              levels; none for steps); the field keeps the keys
#   peek       a click on the brightness peek opens the Look panel, the
#              keys on the levels (Right moves the brightness, not the
#              wallpaper), the peek's display's row first (from DP-2: DP-2's);
#              a keyboard light's peek on its level, unfocused (also when
#              Tab left it focused the last time)
#   lead       opened otherwise, the lead takes the keys (wallpaper off: the
#              levels)
#   pick       wallpaper.pick: "move" sets after the pause, "preview" shows
#              the selection and Enter keeps it, "enter" sets only on Enter
# Run by tests/run.sh (or alone: sh tests/view-look/test.sh).
# needs: gallery
T=$(cd "$(dirname "$0")/.." && pwd)
S=$T/view-look
. "$T/lib/env.sh" view-look
. "$T/lib/shell.sh"
. "$T/lib/report.sh"
trap cleanup EXIT
: > "$OUT/result.txt"

look() {
  CFG=$W/cfg-look
  cfgcopy "$CFG" "$S/look.qml" splice
  testlib "$CFG"
  edit "$CFG/shell.qml" "import qs.widgets
" "import qs.widgets
import qs.modules.display
import qs.modules.wallpaper
import qs.testlib
"
  newhome "$W/h-look"
  echo '{}' > "$H/config/myelin/settings.json"
  runqml "$CFG" "$OUT/look.log" 120 GALLERY_HOLD=1 FONTCONFIG_FILE="$CFG/fonts.conf"
  qmllog look "$OUT/look.log"
}

job look look
summary
