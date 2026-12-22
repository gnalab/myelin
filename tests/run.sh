#!/bin/sh
# sh tests/run.sh [options] [suite...]  (or: nix run .#tests -- ...)
# Runs the suites, then prints a summary; exits non-zero when a suite fails or
# a process the run started still runs at the end (lib/strays.sh).
#
# A suite is tests/<suite>/test.sh: it runs the package's shell offscreen in
# fresh homes with tests/fakes first on PATH and writes a PASS or FAIL line per
# assert to $OUT/result.txt (lib/suite.sh, env.sh, shell.sh, report.sh,
# Runner.qml, GalleryRunner.qml).
# It runs on its own too: sh tests/<suite>/test.sh, PHASES="<phase>..." for
# some of the phases its header lists. "# needs: gallery" in it builds the
# gallery's offscreen config ($G) first; "# needs: alone" runs it after the
# others, by itself (its timings hold only then).
#   suite...     only these (default: every tests/<suite>/test.sh)
#   --mutations  then each suite's mutations (tests/<suite>/mutations.json,
#                lib/mut.py): each must make its suite fail ("caught"); an
#                alone suite's two at a time beside an unmutated control
#   --changed    --mutations, only those of the files changed since BASE (a
#                revision; default: the merge base with main), untracked too
#   --update     suites rewrite their golden files instead of comparing
#   -j N         mutations at once (default 6)
#   MAX_SHELLS   suites at once (default: the number of cores)
#   W            the work folder (default: new under ${TMPDIR:-/tmp}, printed at
#                the end); a suite's logs go to $W/<suite>/out. A suite run on
#                its own takes W and OUT (default $W/out); neither in the repo.
#   P G DBUS NSSW GLIB TINI   store paths, built once (the package, the
#                gallery config, dbus, nss_wrapper, glib.bin, tini); used as
#                given when set (the flake's tests-* checks)
T=$(cd "$(dirname "$0")" && pwd)
R=$(cd "$T/.." && pwd)
. "$T/lib/strays.sh"

# The run and each mutant under a subreaper (tini -s), which reaps orphans
# (a fake's child, a shell's tool). Without one they go to PID 1, which in a
# container may never reap: zombies pile up across runs and make the suites'
# /proc scans slow enough to time out.
if [ "${MYELIN_REAPER:-}" != "$PPID" ]; then
  TINI=${TINI:-$(nix build --inputs-from "path:$R" "nixpkgs#tini" --no-link --print-out-paths)} || exit 1
  # tini keeps this pid: the run.sh it starts sees it as $PPID
  MYELIN_REAPER=$$
  export TINI MYELIN_REAPER
  exec "$TINI/bin/tini" -s -- sh "$0" "$@"
fi

# --mutant <suite> <name>: one mutation, prints "<suite> <name>: caught (n
# fail) | MISSED | NOT APPLIED (...) | load error" (a config didn't load: its
# fails say nothing of the tests)
if [ "${1:-}" = --mutant ]; then
  s=$2 m=$3 MW=$RUNW/mut/$s-$m
  rm -rf "$MW"; mkdir -p "$MW"
  # "control-<n>": the suite unmutated, beside batch <n>
  case $m in control-*) mu= ;; *) mu=$m ;; esac
  W=$MW OUT=$MW/out MUT=$mu timeout -k 10 600 sh "$T/$s/test.sh" > "$MW/run.txt" 2>&1
  rc=$?
  fails=$(grep -c '^FAIL ' "$MW/out/result.txt" 2> /dev/null)
  if [ -z "$mu" ]; then
    echo "$s $m: $([ "$rc" = 0 ] && echo passed || echo "FAILED (${fails:-0} fail; see $MW/out)")"
  elif grep -q '^NOT APPLIED' "$MW/mut-applied" 2> /dev/null; then
    echo "$s $m: NOT APPLIED ($(sed -n 's/^NOT APPLIED [^:]*: //p' "$MW/mut-applied" | head -n 1))"
  elif ! grep -q '^applied ' "$MW/mut-applied" 2> /dev/null; then
    echo "$s $m: NOT APPLIED (its files are in none of the suite's copies)"
  elif [ "$rc" = 0 ]; then
    echo "$s $m: MISSED"
  elif grep -q '^FAIL [^ ]*: LOAD ' "$MW/out/result.txt"; then
    echo "$s $m: load error ($(grep -c '^FAIL [^ ]*: LOAD ' "$MW/out/result.txt") of its configs didn't load; see $MW/out)"
  else
    echo "$s $m: caught (${fails:-0} fail)$(grep -q "^FAIL $s: left running" "$MW/out/result.txt" && echo ', left a shell running')"
  fi
  exit 0
fi

# --suite <suite>: its output in $RUNW/<suite>.txt, "<exit status> <seconds>"
# in $RUNW/<suite>.rc
if [ "${1:-}" = --suite ]; then
  s=$2 a=$(date +%s)
  W=$RUNW/$s OUT=$RUNW/$s/out timeout -k 10 900 sh "$T/$s/test.sh" > "$RUNW/$s.txt" 2>&1
  echo "$? $(($(date +%s) - a))" > "$RUNW/$s.rc"
  exit 0
fi

MUTATIONS='' CHANGED='' UPDATE='' J=6 SUITES=''
while [ $# -gt 0 ]; do
  case $1 in
  --mutations) MUTATIONS=1 ;;
  --changed) MUTATIONS=1 CHANGED=1 ;;
  --update) UPDATE=1 ;;
  -j) J=$2; shift ;;
  -*) sed -n '2,/^T=/p' "$0" | sed '$d' >&2; exit 2 ;;
  *) SUITES="$SUITES $1" ;;
  esac
  shift
done
if [ -z "$SUITES" ]; then
  for f in "$T"/*/test.sh; do SUITES="$SUITES $(basename "$(dirname "$f")")"; done
fi
for s in $SUITES; do
  [ -f "$T/$s/test.sh" ] || { echo "run.sh: no suite $s (tests/$s/test.sh)" >&2; exit 2; }
done
# (BASE checked before the suites run)
if [ -n "$CHANGED" ]; then
  if [ -n "${BASE:-}" ]; then
    base=$(git -C "$R" rev-parse --verify --quiet "$BASE^{commit}") ||
      { echo "run.sh: BASE=$BASE is no commit" >&2; exit 2; }
  else
    base=$(git -C "$R" merge-base main HEAD) || exit 1
  fi
fi

MAX_SHELLS=${MAX_SHELLS:-$(nproc)}
case $MAX_SHELLS in
'' | *[!0-9]*) MAX_SHELLS=0 ;;
esac
[ "$MAX_SHELLS" -ge 1 ] || { echo "run.sh: MAX_SHELLS must be a number of suites, 1 or more" >&2; exit 2; }
RUNW=${W:-$(mktemp -d "${TMPDIR:-/tmp}/myelin-tests.XXXXXX")}
mkdir -p "$RUNW"
RUNW=$(cd "$RUNW" && pwd)
case "$RUNW/" in "$R"/*) echo "run.sh: W=$RUNW is inside the repo" >&2; exit 2 ;; esac
P=${P:-$(nix build "path:$R#default" --no-link --print-out-paths)} || exit 1
for s in $SUITES; do
  if grep -q '^# needs: .*gallery' "$T/$s/test.sh"; then
    G=${G:-$(nix build "path:$R#gallery.configOffscreen" --no-link --print-out-paths)} || exit 1
  fi
done
# dbus and nss_wrapper: fakes/dbus.sh, nss.sh
DBUS=${DBUS:-$(nix build --inputs-from "path:$R" "nixpkgs#dbus.out" --no-link --print-out-paths)} || exit 1
NSSW=${NSSW:-$(nix build --inputs-from "path:$R" "nixpkgs#nss_wrapper.out" --no-link --print-out-paths)} || exit 1
# glib's gdbus: a D-Bus client
GLIB=${GLIB:-$(nix build --inputs-from "path:$R" "nixpkgs#glib.bin" --no-link --print-out-paths)} || exit 1
export P G R RUNW UPDATE DBUS NSSW GLIB

now() { date +%s; }
alone() { grep -q '^# needs: .*alone' "$T/$1/test.sh"; }
t0=$(now)
for s in $SUITES; do alone "$s" || echo "$s"; done | xargs -r -P "$MAX_SHELLS" -n 1 sh "$0" --suite
for s in $SUITES; do ! alone "$s" || sh "$0" --suite "$s"; done
failed=0
for s in $SUITES; do
  read -r rc secs < "$RUNW/$s.rc"
  grep '^FAIL ' "$RUNW/$s/out/result.txt" 2> /dev/null | head -n 20
  line=$(tail -n 1 "$RUNW/$s/out/result.txt" 2> /dev/null)
  case $line in "$s: "*) ;; *) line="$s: no result (exit $rc; see $RUNW/$s.txt)" ;; esac
  echo "$line (${secs} s)"
  [ "$rc" = 0 ] || failed=1
done
echo "suites: $(($(now) - t0)) s, $( [ "$failed" = 0 ] && echo ok || echo FAILED ); logs in $RUNW"

if [ -n "$MUTATIONS" ]; then
  if [ "$failed" != 0 ]; then
    echo "mutations: not run (a suite fails without them)"
    MUTATIONS=
  fi
fi
if [ -n "$MUTATIONS" ]; then
  CH=
  if [ -n "$CHANGED" ]; then
    CH=$({ git -C "$R" diff --name-only "$base"; git -C "$R" ls-files --others --exclude-standard; } | sort -u)
  fi
  t1=$(now)
  for s in $SUITES; do
    [ -f "$T/$s/mutations.json" ] || continue
    # (word splitting of $CH: repo paths have no spaces)
    # shellcheck disable=SC2086
    python3 -B "$T/lib/mut.py" list "$T/$s/mutations.json" $CH | sed "s/^/$s /"
  done > "$RUNW/mutants.txt"
  n=$(wc -l < "$RUNW/mutants.txt")
  # A batch whose control fails under the load has its catches counted as
  # suspect (they may be the load's)
  while read -r s m; do alone "$s" || echo "$s $m"; done < "$RUNW/mutants.txt" |
    xargs -r -P "$J" -L 1 sh "$0" --mutant > "$RUNW/mutations.txt"
  for s in $SUITES; do
    alone "$s" || continue
    grep "^$s " "$RUNW/mutants.txt" | cut -d ' ' -f 2 | xargs -r -n 2 | {
      b=0
      while read -r m1 m2; do
        b=$((b + 1))
        out=$({ echo "$s control-$b"; echo "$s $m1"; [ -z "$m2" ] || echo "$s $m2"; } |
          xargs -L 1 -P 3 sh "$0" --mutant)
        if echo "$out" | grep -q " control-$b: FAILED"; then
          echo "$out" | sed "s/: caught (.*/: SUSPECT (caught beside control-$b, which failed)/"
        else
          echo "$out"
        fi
      done
    } >> "$RUNW/mutations.txt"
  done
  sort "$RUNW/mutations.txt" | grep -v ': caught\| control-[0-9]*: passed'
  caught=$(grep -c ': caught' "$RUNW/mutations.txt")
  echo "mutations: $caught of $n caught, $(($(now) - t1)) s (all: $RUNW/mutations.txt)"
  [ "$caught" = "$n" ] || failed=1
fi
left=$(endstrays "$RUNW")
if [ -n "$left" ]; then
  echo "$left" | sed 's/^/FAIL left running: /'
  failed=1
fi
[ "$failed" = 0 ]
