# tests/fakes/nss.sh: sourced. A passwd entry for the user the tests run as
# (the sandbox's uid 0 has none: PamContext and dbus-daemon ask getpwuid),
# through nss_wrapper. Needs NSSW, the nss_wrapper package (store path).
# nss_setup <dir>: writes <dir>/passwd and <dir>/group and exports the
# preload (LD_PRELOAD, NSS_WRAPPER_PASSWD, NSS_WRAPPER_GROUP) for what runs
# after it; the user is "tester", home <dir>
nss_setup() {
  : "${NSSW:?nss.sh needs NSSW, the nss_wrapper package}"
  mkdir -p "$1"
  echo "tester:x:$(id -u):$(id -g):Test User,,,:$1:/bin/sh" > "$1/passwd"
  echo "tester:x:$(id -g):" > "$1/group"
  LD_PRELOAD=$NSSW/lib/libnss_wrapper.so NSS_WRAPPER_PASSWD=$1/passwd NSS_WRAPPER_GROUP=$1/group
  export LD_PRELOAD NSS_WRAPPER_PASSWD NSS_WRAPPER_GROUP
}
