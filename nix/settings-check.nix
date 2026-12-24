# The settings file the Nix modules write, checked at build time by myelin's own Settings.qml: quickshell
# runs offscreen with only that singleton, its registry (tools/settings-check/config.sh) and
# tools/settings-check/shell.qml. An unknown key, a bad value or a module key breaking the key rules fails
# the build; a name in an id list nothing has is only printed. Output: the checked JSON. Build sandbox.
{
  pkgs,
  # The package whose Settings.qml, registry and quickshell check the file
  myelin,
  settings,
}:

let
  json = (pkgs.formats.json { }).generate "myelin-settings-unchecked.json" settings;
in
pkgs.runCommand "myelin-settings.json" { } ''
  # All folders in TMPDIR; XDG_CONFIG_DIRS is an empty folder, so no system file joins in
  export HOME=$TMPDIR/home XDG_CONFIG_HOME=$TMPDIR/config XDG_CONFIG_DIRS=$TMPDIR/xdg \
    XDG_STATE_HOME=$TMPDIR/state XDG_CACHE_HOME=$TMPDIR/cache XDG_DATA_HOME=$TMPDIR/data \
    XDG_RUNTIME_DIR=$TMPDIR/run QT_QPA_PLATFORM=offscreen LC_ALL=C.UTF-8 \
    MYELIN_SETTINGS_CHECK=${json} MYELIN_SETTINGS_RESULT=$TMPDIR/problems
  mkdir -p "$HOME" "$XDG_CONFIG_HOME" "$XDG_CONFIG_DIRS" "$XDG_STATE_HOME" "$XDG_CACHE_HOME" \
    "$XDG_DATA_HOME" "$XDG_RUNTIME_DIR"
  chmod 700 "$XDG_RUNTIME_DIR"
  sh ${../tools/settings-check/config.sh} ${myelin}/share/myelin cfg
  cp ${../tools/settings-check/shell.qml} cfg/shell.qml

  status=0
  timeout 60 ${pkgs.lib.getExe myelin} -p "$PWD/cfg" > check.log 2>&1 || status=$?
  if [ "$(head -n 1 "$MYELIN_SETTINGS_RESULT" 2>/dev/null)" != checked ]; then
    echo "myelin: the settings check did not run (exit $status):" >&2
    cat check.log >&2
    exit 1
  fi
  lines() { sed -n "s/^$1: /  /p" "$MYELIN_SETTINGS_RESULT"; }
  if grep -q '^warning: ' "$MYELIN_SETTINGS_RESULT"; then
    echo "myelin: warning: programs.myelin.settings names what this myelin doesn't have (left out):" >&2
    lines warning >&2
  fi
  failed=
  if grep -q '^module: ' "$MYELIN_SETTINGS_RESULT"; then
    echo "myelin: the package's settings keys (core or a module's) break the key rules:" >&2
    lines module >&2
    failed=1
  fi
  if grep -q '^problem: ' "$MYELIN_SETTINGS_RESULT"; then
    echo "myelin: programs.myelin.settings has problems:" >&2
    lines problem >&2
    failed=1
  fi
  [ -z "$failed" ] || exit 1
  cp ${json} $out
''
