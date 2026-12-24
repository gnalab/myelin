#!/bin/sh
# The widgets suite: shell/widgets and shell/patterns pieces, each on its own in an installed-shell copy
# with pieces.qml as shell.qml (offscreen, QtTest's pointer events):
#   Label      a fit "value" never elides, even short of room
#   roles      Theme.textRoles: sizes from the type scale, the mono font only for code; one line is the
#              role's lineBox, the taller of both fonts' lines (a code line as tall as the one it stands in
#              for); wrapped lines wrapBox apart, an open row's title too
#   ItemRow    hover fill only with a click or actions; an open row keeps its first line; muted dims actions
#   Section    header Theme.headerHeight at the top, Theme.rowGap to the content; rows rowGap apart, parts groupGap
#   EmptyState fills a taller parent, its lines in the middle; two of its list's rows tall
#   Icon       (icon.qml) a missing name draws nothing and warns once; transparent or empty draws nothing
T=$(cd "$(dirname "$0")/.." && pwd)
export SUITE=widgets
. "$T/lib/suite.sh"

pieces() {
  CFG=$W/cfg-pieces
  shellcopy "$CFG"
  testlib "$CFG"
  cp "$S/pieces.qml" "$CFG/shell.qml"
  newhome "$W/h-pieces"
  runqml "$CFG" "$OUT/pieces.log" 60
  qmllog pieces "$OUT/pieces.log"
}

icon() {
  CFG=$W/cfg-icon
  shellcopy "$CFG"
  testlib "$CFG"
  cp "$S/icon.qml" "$CFG/shell.qml"
  newhome "$W/h-icon"
  L=$OUT/icon.log
  runqml "$CFG" "$L" 60
  # (ALLOW: read by qmllog, lib/report.sh)
  # shellcheck disable=SC2034
  (ALLOW='island: no icon "no-such-icon"' && qmllog icon "$L")
  expect "icon: a missing name warns once, as the island's" "$(grep -c 'island: no icon "no-such-icon" in shell/icons/' "$L")" 1
}

job pieces pieces
job icon icon
summary
