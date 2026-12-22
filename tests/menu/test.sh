#!/bin/sh
# The menu suite: the island's menu (island/MenuLayer, IslandState.openMenu)
# in the real shell, offscreen (menu.qml, cut into its shell.qml: test-only
# anchors on the island's surface, QtQuick.Test keys and clicks):
#   place    the menu's start on its anchor's start, under it; above it near
#            the surface's bottom; never past the surface's right side
#            (moved, not cut);
#            Theme.panelMaxHeight tall at most, then its rows scroll; a
#            submenu beside its row, on the left at the right edge, moved
#            up, whole, where it would run past the surface's bottom
#   input    IslandState.menuRect (the mask's and the click catcher's rect)
#            holds the menu and its submenu; the menu has the keyboard and
#            gives it back; keys it doesn't take don't reach the island
#            (Ctrl+Tab); a click on the island off the menu closes only the
#            menu (nothing under it gets the press); a change of state
#            closes it
#   keys     Esc closes one level (the submenu, then the menu, never the
#            island); a pick (Enter, in a submenu too) calls onPick once
#   hold     menuShown holds a pinned panel past island.closeDelay; closed,
#            the panel closes on its own again
#   rebuilt  a MenuLayer that goes (the island rebuilt for a new output)
#            closes the menu: menuShown off, no spec
# Run by tests/run.sh (or alone: sh tests/menu/test.sh).
T=$(cd "$(dirname "$0")/.." && pwd)
S=$T/menu
. "$T/lib/env.sh" menu
. "$T/lib/shell.sh"
. "$T/lib/report.sh"
trap cleanup EXIT
: > "$OUT/result.txt"

menu() {
  CFG=$W/cfg-menu
  shellcopy "$CFG"
  testlib "$CFG"
  "$PY" -B - "$CFG/shell.qml" "$S/menu.qml" << 'EOF' || exit 2
import sys
p, test = sys.argv[1:3]
s = open(p).read()
i = s.rstrip().rfind("}")
open(p, "w").write(s[:i] + open(test).read() + "\n}\n")
EOF
  edit "$CFG/shell.qml" "import QtQuick
" "import QtQuick
import QtQuick.Templates as T
import QtTest
"
  edit "$CFG/shell.qml" "import qs.services
" "import qs.services
import qs.patterns
import qs.testlib
import qs.theme
"
  newhome "$W/h-menu"
  # A short close delay (the hold), no hover opening
  echo '{ "island": { "closeDelay": 400, "hover": { "open": false } } }' > "$H/config/myelin/settings.json"
  runqml "$CFG" "$OUT/menu.log" 90
  qmllog menu "$OUT/menu.log"
}

job menu menu
summary
