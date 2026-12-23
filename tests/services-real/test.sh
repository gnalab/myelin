#!/bin/sh
# Real services the view suites replace with gallery fixtures; each phase runs an offscreen copy of the
# installed shell with its own test as shell.qml:
#   mute        Notifications.muteApp/unmuteApp over the real Settings: overrides.json written, dropped
#               when equal to settings.json's, nothing written with settings.overrides false
#   brightness  Brightness over a fake sysfs backlight, fake brightnessctl and ddcutil (DDC monitor on DP-1):
#               lead() moves an unlinked display alone, a linked one moves every linked one; a key's change()
#               on the monitor's output leads with it and its peek names that output; the backlight's levels
#               span its floor..max, its curve flattened (max 100, e 4: one step up from raw 1 is raw 2, 5 %);
#               percent 0 and a drag to the start set the floor
#   account     Account as the test user via nss_wrapper: full name from getent, picture from ~/.face
#   calc        launcher Calculator over the package's qalc: answers, echo as no result, text never sent
#               to qalc, the "auto" gate
#   matugen     Matugen over the real matugen and theme/matugen.toml: a colour's and an image's scheme
#               parse with every role Theme maps; nothing of matugen's own in the home
#   export      ThemeExport over the real matugen, every theme.export.* on: each target's file rendered
#               (no `{{`), niri's include passes `niri validate`, foot's `foot --check-config`, Hyprland's
#               runs in Lua against a stub of hl.config; the others parse and hold the roles; kitty's and
#               Ghostty's hooks ran pkill (a fake) with their signal and name. Checkers: $XTOOLS
T=$(cd "$(dirname "$0")/.." && pwd)
export SUITE=services-real
. "$T/lib/suite.sh"
. "$T/fakes/sysfs.sh"
. "$T/fakes/nss.sh"
PHASES=${PHASES:-mute brightness calc account matugen export}

# realcopy <out> <qml>: installed shell offscreen, <qml> as shell.qml, the test lib
realcopy() {
  shellcopy "$1"
  cp "$S/$2" "$1/shell.qml"
  chmod u+w "$1/shell.qml"
  testlib "$1"
}

mute() {
  CFG=$W/cfg-mute
  realcopy "$CFG" mute.qml
  newhome "$W/h-mute"
  # Module off: no notification server (no bus here); the mute list still comes from Settings
  cat > "$H/config/myelin/settings.json" << 'EOF'
{ "notifications": { "enable": false, "muted": ["Bar"] } }
EOF
  runqml "$CFG" "$OUT/mute.log" 60 SETTINGS_FILE="$H/config/myelin/settings.json"
  qmllog mute "$OUT/mute.log"
}

brightness() {
  CFG=$W/cfg-brightness
  realcopy "$CFG" brightness.qml
  newhome "$W/h-brightness"
  sysfs_setup "$W/sys"
  D=$W/ddc
  rm -rf "$D"
  mkdir -p "$D"
  : > "$D/present"
  echo 40 > "$D/cur"
  # Linear levels (raw / max), as the DDC monitor's
  echo '{ "display": { "exponent": 1 } }' > "$H/config/myelin/settings.json"
  runqml "$CFG" "$OUT/brightness.log" 60 MYELIN_SYSFS="$W/sys" FAKE_DDC_DIR="$D"
  qmllog brightness "$OUT/brightness.log"
}

account() {
  CFG=$W/cfg-account
  realcopy "$CFG" account.qml
  newhome "$W/h-account"
  nss_setup "$W/nss-account"
  : > "$H/home/.face"
  # (NSS_ENV: assignments, split on purpose)
  # shellcheck disable=SC2086
  runqml "$CFG" "$OUT/account.log" 60 $NSS_ENV USER=tester
  qmllog account "$OUT/account.log"
}

calc() {
  CFG=$W/cfg-calc
  realcopy "$CFG" calc.qml
  newhome "$W/h-calc"
  runqml "$CFG" "$OUT/calc.log" 60
  qmllog calc "$OUT/calc.log"
}

matugen() {
  CFG=$W/cfg-matugen
  realcopy "$CFG" matugen.qml
  newhome "$W/h-matugen"
  echo '{ "theme": { "source": "custom", "accent": "#9141ac" } }' > "$H/config/myelin/settings.json"
  # A 32 x 32 PNG in two colours
  "$PY" -B - "$H/home/wall.png" << 'PNG'
import struct, sys, zlib
w = h = 32
rows = b"".join(b"\x00" + bytes(([30, 90, 160] if y < 20 else [200, 120, 40]) * w) for y in range(h))
chunk = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
ihdr = struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)
png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(rows)) + chunk(b"IEND", b"")
open(sys.argv[1], "wb").write(png)
PNG
  # The package's tools (its launcher's PATH) without the fakes: the real matugen
  tools=$(sed -n "s/^prefix PATH '\([^']*\)'\$/\1/p" "$P/bin/myelin")
  runqml "$CFG" "$OUT/matugen.log" 60 IMAGE="$H/home/wall.png" \
    TEST_PATH="$tools:$(dirname "$(command -v sh)"):$(dirname "$(command -v cat)")"
  qmllog matugen "$OUT/matugen.log"
  expect "matugen: nothing of its own in the home" "$(find "$H" -mindepth 1 -iname '*matugen*')" ""
}

export_() {
  CFG=$W/cfg-export
  realcopy "$CFG" export.qml
  newhome "$W/h-export"
  wd=$W/export
  rm -rf "$wd"
  mkdir -p "$wd/bin" "$wd/fake"
  ln -s "$FAKEBIN/fake" "$wd/bin/pkill"
  echo 'printf "%s\n" "$@" >> "$FAKEDIR/pkill.args"' > "$wd/fake/pkill.plan"
  "$PY" -B - "$H/config/myelin/settings.json" "$CFG/theme/export/Targets.js" << 'EOF'
import json, re, sys
out, targets = sys.argv[1:3]
ids = re.findall(r'^        id: "([^"]+)"', open(targets).read(), re.M)
json.dump({"theme": {"export": {i: True for i in ids}}}, open(out, "w"))
EOF
  tools=$(sed -n "s/^prefix PATH '\([^']*\)'\$/\1/p" "$P/bin/myelin")
  runqml "$CFG" "$OUT/export.log" 60 FAKEDIR="$wd/fake" \
    TEST_PATH="$wd/bin:$tools:$(dirname "$(command -v sh)"):$(dirname "$(command -v cat)")"
  qmllog export "$OUT/export.log"
  d=$H/state/myelin/theme
  expect "export: nothing of matugen's own in the home" "$(find "$H" -mindepth 1 -iname '*matugen*' ! -path "$d/matugen.toml")" ""
  # (matugen runs the templates in no fixed order)
  expect "export: kitty's and Ghostty's reloads" "$(paste -d ' ' - - - < "$wd/fake/pkill.args" 2> /dev/null | sort)" "-USR1 -x kitty|\.kitty-wrapped
-USR2 -x ghostty|\.ghostty-wrappe"
  xt=${XTOOLS:?set XTOOLS=<bin folders of niri, foot and lua> (run.sh does)}
  printf 'include optional=true "%s"\n' "$d/niri.kdl" > "$wd/config.kdl"
  expect "export: niri's include valid" "$(PATH=$xt niri validate -c "$wd/config.kdl" > "$wd/niri.txt" 2>&1 && echo ok || tail -n 5 "$wd/niri.txt")" ok
  printf 'include=%s\n' "$d/foot.ini" > "$wd/foot.ini"
  expect "export: foot's include valid" "$(HOME=$H/home PATH=$xt foot --check-config -c "$wd/foot.ini" > "$wd/foot.txt" 2>&1 && echo ok || tail -n 5 "$wd/foot.txt")" ok
  expect "export: Hyprland's file sets the border colours" "$(PATH=$xt lua -e '
hl = { config = function(t)
  local col = t.general.col
  for _, k in ipairs({ "active_border", "inactive_border" }) do
    assert(type(col[k]) == "string" and col[k]:match("^rgb%(%x%x%x%x%x%x%)$"), k)
  end
  calls = (calls or 0) + 1
end }' -e "dofile('$d/hyprland.lua'); assert(calls == 1, 'one hl.config')" 2>&1 && echo ok)" ok
  expect "export: every file rendered, parses, holds the roles" "$("$PY" -B "$S/export-check.py" "$d")" ""
}

for ph in $PHASES; do
  case $ph in
  mute | brightness | calc | account | matugen) job "$ph" "$ph" ;;
  export) job export export_ ;;
  *) fail "services-real: phase $ph" "no such phase" ;;
  esac
done
summary
