#!/bin/sh
# The real services the view suites replace with the gallery's fixtures.
# Each phase runs an offscreen copy of the installed shell with its own test
# as shell.qml:
#   mute        Notifications.muteApp/unmuteApp (mute.qml) over the real
#               Settings: a mute writes notifications.muted into
#               overrides.json, a list equal to settings.json's takes the
#               override out, with settings.overrides false nothing is
#               written ("Declared in settings.json")
#   brightness  Brightness (brightness.qml) over a fake sysfs
#               (fakes/sysfs.sh: a backlight), the fake brightnessctl and the fake
#               ddcutil (one DDC monitor on DP-1): lead() of an unlinked
#               display moves it alone, of a linked one every linked one by
#               as much; a brightness key's change() on the linked monitor's
#               output leads with it, the backlight follows, and the key's
#               peek names the monitor's output
#   account     Account (account.qml) as the test user (fakes/nss.sh:
#               USER=tester, "Test User" through nss_wrapper): the full
#               name from getent, the picture from ~/.face
#   calc        the launcher's Calculator (calc.qml) over the package's
#               qalc: answers, an echo of the text as no result, text that
#               never goes to qalc, the "auto" gate
#   matugen     Matugen (matugen.qml) over the package's matugen (not the
#               fake) and the shell's theme/matugen.toml: a colour's and an
#               image's scheme parse, with every role Theme maps; nothing of
#               matugen's own in the home (config, cache)
T=$(cd "$(dirname "$0")/.." && pwd)
export SUITE=services-real
. "$T/lib/suite.sh"
. "$T/fakes/sysfs.sh"
. "$T/fakes/nss.sh"
PHASES=${PHASES:-mute brightness calc account matugen}

# realcopy <out> <qml>: the installed shell offscreen, <qml> as shell.qml,
# the test lib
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
  # The module off: no notification server (no bus here); the mute list
  # is Settings' all the same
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
  # Levels linear (raw / max), as the DDC monitor's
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
  # The package's tools (its launcher's PATH) without the fakes: the real
  # matugen
  tools=$(sed -n "s/^prefix PATH '\([^']*\)'\$/\1/p" "$P/bin/myelin")
  runqml "$CFG" "$OUT/matugen.log" 60 IMAGE="$H/home/wall.png" \
    TEST_PATH="$tools:$(dirname "$(command -v sh)"):$(dirname "$(command -v cat)")"
  qmllog matugen "$OUT/matugen.log"
  expect "matugen: nothing of its own in the home" "$(find "$H" -mindepth 1 -iname '*matugen*')" ""
}

for ph in $PHASES; do
  case $ph in
  mute | brightness | calc | account | matugen) job "$ph" "$ph" ;;
  *) fail "services-real: phase $ph" "no such phase" ;;
  esac
done
summary
