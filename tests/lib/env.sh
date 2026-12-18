# tests/lib/env.sh: sourced by a suite's test.sh (`. "$T/lib/env.sh" <suite>`,
# T the tests folder). Sets up the folders of one run and the environment
# every shell of it starts with; nothing is written into the repo.
#   R    the repo (default: the folder above tests/)
#   T    the tests folder
#   W    work folder: $W, else a new folder under ${TMPDIR:-/tmp}
#   OUT  logs and results: $OUT, else $W/out
#   P    the package (store path): $P, else built from $R once
#   MUT  a mutation's name (mut.py), applied to every copy the suite makes
# Refuses a W or OUT inside the repo (`nix flake check path:` copies the whole
# folder).

: "${T:?set T=<tests folder> before sourcing env.sh}"
SUITE=$1
R=${R:-$(cd "$T/.." && pwd)}
W=${W:-$(mktemp -d "${TMPDIR:-/tmp}/myelin-$SUITE.XXXXXX")}
OUT=${OUT:-$W/out}
mkdir -p "$W" "$OUT"
W=$(cd "$W" && pwd)
OUT=$(cd "$OUT" && pwd)
case "$W/" in "$R"/*) echo "env.sh: W=$W is inside the repo $R" >&2; exit 2 ;; esac
case "$OUT/" in "$R"/*) echo "env.sh: OUT=$OUT is inside the repo $R" >&2; exit 2 ;; esac
P=${P:-$(nix build "path:$R#default" --no-link --print-out-paths)} || exit 1
FAKES=$T/fakes
# The tools the scripts need with no PATH of their own (`env -i`): absolute
TO=$(command -v timeout)
PY=$(command -v python3)
# PATH of every shell a test starts: the fakes first, then the folders of
# sh, coreutils and python3 (a test's Process runs `sh -c`, cat, stat, ...; the
# python fakes)
TPATH=$FAKES/bin:$(dirname "$(command -v sh)"):$(dirname "$(command -v cat)"):$(dirname "$PY")
export R T W OUT P MUT FAKES TO PY TPATH SUITE

# newhome <dir>: a fresh home for one shell: home, config, xdg (system
# settings), state, cache, data; RT, its XDG_RUNTIME_DIR, short (an IPC
# socket path has at most 108 bytes): under /tmp, or the build's TMPDIR
newhome() {
  rm -rf "${1:?}"
  mkdir -p "$1/home" "$1/config/myelin" "$1/xdg/myelin" "$1/state" "$1/cache" "$1/data"
  if [ -w /tmp ]; then RT=$(mktemp -d /tmp/rt.XXXXXX); else RT=$(mktemp -d "${TMPDIR:?}/rt.XXXXXX"); fi
  chmod 700 "$RT"
  echo "$RT" >> "$W/.rts"
  H=$1
}

# inhome [VAR=value...] <command> [args...]: runs the command in home $H
# (after newhome) with nothing of the caller's environment: offscreen,
# software renderer, no reload popup, no D-Bus, the fakes first on PATH; the
# extra assignments go last (they win)
inhome() {
  env -i HOME="$H/home" XDG_CONFIG_HOME="$H/config" XDG_CONFIG_DIRS="$H/xdg" XDG_STATE_HOME="$H/state" \
    XDG_CACHE_HOME="$H/cache" XDG_DATA_HOME="$H/data" XDG_RUNTIME_DIR="$RT" QT_QPA_PLATFORM=offscreen \
    QT_QUICK_BACKEND=software LC_ALL=C.UTF-8 NO_COLOR=1 QS_NO_RELOAD_POPUP=1 \
    DBUS_SYSTEM_BUS_ADDRESS=unix:path=/nonexistent DBUS_SESSION_BUS_ADDRESS=unix:path=/nonexistent \
    PATH="$TPATH" H="$H" "$@"
}

# cleanup: the runtime folders of this run (call on exit)
cleanup() {
  [ -f "$W/.rts" ] || return 0
  while IFS= read -r d; do rm -rf "${d:?}"; done < "$W/.rts"
  rm -f "$W/.rts"
}
