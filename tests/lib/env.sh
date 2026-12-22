# shellcheck shell=sh
# tests/lib/env.sh: sourced by suite.sh (SUITE the suite, T the tests
# folder). Sets up the folders of one run and the environment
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
: "${SUITE:?set SUITE=<suite> before sourcing env.sh}"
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
# The fake tools of this run: a copy of fakes/bin (links kept) whose python
# ones start this python3 (`#!/usr/bin/env` is missing in the build sandbox)
FAKEBIN=$W/fakebin
rm -rf "$FAKEBIN"
cp -RP "$FAKES/bin" "$FAKEBIN"
# (writable: a copy out of the store keeps its read-only modes)
chmod -R u+w "$FAKEBIN"
for f in "$FAKEBIN"/*; do
  [ -L "$f" ] || ! head -n 1 "$f" | grep -q '^#!/usr/bin/env -S python3' ||
    { sed "1s|^#!/usr/bin/env -S python3|#!$PY|" "$f" > "$f.t" && chmod +x "$f.t" && mv "$f.t" "$f"; }
done
# PATH of every shell a test starts: the fakes first, then the folders of
# sh, coreutils and python3 (a test's Process runs `sh -c`, cat, stat, ...; the
# python fakes)
TPATH=$FAKEBIN:$(dirname "$(command -v sh)"):$(dirname "$(command -v cat)"):$(dirname "$PY")
export R T W OUT P MUT FAKES FAKEBIN TO PY TPATH SUITE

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

# ( inhome [VAR=value...] <command> [args...] ): becomes the command (exec:
# always call it in a subshell), in home $H (after newhome) with nothing of
# the caller's environment: nix/boot-check/shellenv.sh's (offscreen, software
# renderer, no D-Bus), no reload popup, H, the fakes first on PATH; the extra
# assignments go last (they win). Every step execs, so a background
# `( inhome ... ) &`'s $! is the command's own pid.
inhome() {
  exec env -i PATH="$TPATH" sh -c '. "$1"; shell_env "$2" "$3"; shift 3; exec env "$@"' \
    inhome "$R/nix/boot-check/shellenv.sh" "$H" "$RT" PATH="$TPATH" H="$H" QS_NO_RELOAD_POPUP=1 "$@"
}

# cleanup: the runtime folders of this run (call on exit)
cleanup() {
  [ -f "$W/.rts" ] || return 0
  while IFS= read -r d; do rm -rf "${d:?}"; done < "$W/.rts"
  rm -f "$W/.rts"
}
