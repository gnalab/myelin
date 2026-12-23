# shellcheck shell=sh
# tests/lib/shellenv.sh, sourced by nix/boot-check.nix and tests/lib: a test shell's environment and
# what in its log fails it.
# shell_env <home folder> <runtime folder>: exports XDG folders under <home folder>, the runtime folder
# (short: an IPC socket path has at most 108 bytes), offscreen software rendering, no D-Bus
shell_env() {
  export HOME="$1/home" XDG_CONFIG_HOME="$1/config" XDG_CONFIG_DIRS="$1/xdg" XDG_STATE_HOME="$1/state" \
    XDG_CACHE_HOME="$1/cache" XDG_DATA_HOME="$1/data" XDG_RUNTIME_DIR="$2" QT_QPA_PLATFORM=offscreen \
    QT_QUICK_BACKEND=software LC_ALL=C.UTF-8 NO_COLOR=1 DBUS_SYSTEM_BUS_ADDRESS=unix:path=/nonexistent \
    DBUS_SESSION_BUS_ADDRESS=unix:path=/nonexistent
}
# A log line matching this (extended regex) fails the run: QML errors, binding loops, missing types,
# registry/view ("island: ") and settings problems, an IPC target declared twice ("will not be used")
# shellcheck disable=SC2034
SHELL_FAILS='TypeError|ReferenceError|Binding loop|is not a type|failed to load|Failed to load| island: | settings: |will not be used'
