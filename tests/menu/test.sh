#!/bin/sh
# The menu suite: the island's menu (MenuLayer, IslandState.openMenu) in the real shell, offscreen (menu.qml
# cut into its shell.qml: test-only anchors, QtQuick.Test keys and clicks):
#   place    under its anchor, above near the bottom, moved (not cut) at the right; Theme.panelMaxHeight max,
#            then it scrolls; a submenu beside its row, moved whole to fit
#   input    IslandState.menuRect holds menu and submenu; keyboard taken and given back; Ctrl+Tab doesn't
#            reach the island; a click off the menu closes only the menu; a state change closes it
#   keys     Esc closes one level, never the island; a pick calls onPick once
#   hold     menuShown holds a pinned panel past island.closeDelay
#   rebuilt  a MenuLayer that goes closes the menu
T=$(cd "$(dirname "$0")/.." && pwd)
export SUITE=menu
. "$T/lib/suite.sh"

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
import qs.ui.patterns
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
