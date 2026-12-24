#!/bin/sh
# The Connect views' suite (network, vpn, server):
#   view     gallery offscreen config, view.qml cut into the gallery shell (GALLERY_HOLD: no walk): a box
#            opening moves no row above it and changes no list's height; at the panel's maximum the body
#            scrolls; Missing tools; read-only rows don't light; a VPN password field scrolls into view;
#            an empty list as tall as two of its rows (No devices, two networks, two devices); a row's box
#            in its row's place, every height exact with thirty networks, what is typed kept while the box
#            is scrolled out and back, its delegate gone or its network vanished; a pairing request for a
#            device found as an open box in that device's row's place
#   service  the services under the fake nmcli, service.qml as shell.qml of an installed-shell copy: one
#            attempt at a time, Cancel runs `connection down`; the typed key in no log, argv or file;
#            nmcli's stderr in no log line
# needs: gallery
T=$(cd "$(dirname "$0")/.." && pwd)
export SUITE=view-connect
. "$T/lib/suite.sh"
. "$T/lib/secrets.sh"

view() {
  CFG=$W/cfg-view
  # The gallery config has fixtures in place of the services: connect-svc-* mutations are the service phase's
  m=${MUT:-}
  case $m in connect-svc-*) MUT= ;; esac
  galleryqml "$CFG" "$S/view.qml" qs.ui.patterns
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
  # nmcli: the fake's one VPN profile, Office (u-office), not active; no status command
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
