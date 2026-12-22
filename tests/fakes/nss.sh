# shellcheck shell=sh
# tests/fakes/nss.sh: sourced. A passwd entry for the user the tests run as
# (a sandbox's uid may have none: PAM and dbus-daemon ask getpwuid), through
# nss_wrapper. Needs NSSW, the nss_wrapper package (store path).
# nss_setup <dir>: writes <dir>/passwd and <dir>/group (the user "tester",
# home <dir>) and sets NSS_ENV, the assignments that preload it, for inhome
# or env: `(inhome $NSS_ENV <command>)` (no spaces in the paths)
nss_setup() {
  : "${NSSW:?nss.sh needs NSSW, the nss_wrapper package}"
  mkdir -p "$1"
  echo "tester:x:$(id -u):$(id -g):Test User,,,:$1:/bin/sh" > "$1/passwd"
  echo "tester:x:$(id -g):" > "$1/group"
  # (NSS_ENV: read by dbus.sh and the tests)
  # shellcheck disable=SC2034
  NSS_ENV="LD_PRELOAD=$NSSW/lib/libnss_wrapper.so NSS_WRAPPER_PASSWD=$1/passwd NSS_WRAPPER_GROUP=$1/group"
}
