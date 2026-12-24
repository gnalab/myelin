#!/bin/sh
# The patterns suite: shell/ui/patterns/ in a copy of the installed shell, driven through their methods
# (patterns.qml); also saves a Menu with its submenu open ($OUT/menu.png):
#   Menu       keys skip separators and disabled entries, submenus, a pick closes it all, scrolling; a
#              title entry is never current or picked
#   FoldRow    the fewest last items fold into "+n" (the kept one stays), `max`, a host's menu; the menu
#              closes when the row hides, unfolds or goes
#   Divider    groupGap, a hairline, groupGap
#   Box        its head at its top edge, a row's inset under the body, none at the sides; folded, the
#              head alone
#   ScrollBox  stops at its room; reveal() of an item or a y
#   Missing    Tools.missing() of a missing and a present command
#   FormField, Choice   submit, cancel, busy
#   PanelHeader   title and status, tabs in place; parts groupGap apart, a chip on the row inset, a control
#              line groupGap above the line; one line on the bottom pixel row; no part, no height
T=$(cd "$(dirname "$0")/.." && pwd)
export SUITE=patterns
. "$T/lib/suite.sh"

# PATH: sh, coreutils, a fake nmcli and the fake dconf (GnomeTheme's watch waits on its plan); no cava
BASE=$(dirname "$(command -v sh)"):$(dirname "$(command -v cat)")
mkdir -p "$W/bin" "$W/plans"
ln -sf "$FAKEBIN/nmcli" "$W/bin/nmcli"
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
