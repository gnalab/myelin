# A boot of a build of the package (the modules-* checks): its launcher starts the installed shell offscreen
# (software renderer, FloatingWindows via tests/lib/offscreen.py), no D-Bus, no Wayland, the settings file
# only when given. Each IPC call must give its fixed answer; fails on a log line matching SHELL_FAILS
# (tests/lib/shellenv.sh). Runs in the build sandbox.
{
  pkgs,
  name,
  myelin,
  # The IPC targets `ipc show` must list (any order)
  targets,
  # { call = [ "<target>" "<function>" args... ]; answer = "..."; } (an answer's tabs as "|")
  calls,
  # The user's settings file as an attribute set, or null for none
  settings ? null,
}:

let
  inherit (pkgs) lib;
  myelinExe = lib.getExe myelin;
  settingsFile = (pkgs.formats.json { }).generate "myelin-boot-settings.json" settings;
  expected = pkgs.writeText "myelin-boot-expected" (
    lib.concatMapStrings (c: "${lib.concatStringsSep " " c.call}\n${c.answer}\n") calls
    + "targets\n${lib.concatStringsSep " " (lib.sort lib.lessThan targets)}\n"
  );
in
pkgs.runCommand name { nativeBuildInputs = [ pkgs.python3 ]; } ''
  # Every folder quickshell or the shell touches lives in the build's TMPDIR
  . ${../tests/lib/shellenv.sh}
  shell_env "$TMPDIR" "$TMPDIR/r"
  mkdir -p "$HOME" "$XDG_CONFIG_HOME" "$XDG_CONFIG_DIRS" "$XDG_STATE_HOME" "$XDG_CACHE_HOME" \
    "$XDG_DATA_HOME" "$XDG_RUNTIME_DIR"
  chmod 700 "$XDG_RUNTIME_DIR"
  ${lib.optionalString (settings != null) ''
    mkdir -p "$XDG_CONFIG_HOME/myelin"
    cp ${settingsFile} "$XDG_CONFIG_HOME/myelin/settings.json"
  ''}
  python3 ${../tests/lib/offscreen.py} ${myelin}/share/myelin cfg

  ${myelinExe} -p "$PWD/cfg" > boot.log 2>&1 &
  pid=$!
  ipc() { ${myelinExe} ipc -p "$PWD/cfg" "$@" 2> /dev/null; }
  # The shell's log, then why it failed (the last lines Nix shows)
  fail() {
    echo "myelin: the shell's log:" >&2
    cat boot.log >&2
    echo "myelin: the boot check failed: $1" >&2
    [ ! -s why ] || cat why >&2
    kill "$pid" 2> /dev/null || true
    exit 1
  }
  # Up to 60 s, every 0.25 s
  waitFor() {
    i=0
    until "$@"; do
      kill -0 "$pid" 2> /dev/null || fail "the shell quit"
      i=$((i + 1))
      [ "$i" -lt 240 ] || fail "timed out waiting for: $*"
      sleep 0.25
    done
  }
  waitFor grep -q 'Configuration Loaded' boot.log
  waitFor ipc call island get > /dev/null
  # Warnings deferred past the load (Qt.callLater) come in this second
  sleep 1

  : > got
  ${lib.concatMapStrings (c: ''
    echo ${lib.escapeShellArgs c.call} >> got
    ipc call ${lib.escapeShellArgs c.call} | tr '\t' '|' >> got
  '') calls}
  echo targets >> got
  ipc show | sed -n 's/^target \([^ ]*\).*/\1/p' | sort | tr '\n' ' ' | sed 's/ $//' >> got
  echo >> got
  kill -0 "$pid" 2> /dev/null || fail "the shell quit"
  kill "$pid"
  wait "$pid" || true

  if ! diff -u ${expected} got > why; then
    fail "the IPC answers differ (- expected, + got):"
  fi
  if grep -E "$SHELL_FAILS" boot.log > why; then
    fail "the log has problems:"
  fi
  cp boot.log $out
''
