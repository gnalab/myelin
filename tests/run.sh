#!/bin/sh
# sh tests/run.sh [options] [suite...]: the test suites (tests/<suite>/test.sh),
# all at once, then a summary; exits non-zero when any suite fails or a
# process the run started (one with the work folder in its arguments) still
# runs at the end.
#   suite...      only these (default: every folder of tests/ with a test.sh)
#   --mutations   then each suite's mutations (tests/<suite>/mutations.json),
#                 -j at once: every one must make its suite fail ("caught")
#   --changed     the mutations of the files changed since this branch left
#                 main (git diff against the merge base, untracked files
#                 too) after the suites; implies --mutations
#   --update      suites rewrite their golden files instead of comparing
#   -j N          mutations at once (default 6)
# Builds the package (and the gallery's offscreen config, for a suite whose
# test.sh says "# needs: gallery") once and hands the store paths to the
# suites (P, G; DBUS and NSSW, the dbus and nss_wrapper packages, too); ones
# set from outside are used as they are (the flake check's tests-*
# derivations do). Work folder: $W, else a new one under
# ${TMPDIR:-/tmp}, printed at the end (logs per suite in <suite>/out/).
T=$(cd "$(dirname "$0")" && pwd)
R=$(cd "$T/.." && pwd)

# One mutation of one suite (run.sh calls itself with it, -j at once):
# prints "<suite> <name>: caught (n fail) | MISSED | NOT APPLIED (...) |
# load error" (a config of the suite didn't load: the mutation broke the
# code, so the fails it caused say nothing of the tests)
if [ "${1:-}" = --mutant ]; then
  s=$2 m=$3 MW=$RUNW/mut/$s-$m
  rm -rf "$MW"; mkdir -p "$MW"
  W=$MW OUT=$MW/out MUT=$m timeout -k 10 600 sh "$T/$s/test.sh" > "$MW/run.txt" 2>&1
  rc=$?
  fails=$(grep -c '^FAIL ' "$MW/out/result.txt" 2> /dev/null)
  if grep -q '^NOT APPLIED' "$MW/mut-applied" 2> /dev/null; then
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

MUTATIONS= CHANGED= UPDATE= J=6 SUITES=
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
# dbus and nss_wrapper for the suites that start a private bus or need a
# passwd entry (fakes/dbus.sh, nss.sh), from the flake's nixpkgs
DBUS=${DBUS:-$(nix build --inputs-from "path:$R" "nixpkgs#dbus.out" --no-link --print-out-paths)} || exit 1
NSSW=${NSSW:-$(nix build --inputs-from "path:$R" "nixpkgs#nss_wrapper.out" --no-link --print-out-paths)} || exit 1
export P G R RUNW UPDATE DBUS NSSW

now() { date +%s; }
t0=$(now)
for s in $SUITES; do
  (
    a=$(now)
    W=$RUNW/$s OUT=$RUNW/$s/out timeout -k 10 900 sh "$T/$s/test.sh" > "$RUNW/$s.txt" 2>&1
    echo "$? $(($(now) - a))" > "$RUNW/$s.rc"
  ) &
done
wait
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
    base=$(git -C "$R" merge-base main HEAD) || exit 1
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
  xargs -r -P "$J" -L 1 sh "$0" --mutant < "$RUNW/mutants.txt" > "$RUNW/mutations.txt"
  sort "$RUNW/mutations.txt" | grep -v ': caught'
  caught=$(grep -c ': caught' "$RUNW/mutations.txt")
  echo "mutations: $caught of $n caught, $(($(now) - t1)) s (all: $RUNW/mutations.txt)"
  [ "$caught" = "$n" ] || failed=1
fi
# Nothing a run started may outlive it: a process with the work folder in its
# arguments is a shell a test didn't stop (each suite checks its own too)
left=$(pgrep -f "$RUNW/")
if [ -n "$left" ]; then
  for pid in $left; do
    echo "FAIL left running: $(tr '\0' ' ' < "/proc/$pid/cmdline" 2> /dev/null | cut -c 1-200)"
    kill "$pid" 2> /dev/null
  done
  failed=1
fi
[ "$failed" = 0 ]
