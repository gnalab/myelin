#!/bin/sh
# The view-find suite: the launcher and the clipboard (design "Find") in the
# gallery's offscreen config, its worlds and scenarios (find.qml, cut into
# the gallery shell; GALLERY_HOLD: no walk; real pointer moves and keys,
# QtTest's):
#   pointer    a pointer moving onto a row selects it (HoverSelect: the
#              first position after it came only counts as the start), and
#              the row's actions follow the selection (the launcher's ›,
#              the clipboard's Pin and ×); the clipboard keeps the entry's
#              key for a refresh
#   empty      the EmptyState wordings: no apps at all ("No apps found" and
#              why), no match, the clipboard's history off (and why)
#   escape     Esc follows island.escape: "clear" empties the field, then
#              closes; "close" closes at once; in an app's actions Esc goes
#              back to the results first
#   back       an app's actions: a quiet back button on the field's lead
#              column goes back; the action rows have no lead
#   divider    a Divider between the clipboard's Pinned and History (none
#              while searching or without pinned entries), and between the
#              launcher's calculation and its Apps
#   lead       every clipboard entry has a lead (plain text the text glyph),
#              so every title starts at one edge
#   open       the open image keeps its first line (thumbnail, text,
#              buttons), the preview under it from the text's edge with a
#              large picture's corners; also while the trash is armed
#   hide       launcher.hide leaves an app out by its id in any case; the
#              setting emptied lists it again
# Run by tests/run.sh (or alone: sh tests/view-find/test.sh).
# needs: gallery
T=$(cd "$(dirname "$0")/.." && pwd)
S=$T/view-find
. "$T/lib/env.sh" view-find
. "$T/lib/shell.sh"
. "$T/lib/report.sh"
trap cleanup EXIT
: > "$OUT/result.txt"

find_() {
  CFG=$W/cfg-find
  cfgcopy "$CFG" "$S/find.qml" splice
  testlib "$CFG"
  edit "$CFG/shell.qml" "import qs.widgets
" "import qs.widgets
import qs.testlib
"
  newhome "$W/h-find"
  mkdir -p "$H/state/myelin"
  cp "$CFG/gallery/launcher-usage.json" "$CFG/gallery/launcher-history.json" "$H/state/myelin/"
  echo '{}' > "$H/config/myelin/settings.json"
  runqml "$CFG" "$OUT/find.log" 120 GALLERY_HOLD=1 FONTCONFIG_FILE="$CFG/fonts.conf"
  qmllog find "$OUT/find.log"
}

job find find_
summary
