# tests/fakes/dbus.sh: sourced (after nss.sh). A private bus for a test: the
# session config of dbus-daemon on a socket in the test's runtime folder, so
# nothing reaches the machine's buses. Needs DBUS, the dbus package (store
# path), and the nss preload (nss_setup) for the daemon's uid lookup.
# dbus_start <socket path>: starts it, waits (up to 10 s) for the socket;
# DBUS_PID, and BUS (unix:path=<socket>) to pass as
# DBUS_SESSION_BUS_ADDRESS or DBUS_SYSTEM_BUS_ADDRESS
# dbus_stop: ends it
dbus_start() {
  : "${DBUS:?dbus.sh needs DBUS, the dbus package}"
  "$DBUS/bin/dbus-daemon" --config-file="$DBUS/share/dbus-1/session.conf" --address="unix:path=$1" --nofork \
    > "$1.log" 2>&1 &
  DBUS_PID=$!
  BUS=unix:path=$1
  i=0
  until [ -S "$1" ]; do
    kill -0 "$DBUS_PID" 2> /dev/null || { echo "dbus.sh: dbus-daemon quit (see $1.log)" >&2; return 1; }
    i=$((i + 1))
    [ "$i" -lt 100 ] || { echo "dbus.sh: no bus socket after 10 s" >&2; return 1; }
    sleep 0.1
  done
}
dbus_stop() {
  kill "$DBUS_PID" 2> /dev/null
  wait "$DBUS_PID" 2> /dev/null
  return 0
}
