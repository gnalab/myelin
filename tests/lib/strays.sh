# shellcheck shell=sh
# tests/lib/strays.sh: sourced (report.sh, run.sh). What a run leaves running.
# strays <dir>: the pids of the processes still running from a run in <dir>:
# an argument starting with <dir>/ (or with it after = or :), as a shell
# has; or H or HOME in <dir>, as everything a shell started has (a tool
# keeps the home it was given, whatever it execs). Not this script, not a
# zombie (gone, its parent still to reap it).
strays() {
  re=$(printf '%s' "$1" | sed 's/[].[^$*\\]/\\&/g')
  {
    grep -lszE "^(H|HOME)=$re/" /proc/[0-9]*/environ
    grep -lszE "(^|[=:])$re/" /proc/[0-9]*/cmdline
  } 2> /dev/null | sed 's|^/proc/\([0-9]*\)/.*|\1|' | sort -un |
    while read -r p; do
      [ "$p" != "$$" ] || continue
      st=$(cat "/proc/$p/stat" 2> /dev/null) || continue
      # The fields after the command name (which may hold spaces): state first
      # shellcheck disable=SC2086
      set -- ${st##*) }
      [ "$1" = Z ] || echo "$p"
    done
}

# endstrays <dir>: ends each of strays <dir>, printing its command line
endstrays() {
  for p in $(strays "$1"); do
    printf '%s\n' "$(tr '\0' ' ' < "/proc/$p/cmdline" 2> /dev/null | cut -c 1-200)"
    kill "$p" 2> /dev/null
  done
}
