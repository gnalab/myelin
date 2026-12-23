#!/bin/sh
# The lifecycle suite: modules on and off, at start and at run time, in the
# real shell (an offscreen copy of the installed one, probes.py's log lines
# in it, its modulelist/ edited for the probe modules) driven over its IPC.
#   gate     sound, media, network, wallpaper, display, power, launcher,
#            clipboard and tray off at start: none of their singletons is
#            created, their states don't open, no state files, no tray
#            target; on at run time each is created once and opens; off
#            again the singletons stay (never recreated), the targets and the
#            clipboard watcher go
#   notify   the notifications module on a private D-Bus: off at start no
#            singleton, target or bus name; on at run time its server owns
#            the name and a notification peeks; off at run time the peek
#            ends, the server goes; the dnd IPC and notifications.dnd.duration
#   look     the shared panel look with two probe sections (probe_look_a
#            order 20, probe_look_b order 10 and pinned; probe_look's IPC
#            reads the layout): listed and on while either module is on,
#            off and gone with both off; the sections by order with a
#            Divider between, the first the lead (in the header area when
#            pinned), an absent section left out; open and close reach each
#            section; past the panel's maximum the body scrolls under a
#            pinned lead, which stays
#   none, on, off, flip, dup   the probe modules (modules/probe/, probe_noen/):
#            the targets (targets.py: every module on by default answers
#            with its Main.qml's, so each Main is in modulelist/Mains.qml and
#            created); none: no probe, nor the display and wallpaper
#            modules (no section for look: no look listed); on: the probe's
#            Main.qml created once with its window, gone when off, back when
#            on, a hot reload of it answers anew, its view listed and opened;
#            off: never created; flip: off and on in one turn; dup: a target
#            declared twice warns "will not be used"
# notify needs DBUS, NSSW and GLIB.
T=$(cd "$(dirname "$0")/.." && pwd)
export SUITE=lifecycle
. "$T/lib/suite.sh"
. "$T/fakes/nss.sh"
. "$T/fakes/dbus.sh"
# The warnings a refused state gives (the module is off) are what this suite
# provokes; offscreen wl-paste fails (no Wayland): the clipboard watcher's
# restarts
ALLOW='island: [a-z]+ is off \([a-z]+\.enable\)|clipboard: '
PHASES=${PHASES:-gate notify look none on off flip dup}

# lifecopy <out> <variant>: the copy, the probes and their lines in modulelist/
lifecopy() {
  shellcopy "$1"
  chmod -R u+w "$1"
  "$PY" -B "$S/probes.py" "$1" "$2" || exit 2
  [ "$2" != dup ] || "$PY" -B "$S/probes.py" "$1" dup-target || exit 2
}

mode() { ipc call island get; }
count() { grep -c "PROBE created $1\$" "$LOG"; }
has_target() { ipc show | grep -q "^target $1\$"; }
# The conditions poll waits for
mode_is() { [ "$(mode)" = "$1" ]; }
mode_not() { [ "$(mode)" != "$1" ]; }
no_target() { ! has_target "$1"; }
log_has() { grep -q -- "$1" "$LOG"; }
log_count() { [ "$(grep -c -- "$1" "$LOG")" = "$2" ]; }
state_has() { ipc call probelog state | grep -q -- "$1"; }
ping_is() { [ "$(ipc call probe ping)" = "$1" ]; }
lastwatch() { grep 'PROBE watch ' "$LOG" | tail -n 1 | sed 's/.*PROBE watch //'; }
lastwatch_is() { [ "$(lastwatch)" = "$1" ]; }
# check <name> <got> <want>
check() { expect "$PH: $1" "$2" "$3"; }
# open_refused <state>: opening it leaves the island in another mode
open_refused() {
  ipc call island open "$1" > /dev/null
  sleep 0.3
  m=$(mode)
  if [ "$m" != "$1" ]; then pass "$PH: $2: $1 refused"; else fail "$PH: $2: $1 refused" "mode $m"; fi
  ipc call island close > /dev/null
}
# opens <state>: opening it shows it
opens() {
  ipc call island open "$1" > /dev/null
  poll 5 mode_is "$1"
  check "$2: $1 opens" "$(mode)" "$1"
  ipc call island close > /dev/null
  poll 5 mode_not "$1"
}
# setsettings <json>: the user's settings, applied (the reload answers once
# the new values are in)
setsettings() { settings "$1"; }

OFF='"sound": { "enable": false }, "media": { "enable": false }, "network": { "enable": false }, "wallpaper": { "enable": false }, "display": { "enable": false }, "power": { "enable": false }, "launcher": { "enable": false }, "clipboard": { "enable": false }, "tray": { "enable": false }'
without() { echo "$OFF" | sed "s/\"$1\": { \"enable\": false }, //; s/, \"$1\": { \"enable\": false }//"; }

gate() {
  PH=gate
  CFG=$W/cfg-gate
  lifecopy "$CFG" none
  newhome "$W/h-gate"
  echo "{ $OFF }" > "$H/config/myelin/settings.json"
  launch "$CFG" "$OUT/gate.log"
  wait_ready >> "$OUT/result.txt" || { stop; return; }
  st=$H/state/myelin
  ipc call island open bar > /dev/null
  sleep 0.5
  ipc call island close > /dev/null
  for s in sound power launcher clipboard tray; do open_refused "$s" "off at start"; done
  check "off at start: no clipboard file or folder" "$(find "$RT/myelin" "$st" -mindepth 1 -maxdepth 1 -iname '*clipboard*' 2> /dev/null)" ""
  check "off at start: no tray IPC target" "$(has_target tray && echo there)" ""
  for s in Audio Media Network Wallpapers Brightness Power Apps Calculator Clipboard Tray; do
    check "off at start: $s never created" "$(count $s)" 0
  done
  check "off at start: no wallpaper state file" "$(find "$st" -mindepth 1 -maxdepth 1 -name wallpaper.json 2> /dev/null | wc -l)" 0
  check "off at start: no launcher usage or history file" "$(find "$st" -mindepth 1 -maxdepth 1 -name 'launcher-*' 2> /dev/null | wc -l)" 0
  check "off at start: no PipeWire line in the log" "$(grep -ci pipewire "$LOG")" 0
  # sound on at run time: its view reads Audio
  s=$(without sound)
  setsettings "{ $s }"
  poll 5 log_has 'PROBE created Audio$'
  opens sound "sound on at run time"
  check "sound on at run time: Audio created once" "$(count Audio)" 1
  check "sound on: Wallpapers still never created" "$(count Wallpapers)" 0
  # wallpaper on at run time: created, its state file made
  setsettings "{ $(echo "$s" | sed 's/, "wallpaper": { "enable": false }//') }"
  poll 5 test -e "$st/wallpaper.json"
  check "wallpaper on at run time: Wallpapers created once" "$(count Wallpapers)" 1
  check "wallpaper on at run time: state file made" "$(find "$st" -mindepth 1 -maxdepth 1 -name wallpaper.json 2> /dev/null | wc -l)" 1
  # power on at run time
  setsettings "{ $(without power) }"
  poll 5 log_has 'PROBE created Power$'
  opens power "power on at run time"
  check "power on at run time: Power created once" "$(count Power)" 1
  check "power on: Apps still never created" "$(count Apps)" 0
  # launcher on at run time: Apps, and AppUsage's usage file
  setsettings "{ $(without launcher) }"
  poll 5 test -e "$st/launcher-usage.json"
  opens launcher "launcher on at run time"
  check "launcher on at run time: Apps created once" "$(count Apps)" 1
  check "launcher on at run time: usage file made" "$(find "$st" -mindepth 1 -maxdepth 1 -name launcher-usage.json 2> /dev/null | wc -l)" 1
  # clipboard on at run time: Clipboard, its watcher, its lists
  lists() { grep -c 'PROBE list$' "$LOG"; }
  setsettings "{ $(without clipboard) }"
  poll 5 lastwatch_is on
  check "clipboard on at run time: Clipboard created once" "$(count Clipboard)" 1
  check "clipboard on at run time: watch on" "$(lastwatch)" on
  opens clipboard "clipboard on at run time"
  check "clipboard on at run time: its lists read" "$([ "$(lists)" -gt 0 ] && echo yes)" yes
  # tray on at run time: its bar part and list read Tray; its target comes
  check "clipboard on: Tray still never created" "$(count Tray)" 0
  setsettings "{ $(without tray) }"
  poll 5 has_target tray
  check "tray on at run time: Tray created once" "$(count Tray)" 1
  check "tray on at run time: the tray IPC target" "$(has_target tray && echo there)" there
  opens tray "tray on at run time"
  # all off again
  setsettings "{ $OFF }"
  poll 5 no_target tray
  check "tray off at run time: no tray IPC target" "$(has_target tray && echo there)" ""
  for s in sound launcher clipboard; do open_refused "$s" "all off again"; done
  for s in Audio Wallpapers Apps Clipboard Tray; do
    check "all off again: $s kept, not recreated" "$(count $s)" 1
  done
  check "clipboard off at run time: watch off" "$(lastwatch)" off
  # a history moved while off reads no list and makes no database
  before=$(lists)
  setsettings "{ $(echo "$OFF" | sed 's/"clipboard": { "enable": false }/"clipboard": { "enable": false, "history": "persistent" }/') }"
  sleep 0.5
  check "clipboard off: a history change reads no list" "$(lists)" "$before"
  check "clipboard off: no persistent database made" "$(find "$st" -mindepth 1 -maxdepth 1 -name clipboard.db 2> /dev/null | wc -l)" 0
  setsettings '{}'
  poll 5 lastwatch_is on
  check "all on: watch on again" "$(lastwatch)" on
  for s in Audio Wallpapers Tray Clipboard; do check "all on: $s still once" "$(count $s)" 1; done
  stop
  problems gate "$LOG"
}

notify() {
  PH=notify
  : "${GLIB:?the notify phase needs GLIB, the bin output of the glib package}"
  CFG=$W/cfg-notify
  lifecopy "$CFG" none
  newhome "$W/h-notify"
  nss_setup "$W/nss-notify"
  dbus_start "$RT/bus" || { fail "notify: dbus-daemon starts" ""; return; }
  # (offscreen the pointer is over the island: hovering would open the bar
  # once a peek ends)
  NH='"island": { "hover": { "open": false } }'
  printf '{ "notifications": { "enable": false }, %s }\n' "$NH" > "$H/config/myelin/settings.json"
  # A state file that isn't one: left as it is, Do not disturb not saved
  sf=$H/state/myelin/notifications-state.json
  mkdir -p "$H/state/myelin"
  printf '[1]\n' > "$sf"
  # shellcheck disable=SC2086
  launch "$CFG" "$OUT/notify.log" $NSS_ENV DBUS_SESSION_BUS_ADDRESS="$BUS"
  wait_ready >> "$OUT/result.txt" || { stop; dbus_stop; return; }
  gd() { DBUS_SESSION_BUS_ADDRESS=$BUS "$TO" 5 "$GLIB/bin/gdbus" "$@" 2>&1 | head -n 1; }
  owner() { gd call --session --dest org.freedesktop.DBus --object-path /org/freedesktop/DBus --method org.freedesktop.DBus.GetNameOwner org.freedesktop.Notifications; }
  notify_send() { gd call --session --dest org.freedesktop.Notifications --object-path /org/freedesktop/Notifications --method org.freedesktop.Notifications.Notify app 0 "" "$1" body '[]' '{}' -- -1; }
  ntarget() { has_target notifications && echo there; }
  check "off at start: Notifications never created" "$(count Notifications)" 0
  check "off at start: no notifications IPC target" "$(ntarget)" ""
  check "off at start: nobody owns org.freedesktop.Notifications" "$(owner | grep -c NameHasNoOwner)" 1
  open_refused notifications "off at start"
  # on at run time
  setsettings "{ $NH }"
  poll 5 log_has 'PROBE server up$'
  poll 5 has_target notifications
  check "on at run time: the IPC target" "$(ntarget)" there
  check "on at run time: Notifications created once" "$(count Notifications)" 1
  check "on at run time: its server up once" "$(grep -c 'PROBE server up$' "$LOG")" 1
  check "on at run time: the shell owns the name" "$(owner | grep -c "^('")" 1
  notify_send "first one" > /dev/null
  poll 5 mode_is peek
  check "on: a notification peeks" "$(mode)" peek
  check "on: get answers" "$(ipc call notifications get)" off
  # off at run time while it peeks
  setsettings "{ \"notifications\": { \"enable\": false }, $NH }"
  poll 5 log_has 'PROBE server down$'
  poll 5 mode_is rest
  check "off at run time: the peek ends" "$(mode)" rest
  check "off at run time: no IPC target" "$(ntarget)" ""
  check "off at run time: the server down" "$(grep -c 'PROBE server down$' "$LOG")" 1
  notify_send "while off" > /dev/null
  sleep 0.5
  check "off at run time: a notification doesn't peek" "$(mode)" rest
  # on again
  setsettings "{ $NH }"
  poll 5 log_count 'PROBE server up$' 2
  check "on again: server up again" "$(grep -c 'PROBE server up$' "$LOG")" 2
  check "on again: the singleton kept" "$(count Notifications)" 1
  notify_send "again" > /dev/null
  poll 5 mode_is peek
  check "on again: a notification peeks" "$(mode)" peek
  # IPC toggle: on for notifications.dnd.duration minutes (0: until turned off)
  ipc call notifications toggle > /dev/null
  check "IPC toggle, duration 0: on until turned off" "$(ipc call notifications get)" on
  ipc call notifications toggle > /dev/null
  check "IPC toggle again: off" "$(ipc call notifications get)" off
  setsettings "{ \"notifications\": { \"dnd\": { \"duration\": 60 } }, $NH }"
  ipc call notifications toggle > /dev/null
  st=$(ipc call notifications get)
  hit=no
  for d in 59 60 61; do [ "$st" = "$(date -d "+$d min" '+on until %Y-%m-%d %H:%M')" ] && hit=yes; done
  check "IPC toggle with dnd.duration 60: on until in an hour [$st]" "$hit" yes
  ipc call notifications toggle > /dev/null
  check "IPC toggle with a duration, again: off" "$(ipc call notifications get)" off
  setsettings "{ $NH }"
  hf=$H/state/myelin/notifications.json
  poll 5 grep -q 'first one' "$hf"
  check "the history has the one before" "$(grep -c 'first one' "$hf" 2> /dev/null)" 1
  check "dropped while off: not in the history" "$(grep -c 'while off' "$hf" 2> /dev/null)" 0
  check "a state file that isn't one: kept after dnd changes" "$(cat "$sf")" "[1]"
  check "a state file that isn't one: one warning" "$(grep -c 'notifications-state.json is not a notification state file' "$LOG")" 1
  stop
  (ALLOW="$ALLOW|notifications-state.json is not a notification state file" && problems notify "$LOG")
  # A history file that isn't one: left as it is, the images it names kept
  img=$H/cache/myelin/notification-images/kept.png
  mkdir -p "${img%/*}"
  printf 'png' > "$img"
  printf '[1]\n' > "$hf"
  # shellcheck disable=SC2086
  launch "$CFG" "$OUT/notify-broken.log" $NSS_ENV DBUS_SESSION_BUS_ADDRESS="$BUS"
  poll 5 log_has 'notifications.json is not a notification history'
  sleep 0.5
  check "a history file that isn't one: kept" "$(cat "$hf")" "[1]"
  check "a history file that isn't one: its images kept" "$([ -e "$img" ] && echo yes)" yes
  stop
  dbus_stop
  (ALLOW="$ALLOW|notifications-state.json is not a notification state file|notifications.json is not a notification history" && problems notify-broken "$LOG")
}

look() {
  PH=look
  CFG=$W/cfg-look
  lifecopy "$CFG" look
  newhome "$W/h-look"
  launch "$CFG" "$OUT/look.log"
  wait_ready >> "$OUT/result.txt" || { stop; return; }
  layout() { ipc call lookprobe layout; }
  layout_is() { [ "$(layout)" = "$1" ]; }
  lookview() { ipc call island list | grep "^look$(printf '\t')" | tr '\t' ' '; }
  check "both on: look listed, on" "$(lookview)" "look Look look on"
  poll 5 layout_is 'b*^ | a'
  check "both on: by order, a Divider between, b the lead in the header area" "$(layout)" 'b*^ | a'
  opens look "both on"
  check "open and close reach each section" "$(ipc call lookprobe sections)" \
    "a:active=false,opened=1,closed=1 b:active=false,opened=1,closed=1"
  ipc call island open look > /dev/null
  poll 5 mode_is look
  check "open: each section active" "$(ipc call lookprobe sections | sed 's/,opened=[0-9]*,closed=[0-9]*//g')" \
    "a:active=true b:active=true"
  ipc call island close > /dev/null
  poll 5 mode_not look
  setsettings '{ "probe_look_a": { "present": false } }'
  poll 5 layout_is 'b*^'
  check "a absent: b alone, no Divider" "$(layout)" 'b*^'
  setsettings '{ "probe_look_b": { "enable": false } }'
  poll 5 layout_is 'a*'
  check "b off: a the lead, in the body" "$(layout)" 'a*'
  check "b off: look on" "$(lookview)" "look Look look on"
  opens look "b off"
  # b made anew after a: the order, not the order they came in
  setsettings '{}'
  poll 5 layout_is 'b*^ | a'
  check "b on again: by order, the lead again" "$(layout)" 'b*^ | a'
  setsettings '{ "probe_look_a": { "enable": false }, "probe_look_b": { "enable": false } }'
  poll 5 layout_is none
  check "both off: the panel gone" "$(layout)" none
  check "both off: look listed, off" "$(lookview)" "look Look look off"
  open_refused look "both off"
  setsettings '{ "probe_look_a": { "enable": false } }'
  poll 5 layout_is 'b*^'
  check "a off: b alone" "$(layout)" 'b*^'
  setsettings '{}'
  poll 5 layout_is 'b*^ | a'
  check "both on again" "$(layout)" 'b*^ | a'
  # a taller than the panel: the body scrolls under the pinned lead
  setsettings '{ "probe_look_a": { "tall": true } }'
  ipc call island open look > /dev/null
  poll 5 mode_is look
  scroll_is() { [ "$(ipc call lookprobe scroll)" = "$1" ]; }
  poll 5 scroll_is "atMax=true scrolls=true lead=stays last=moves"
  check "tall: the body scrolls, the pinned lead stays" "$(ipc call lookprobe scroll)" "atMax=true scrolls=true lead=stays last=moves"
  ipc call island close > /dev/null
  poll 5 mode_not look
  stop
  # The refusal with both off names the modules' keys (IslandState.switchOf)
  check "both off: the refusal names both keys" "$(grep -c 'island: look is off (probe_look_b.enable, probe_look_a.enable)' "$LOG")" 1
  # shellcheck disable=SC2030,SC2031
  (ALLOW="$ALLOW|island: look is off \\(probe_look_b\\.enable, probe_look_a\\.enable\\)" && problems look "$LOG")
}

# The probe modules: one variant per shell
probes() {
  v=$1 PH=$1
  CFG=$W/cfg-$v
  case $v in none) lifecopy "$CFG" bare ;; dup) lifecopy "$CFG" dup ;; *) lifecopy "$CFG" probe ;; esac
  newhome "$W/h-$v"
  case $v in
  off) echo '{ "probe": { "enable": false }, "vpn": { "enable": true } }' > "$H/config/myelin/settings.json" ;;
  *) echo '{ "vpn": { "enable": true } }' > "$H/config/myelin/settings.json" ;;
  esac
  CORE=$("$PY" -B "$S/targets.py" "$CFG" probe probe_noen)
  PROBED=$(echo "$CORE probe" | tr ' ' '\n' | grep . | sort | tr '\n' ' ')
  launch "$CFG" "$OUT/$v.log"
  wait_ready >> "$OUT/result.txt" || { stop; return; }
  targets() { ipc show | sed -n 's/^target \([^ ]*\).*/\1/p' | sort | tr '\n' ' '; }
  state() { ipc call probelog state; }
  nostate="created=0 alive=0 windows=0 pings=0 modes=0 noen=0"
  # bar then rest: two mode changes, seen by the probe's Connections
  barrest() {
    ipc call island open bar > /dev/null
    poll 5 mode_is bar
    ipc call island close > /dev/null
    poll 5 mode_is rest
  }
  case $v in
  none)
    check "targets: the core's only" "$(targets)" "$CORE"
    check "nothing created" "$(state)" "$nostate"
    check "views: no probe" "$(ipc call island list | grep -c '^probe')" 0
    check "views: no look (no module has a section for it)" "$(ipc call island list | grep -c '^look')" 0 ;;
  off)
    check "targets: no probe (probe.enable false)" "$(targets)" "$CORE"
    check "Main never created" "$(state)" "$nostate"
    ipc call probelog fire > /dev/null
    barrest
    check "no Connections fire" "$(state)" "$nostate"
    open_refused probe "off" ;;
  on)
    check "targets: probe, not probe_noen's" "$(targets)" "$PROBED"
    check "probe ping" "$(ipc call probe ping)" pong
    check "noen ping refused" "$(ipc call noen ping)" "Target not found."
    poll 5 state_has windows=1
    check "created once, one window" "$(state)" "created=1 alive=1 windows=1 pings=0 modes=0 noen=0"
    # its view: listed in its group, in order, and it opens
    views=$(ipc call island list)
    check "views: the probe in connect" "$(printf '%s\n' "$views" | grep -c "^probe$(printf '\t')Probe$(printf '\t')connect$(printf '\t')on$")" 1
    check "views: network, probe, vpn in a row" "$(printf '%s\n' "$views" | cut -f1 | grep -A2 '^network$' | tr '\n' ' ')" "network probe vpn "
    opens probe "its view"
    check "the network module's target (on by default)" "$(has_target network && echo there)" there
    ipc call probelog fire > /dev/null
    before=$(state)
    barrest
    check "Connections fire (fired; then the modes bar, rest and the open/close before)" "$(state | sed 's/ modes=[0-9]*//')" "created=1 alive=1 windows=1 pings=1 noen=0"
    m1=$(state | sed 's/.*modes=\([0-9]*\).*/\1/')
    check "the mode changes counted" "$([ "$m1" -gt "$(echo "$before" | sed 's/.*modes=\([0-9]*\).*/\1/')" ] && echo yes)" yes
    setsettings '{ "probe": { "enable": false }, "vpn": { "enable": true } }'
    poll 10 no_target probe
    poll 5 state_has 'alive=0 windows=0'
    check "off: destroyed, window gone" "$(state | sed "s/ modes=$m1//")" "created=1 alive=0 windows=0 pings=1 noen=0"
    check "off: probe ping refused" "$(ipc call probe ping)" "Target not found."
    ipc call probelog fire > /dev/null
    barrest
    check "off: Connections stopped" "$(state)" "created=1 alive=0 windows=0 pings=1 modes=$m1 noen=0"
    setsettings '{ "probe": { "enable": true }, "vpn": { "enable": true } }'
    poll 10 has_target probe
    poll 5 state_has 'alive=1 windows=1'
    check "on again: probe ping" "$(ipc call probe ping)" pong
    check "on again: created anew, one window" "$(state | cut -d' ' -f1-3)" "created=2 alive=1 windows=1"
    ipc call probelog fire > /dev/null
    check "on again: Connections fire" "$(state | cut -d' ' -f4)" "pings=2"
    # A hot reload of Main.qml, edited in place
    "$PY" -B - "$CFG/modules/probe/Main.qml" << 'EOF'
import sys
p = sys.argv[1]
with open(p, "r+") as f:
    s = f.read()
    assert s.count('return "pong";') == 1
    f.seek(0)
    f.write(s.replace('return "pong";', 'return "pong2";'))
    f.truncate()
EOF
    poll 20 ping_is pong2
    check "hot reload: the new Main.qml answers" "$(ipc call probe ping)" pong2
    check "hot reload: targets" "$(targets)" "$PROBED"
    poll 5 state_has 'alive=1 windows=1'
    check "hot reload: one runtime, one window" "$(state | cut -d' ' -f2-3)" "alive=1 windows=1"
    check "hot reload: probe_noen still never created" "$(state | cut -d' ' -f6)" "noen=0" ;;
  flip)
    poll 5 state_has windows=1
    check "boot: probe on" "$(state)" "created=1 alive=1 windows=1 pings=0 modes=0 noen=0"
    ipc call probelog flip > /dev/null
    poll 5 state_has 'created=2 alive=1 windows=1'
    check "flip: probe ping after off and on in one turn" "$(ipc call probe ping)" pong
    check "flip: one runtime" "$(state | cut -d' ' -f1-3)" "created=2 alive=1 windows=1" ;;
  dup)
    poll 5 log_has 'will not be used'
    check "the duplicate target warns" "$(grep -c 'Handler was registered but will not be used' "$LOG")" 1 ;;
  esac
  stop
  case $v in
  on | off | flip)
    check "probe_noen warned (it reached Settings)" \
      "$(grep -q 'module probe_noen: its prefixes leave out its name, so it has no probe_noen.enable' "$LOG" && echo yes)" yes ;;
  esac
  # dup: its warning is the point; flip: off and on in one turn registers
  # the new handler before the old one is gone (a warning, yet it answers)
  # shellcheck disable=SC2030,SC2031
  case $v in
  dup | flip) (ALLOW="$ALLOW|will not be used|module probe_noen: " && problems "$v" "$LOG") ;;
  *) (ALLOW="$ALLOW|module probe_noen: " && problems "$v" "$LOG") ;;
  esac
}

for ph in $PHASES; do
  case $ph in
  gate) job gate gate ;;
  look) job look look ;;
  notify) job notify notify ;;
  none | on | off | flip | dup) job "$ph" probes "$ph" ;;
  *) fail "lifecycle: phase $ph" "no such phase" ;;
  esac
done
summary
