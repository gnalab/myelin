# shellcheck shell=sh
# tests/lib/shell.sh: sourced after env.sh. Configs to run and the shells
# that run them.
#   launcher            $W/myelin: the package's launcher with the fakes first
#   shellcopy <out>     the installed shell, offscreen (nix/boot-check/offscreen.py)
#   pkgcopy <out>       a writable copy of the installed shell (share/myelin)
#   lightcopy <out> [shell dir]  the settings check's light config (Settings,
#                       the registry, the manifests: nix/settings-check/config.sh)
#                       of the installed shell, or of a copy made before
#   cfgcopy <out> <qml> [splice]  the gallery's offscreen config ($G) with
#                       <qml> as shell.qml, or with "splice": <qml>'s block cut
#                       into the gallery shell before its last brace, its
#                       import lines to the shell's
#   testlib <cfg>       lib/Runner.qml and GalleryRunner.qml into
#                       <cfg>/testlib (import qs.testlib)
#   galleryqml <cfg> <qml> [module...]  cfgcopy's splice of <qml> and the
#                       testlib; `import <module>` for each, then qs.testlib,
#                       after the shell's qs.widgets
#   galleryrun <name> <cfg> <log> <secs>  the gallery config held (no walk)
#                       in home $H with empty settings, to its DONE; the log
#                       into result.txt as <name>'s (qmllog)
#   edit <file> <old> <new>   a test's own change of a copy: <old> exactly
#                       once, else the setup fails (exit 2)
#   launch <cfg> <log> [VAR=value...]   starts a shell in home $H; QS_PID
#                       ($QS_ARGS: more quickshell options, e.g. --log-times)
#   wait_ready          until the log says "Configuration Loaded" and `ipc show` answers
#   poll <secs> <command...>  until the command succeeds (every 0.1 s)
#   ipc <args...>       `ipc -p <cfg> <args>` against the last launched shell
#   settings <json>     writes the user's settings.json and reloads it over IPC
#   stop                ends the last launched shell and its processes (and waits)
#   runqml <cfg> <log> <timeout s> [VAR=value...]   a Runner test to its DONE
#                       (or to a line matching $DONE_RE)
# Every copy gets the mutation $MUT (mut.py), where its files are.

# The launcher prefixes the package's tools (packaging/myelin.in), which would
# shadow a fake of the same name: the copy puts the fakes back in front just
# before exec. TEST_PATH (an inhome assignment) replaces the whole PATH, the
# package's tools left out (a test of a missing tool).
launcher() {
  sed -e "s|^exec |PATH=\"\${TEST_PATH:-$FAKEBIN\${EXTRA_FAKES:+:\$EXTRA_FAKES}:\$PATH}\"; export PATH\nexec |" "$P/bin/myelin" > "$W/myelin.t"
  grep -q "^PATH=\"\${TEST_PATH:-$FAKEBIN" "$W/myelin.t" || { echo "shell.sh: no exec line in $P/bin/myelin" >&2; exit 2; }
  chmod +x "$W/myelin.t"
  mv "$W/myelin.t" "$W/myelin"
  QS=$W/myelin
}

# mutate <dir>: the mutation $MUT on a copy (a no-op without MUT); records
# what it applied in $W/mut-applied
mutate() {
  [ -n "${MUT:-}" ] || return 0
  "$PY" -B "$T/lib/mut.py" apply "$T/$SUITE/mutations.json" "$MUT" "$1" >> "$W/mut-applied" || exit 3
}

shellcopy() {
  rm -rf "${1:?}"
  "$PY" -B "$R/nix/boot-check/offscreen.py" "$P/share/myelin" "$1" || exit 2
  mutate "$1"
}

# (a copy given as [shell dir] is mutated already)
lightcopy() {
  rm -rf "${1:?}"
  sh "$R/nix/settings-check/config.sh" "${2:-$P/share/myelin}" "$1" > /dev/null || exit 2
  chmod -R u+w "$1"
  [ -n "${2:-}" ] || mutate "$1"
}

pkgcopy() {
  rm -rf "${1:?}"
  cp -r "$P/share/myelin" "$1"
  chmod -R u+w "$1"
  mutate "$1"
}

cfgcopy() {
  : "${G:?cfgcopy needs G, the offscreen config of the gallery (run.sh builds it for a suite that says so)}"
  rm -rf "${1:?}"
  cp -r "$G" "$1"
  chmod -R u+w "$1"
  if [ "${3:-}" = splice ]; then
    "$PY" -B - "$1/shell.qml" "$2" <<'EOF' || exit 2
import sys
p, test = sys.argv[1:3]
lines = open(p).read().splitlines(keepends=True)
cut = open(test).read().splitlines(keepends=True)
# The test's own import lines join the shell's, after its last one
imports = [l for l in cut if l.startswith("import ") and l not in lines]
last = max(i for i, l in enumerate(lines) if l.startswith("import "))
lines[last + 1:last + 1] = imports
s = "".join(lines)
i = s.rstrip().rfind("}")
open(p, "w").write(s[:i] + "".join(l for l in cut if not l.startswith("import ")) + "\n}\n")
EOF
  else
    cp "$2" "$1/shell.qml"
  fi
  mutate "$1"
}

# (copies out of the store keep their read-only modes: made writable)
testlib() {
  mkdir -p "$1/testlib"
  cp "$T/lib/Runner.qml" "$T/lib/GalleryRunner.qml" "$1/testlib/"
  chmod u+w "$1/testlib/Runner.qml" "$1/testlib/GalleryRunner.qml"
}

# (gq_ names: a function's variables are its caller's too, e.g. a test.sh's m)
galleryqml() {
  gq_cfg=$1 gq_qml=$2
  shift 2
  cfgcopy "$gq_cfg" "$gq_qml" splice
  testlib "$gq_cfg"
  gq_imports=
  for gq_mod in "$@" qs.testlib; do
    gq_imports="${gq_imports}import $gq_mod
"
  done
  edit "$gq_cfg/shell.qml" "import qs.widgets
" "import qs.widgets
$gq_imports"
}

galleryrun() {
  echo '{}' > "$H/config/myelin/settings.json"
  runqml "$2" "$3" "$4" GALLERY_HOLD=1 FONTCONFIG_FILE="$2/fonts.conf"
  qmllog "$1" "$3"
}

edit() {
  "$PY" -B - "$@" << 'EOF' || exit 2
import sys
p, old, new = sys.argv[1:4]
s = open(p).read()
if s.count(old) != 1:
    sys.exit(f"edit: {p} has {s.count(old)} matches (want 1) of {old[:80]!r}")
open(p, "w").write(s.replace(old, new))
EOF
}

# (QS_PID is quickshell's own pid: inhome execs)
launch() {
  CFG=$1 LOG=$2
  shift 2
  # (QS_ARGS: options, split on purpose)
  # shellcheck disable=SC2086
  (inhome "$@" "$QS" ${QS_ARGS:-} -p "$CFG") > "$LOG" 2>&1 &
  QS_PID=$!
}


ipc() {
  (inhome "$TO" 10 "$QS" ipc -p "$CFG" "$@") 2>&1
}

# (up to 60 s; a shell that quit fails at once)
wait_ready() {
  i=0
  until grep -q 'Configuration Loaded' "$LOG" && ipc show 2> /dev/null | grep -q '^target '; do
    if ! kill -0 "$QS_PID" 2> /dev/null; then
      if grep -q 'Configuration Loaded' "$LOG"; then
        echo "FAIL $SUITE: the shell quit before it was ready (see $LOG)"
      else
        echo "FAIL $SUITE: LOAD the config did not load (see $LOG)"
      fi
      return 1
    fi
    i=$((i + 1))
    [ "$i" -lt 600 ] || { echo "FAIL $SUITE: the shell was not ready after 60 s (see $LOG)"; return 1; }
    sleep 0.1
  done
}

poll() {
  secs=$1
  shift
  i=0
  until "$@"; do
    i=$((i + 1))
    [ "$i" -lt $((secs * 10)) ] || return 1
    sleep 0.1
  done
}

# (replaced whole: the shell watches the file, and could read a half-written
# one as broken JSON)
settings() {
  printf '%s\n' "$1" > "$H/config/myelin/settings.json.t"
  mv "$H/config/myelin/settings.json.t" "$H/config/myelin/settings.json"
  ipc call settings reload > /dev/null
}

# (a killed shell leaves its processes running: they are killed too)
stop() {
  kill -STOP "$QS_PID" 2> /dev/null
  below=$(below "$QS_PID")
  kill "$QS_PID" 2> /dev/null
  kill -CONT "$QS_PID" 2> /dev/null
  wait "$QS_PID" 2> /dev/null
  # shellcheck disable=SC2086
  [ -z "$below" ] || kill $below 2> /dev/null
  return 0
}

# below <pid>: the pids of the processes under <pid>, at any depth
below() {
  sed -n 's/^\([0-9]*\) (.*) [A-Za-z] \([0-9]*\) .*/\2 \1/p' /proc/[0-9]*/stat 2> /dev/null |
    awk -v top="$1" '{ kids[$1] = kids[$1] " " $2 }
      END { n = split(kids[top], q, " "); for (i = 1; i <= n; i++) { print q[i]; m = split(kids[q[i]], r, " "); for (j = 1; j <= m; j++) q[++n] = r[j] } }'
}

# (stops at DONE, the timeout or the shell's exit; report.sh reports a
# missing DONE)
runqml() {
  cfg=$1 log=$2 secs=$3
  shift 3
  launch "$cfg" "$log" "$@"
  i=0
  while kill -0 "$QS_PID" 2> /dev/null; do
    grep -qE "${DONE_RE:-DONE [0-9]+ [0-9]+\$}" "$log" 2> /dev/null && break
    i=$((i + 1))
    [ "$i" -lt $((secs * 10)) ] || { echo "TIMEOUT after ${secs} s" >> "$log"; break; }
    sleep 0.1
  done
  stop
}

launcher
