#!/bin/sh
# The widgets suite: the shared pieces of shell/widgets and shell/patterns,
# each made on its own in a copy of the installed shell with pieces.qml as
# shell.qml (offscreen, QtTest's pointer events for hover):
#   Label      fit "value" never elides, and a layout short of room still
#              gives it its whole width (a "name" beside it gives way)
#   ItemRow    hover fill only with a click or actions; an open row keeps
#              its first line (lead, title, detail, buttons) where it was,
#              the wrapped title and the media under it; a muted row dims
#              its actions
#   Section    the header Theme.headerHeight tall at the top (no gap above),
#              Theme.sectionGapBelow to the content; the status line in its
#              statusTone
#   EmptyState fills a taller parent's room, its lines in the middle
#   Icon       (icon.qml) a known name draws; a missing one draws nothing
#              and warns once ("island: "); a transparent colour or an
#              empty name draws nothing
# Run by tests/run.sh (or alone: sh tests/widgets/test.sh).
T=$(cd "$(dirname "$0")/.." && pwd)
S=$T/widgets
. "$T/lib/env.sh" widgets
. "$T/lib/shell.sh"
. "$T/lib/report.sh"
trap cleanup EXIT
: > "$OUT/result.txt"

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
  (ALLOW='island: no icon "no-such-icon"' && qmllog icon "$L")
  expect "icon: a missing name warns once, as the island's" "$(grep -c 'island: no icon "no-such-icon" in shell/icons/' "$L")" 1
}

job pieces pieces
job icon icon
summary
