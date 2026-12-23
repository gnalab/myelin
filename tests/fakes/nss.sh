# shellcheck shell=sh
# tests/fakes/nss.sh, sourced: a passwd entry for the test user via nss_wrapper (a sandbox uid may have
# none: PAM and dbus-daemon ask getpwuid). Needs NSSW (the nss_wrapper store path).
# nss_setup <dir>: writes <dir>/passwd and group (user "tester", home <dir>) and sets NSS_ENV, the
# preload assignments for inhome or env: `(inhome $NSS_ENV <command>)` (no spaces in the paths)
nss_setup() {
  : "${NSSW:?nss.sh needs NSSW, the nss_wrapper package}"
  mkdir -p "$1"
  echo "tester:x:$(id -u):$(id -g):Test User,,,:$1:/bin/sh" > "$1/passwd"
  echo "tester:x:$(id -g):" > "$1/group"
  # (NSS_ENV: read by dbus.sh and the tests)
  # shellcheck disable=SC2034
  NSS_ENV="LD_PRELOAD=$NSSW/lib/libnss_wrapper.so NSS_WRAPPER_PASSWD=$1/passwd NSS_WRAPPER_GROUP=$1/group"
}
