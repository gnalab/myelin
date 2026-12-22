#!/bin/sh
# The real services behind the Look and notifications panels and the
# launcher's calculator, where the view suites have the gallery's fixtures in
# their place. Each phase runs an
# offscreen copy of the installed shell with its own test as shell.qml:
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
# Run by tests/run.sh (or alone: sh tests/services-real/test.sh). Phases:
# $PHASES (default all).
T=$(cd "$(dirname "$0")/.." && pwd)
S=$T/services-real
. "$T/lib/env.sh" services-real
. "$T/lib/shell.sh"
. "$T/lib/report.sh"
. "$T/fakes/sysfs.sh"
. "$T/fakes/nss.sh"
trap cleanup EXIT
: > "$OUT/result.txt"
PHASES=${PHASES:-mute brightness calc account}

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

for ph in $PHASES; do
  case $ph in
  mute | brightness | calc | account) job "$ph" "$ph" ;;
  *) fail "services-real: phase $ph" "no such phase" ;;
  esac
done
summary
