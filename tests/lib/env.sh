# shellcheck shell=sh
# tests/lib/env.sh, sourced by suite.sh (SUITE, T): one run's folders and the environment every shell
# starts with; nothing is written into the repo.
#   R    the repo (default: the folder above tests/)
#   W    work folder: $W, else new under ${TMPDIR:-/tmp}
#   OUT  logs and results: $OUT, else $W/out
#   P    the package (store path): $P, else built from $R once
#   MUT  a mutation's name (mut.py), applied to every copy the suite makes
# Refuses a W or OUT inside the repo (`nix flake check path:` copies the whole folder).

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
# This run's fakes: a copy of fakes/bin (links kept) whose python ones start this python3
# (`#!/usr/bin/env` is missing in the build sandbox)
FAKEBIN=$W/fakebin
rm -rf "$FAKEBIN"
cp -RP "$FAKES/bin" "$FAKEBIN"
# (a copy out of the store keeps its read-only modes)
chmod -R u+w "$FAKEBIN"
for f in "$FAKEBIN"/*; do
  [ -L "$f" ] || ! head -n 1 "$f" | grep -q '^#!/usr/bin/env -S python3' ||
    { sed "1s|^#!/usr/bin/env -S python3|#!$PY|" "$f" > "$f.t" && chmod +x "$f.t" && mv "$f.t" "$f"; }
done
# PATH of every test shell: the fakes, then sh, coreutils and python3 (Process runs `sh -c`, cat, stat)
TPATH=$FAKEBIN:$(dirname "$(command -v sh)"):$(dirname "$(command -v cat)"):$(dirname "$PY")
export R T W OUT P MUT FAKES FAKEBIN TO PY TPATH SUITE

# newhome <dir>: a fresh home (home, config, xdg, state, cache, data) and RT, its XDG_RUNTIME_DIR: short,
# since an IPC socket path has at most 108 bytes (under /tmp, or the build's TMPDIR)
newhome() {
  rm -rf "${1:?}"
  mkdir -p "$1/home" "$1/config/myelin" "$1/xdg/myelin" "$1/state" "$1/cache" "$1/data"
  if [ -w /tmp ]; then RT=$(mktemp -d /tmp/rt.XXXXXX); else RT=$(mktemp -d "${TMPDIR:?}/rt.XXXXXX"); fi
  chmod 700 "$RT"
  echo "$RT" >> "$W/.rts"
  H=$1
}

# ( inhome [VAR=value...] <command> [args...] ): execs the command (call it in a subshell) in home $H with
# none of the caller's environment: lib/shellenv.sh's, no reload popup, H, fakes first on PATH; extra
# assignments go last (they win). Every step execs, so `( inhome ... ) &`'s $! is the command's pid.
inhome() {
  exec env -i PATH="$TPATH" sh -c '. "$1"; shell_env "$2" "$3"; shift 3; exec env "$@"' \
    inhome "$T/lib/shellenv.sh" "$H" "$RT" PATH="$TPATH" H="$H" QS_NO_RELOAD_POPUP=1 "$@"
}

# cleanup: the runtime folders of this run (call on exit)
cleanup() {
  [ -f "$W/.rts" ] || return 0
  while IFS= read -r d; do rm -rf "${d:?}"; done < "$W/.rts"
  rm -f "$W/.rts"
}
