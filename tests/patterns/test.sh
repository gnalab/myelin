#!/bin/sh
# The patterns suite: the shared patterns (shell/patterns/) in a copy of the
# installed shell, driven through their methods (patterns.qml):
#   Menu       opens on its checked entry; Up and Down move, skipping
#              separators and disabled entries, and stop at the ends; Right
#              and Enter open a submenu beside it, Left and Esc close one
#              level; a pick triggers the entry and closes it all, a
#              disabled entry or a separator can't be picked; past its
#              maximum it scrolls, the current row in view; a title entry
#              (at the inset, shorter than a row) is never current or
#              picked; a row's dot shows before its detail
#   FoldRow    at 300 px the fewest last items fold into "+n" (the kept one
#              stays, after it), it all fits; "+n" opens a Menu of them; wide
#              enough, nothing folds; `max` folds the last past it (the kept
#              one stays); +n has a dot for a folded one with a dot; with a
#              menu host +n opens the host's menu (lit while it shows, a pick
#              comes out of the row, a second press closes it); its menu
#              closes when the row hides, when nothing is folded any more
#              and when the row goes (another's menu stays)
#   Divider    sectionLabelGap, a hairline, sectionLabelGap
#   Box        the box's padding above and below, none at the sides; a
#              header of groupHeaderHeight; folded, the header alone
#   ScrollBox  stops at its room; reveal() of an item, of a y, with room
#              past it for a move key; the bar in its lane
#   Missing    Tools.missing() of a missing command and of one that is there
#              (PATH: a fake nmcli, no cava), and the Missing it feeds
#   FormField, Choice   through their form: submit, cancel, busy
#   PanelHeader   title and status, at least a row high; tabs in their place
# It also saves a picture of a Menu with its submenu open ($OUT/menu.png).
# Run by tests/run.sh (or alone: sh tests/patterns/test.sh).
T=$(cd "$(dirname "$0")/.." && pwd)
S=$T/patterns
. "$T/lib/env.sh" patterns
. "$T/lib/shell.sh"
. "$T/lib/report.sh"
trap cleanup EXIT
: > "$OUT/result.txt"

# PATH: sh and coreutils, a fake nmcli (Tools finds it) and the fake dconf
# (GnomeTheme's watch waits on its plan); no cava
BASE=$(dirname "$(command -v sh)"):$(dirname "$(command -v cat)")
mkdir -p "$W/bin" "$W/plans"
printf '#!/bin/sh\nexit 0\n' > "$W/bin/nmcli"
chmod +x "$W/bin/nmcli"
ln -sf "$FAKEBIN/dconf" "$W/bin/dconf"
echo 'exec sleep 600' > "$W/plans/dconf-watch.plan"

patterns() {
  CFG=$W/cfg-patterns
  shellcopy "$CFG"
  testlib "$CFG"
  cp "$S/patterns.qml" "$CFG/shell.qml"
  newhome "$W/h-patterns"
  rm -f "$OUT/menu.png"
  runqml "$CFG" "$OUT/patterns.log" 60 TEST_PATH="$W/bin:$BASE" FAKEDIR="$W/plans" SHOT="$OUT/menu.png"
  qmllog patterns "$OUT/patterns.log"
  if [ -s "$OUT/menu.png" ]; then pass "patterns: the menu's picture"; else fail "patterns: the menu's picture" "no $OUT/menu.png"; fi
}

job patterns patterns
summary
