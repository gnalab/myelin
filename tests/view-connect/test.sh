#!/bin/sh
# The Connect views' suite (network, vpn, server):
#   view     in the gallery's offscreen config, its scenarios (view.qml,
#            cut into the gallery shell; GALLERY_HOLD: no walk): an action
#            row (Other network) opens its Box under the list, the list
#            keeps its room; a box opening (Other network, an 802.1X row's,
#            Pair new device) moves no row above it and changes no list's
#            height, at the panel's maximum the header stays and the body
#            scrolls the rest, showing the box from its head; networks or
#            devices found while a box shows move nothing above it; a row
#            cut at the list's end opens its box with its head shown; with the
#            list and the body both scrolling, each bar has its place; a source's
#            missing tool shows as Missing (its line, what it costs); the
#            read-only rows (services, the wired row, the kill switch, a
#            pairing request) don't light under the pointer; a VPN password
#            box keeps the other lists' heights, its focused field scrolls
#            into the list's view
#   service  the services under the fake nmcli (one VPN profile), in an
#            offscreen copy of the installed shell with service.qml as
#            shell.qml: one attempt at a time (a second join clears the
#            first's error), Cancel runs `connection down` (a join's
#            profile, a network's, a VPN profile's, with no failure after
#            it), a missing status command as Missing's text; the key typed
#            for the joins in no log, argv or file of the shell's; nmcli's
#            stderr in no log line
# needs: gallery
T=$(cd "$(dirname "$0")/.." && pwd)
export SUITE=view-connect
. "$T/lib/suite.sh"
. "$T/lib/secrets.sh"

view() {
  CFG=$W/cfg-view
  # The gallery's config has its fixtures in place of the services
  # (modules/network/Network.qml): a mutation of a service (connect-svc-*)
  # is the service phase's alone
  m=${MUT:-}
  case $m in connect-svc-*) MUT= ;; esac
  galleryqml "$CFG" "$S/view.qml" qs.patterns
  MUT=$m
  newhome "$W/h-view"
  mkdir -p "$H/state/myelin"
  cp "$CFG/gallery/launcher-usage.json" "$CFG/gallery/launcher-history.json" "$H/state/myelin/"
  galleryrun view-connect "$CFG" "$OUT/view.log" 120
}

SECRET=hunter2-wifi-key-7731

service() {
  CFG=$W/cfg-service
  shellcopy "$CFG"
  chmod -R u+w "$CFG"
  testlib "$CFG"
  cp "$S/service.qml" "$CFG/shell.qml"
  # nmcli: the fake's one VPN profile, Office (u-office), not active; the
  # status command isn't there
  F=$W/fake-service
  rm -rf "$F"
  mkdir -p "$F"
  echo "Office:u-office:vpn:no::" > "$F/nm.profiles"
  newhome "$W/h-service"
  cat > "$H/config/myelin/settings.json" << 'EOF'
{ "vpn": { "enable": true, "sources": ["nm", "command"], "command": { "status": ["myvpn-status"] } } }
EOF
  runqml "$CFG" "$OUT/service.log" 90 TEST_PATH="$TPATH" FAKE="$F" SECRET="$SECRET"
  qmllog "view-connect service" "$OUT/service.log"
  secret_check "view-connect service: the key" "$SECRET" "$OUT/service.log" "$F/calls.log" "$H/state" "$H/cache" "$H/config"
  # nmcli's stderr never reaches the log (the fake's lines are marked)
  expect "view-connect service: the fake nmcli wrote to stderr" "$([ -s "$F/stderr.log" ] && echo yes)" yes
  expect "view-connect service: no nmcli stderr line in the log" "$(grep -c 'fake nmcli stderr' "$OUT/service.log")" 0
}

job view view
job service service
summary
