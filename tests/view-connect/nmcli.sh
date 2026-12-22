#!/bin/sh
# nmcli for tests/view-connect (test.sh puts it on PATH as nmcli). Its argv
# (never its stdin: a key comes that way) to $FAKE/calls.log, one line per
# call as it came (without "nmcli"). Answers:
#   -t -f NAME,UUID,TYPE,ACTIVE,DEVICE,STATE connection show
#                         one VPN profile, Office (u-office), not active
#   monitor               waits
#   connection add|modify|delete ...   exit 0
#   connection up uuid U ...   reads stdin to its end, then as $FAKE/up.plan
#                         says: ok (exit 0), fail (a refused key, exit 4),
#                         hang (waits, until a down of U ends it)
#   connection down uuid U ...  ends a hanging up of U, exit 0, also one
#                         still on its way to hang (the down came first:
#                         $FAKE/down-U tells it); of u-refused: polkit's
#                         refusal, exit 5
# Anything else exits 2. Each line it writes to stderr ends in
# "(fake nmcli stderr)" (test.sh: no such line in the shell's log) and goes
# to $FAKE/stderr.log too.
echo "$*" >> "$FAKE/calls.log"
# err <line>: one line to stderr
err() {
  echo "$1 (fake nmcli stderr)" | tee -a "$FAKE/stderr.log" >&2
}
[ "$1" = --wait ] && shift 2
case "$*" in
"-t -f NAME,UUID,TYPE,ACTIVE,DEVICE,STATE connection show")
  echo "Office:u-office:vpn:no::"
  exit 0 ;;
monitor) exec sleep 600 ;;
"connection add "* | "connection modify "* | "connection delete "*) exit 0 ;;
"connection up uuid "*)
  cat > /dev/null
  case $(cat "$FAKE/up.plan" 2> /dev/null) in
  fail)
    err "Error: Connection activation failed: Secrets were required, but not provided."
    exit 4 ;;
  hang)
    echo $$ > "$FAKE/up-$4.pid"
    if [ -e "$FAKE/down-$4" ]; then
      rm -f "$FAKE/down-$4" "$FAKE/up-$4.pid"
      kill $$
    fi
    exec sleep 60 ;;
  esac
  exit 0 ;;
"connection down uuid u-refused"*)
  err "Error: Not authorized to deactivate connections."
  exit 5 ;;
"connection down uuid "*)
  shift 3
  for u in "$@"; do
    [ "$u" = uuid ] && continue
    [ "$(cat "$FAKE/up.plan" 2> /dev/null)" != hang ] || touch "$FAKE/down-$u"
    if [ -f "$FAKE/up-$u.pid" ]; then
      kill "$(cat "$FAKE/up-$u.pid")" 2> /dev/null
      rm -f "$FAKE/up-$u.pid" "$FAKE/down-$u"
    fi
  done
  exit 0 ;;
esac
err "nmcli (fake): unknown call"
exit 2
