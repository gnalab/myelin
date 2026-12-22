# shellcheck shell=sh
# tests/lib/secrets.sh: sourced after report.sh. A secret a test typed or
# fed (a password, a token, a command typed with a leading space) must leave
# no trace: no log line, no file under the shell's state or cache, no
# argument of a fake tool's call (the fakes log their argv to calls.log).
# secret_check <name> <secret> <file or folder...>: one PASS, or a FAIL
# naming every file that holds it; a FAIL for a path that doesn't exist or
# can't be read
secret_check() {
  name=$1 secret=$2
  shift 2
  [ -n "$secret" ] || { fail "$name" "empty secret (the check would match anything)"; return; }
  for path in "$@"; do
    [ -e "$path" ] || { fail "$name" "no $path (a check of nothing passes)"; return; }
  done
  err=$(mktemp "$W/grep.XXXXXX")
  hits=$(grep -rlF -- "$secret" "$@" 2> "$err")
  case $? in
  0) fail "$name: the secret left a trace" "$(printf '%s\n' "$hits" | tr '\n' ' ')" ;;
  1) pass "$name: the secret is in no log, state, cache or argv" ;;
  *) fail "$name" "grep failed: $(head -n 1 "$err")" ;;
  esac
  rm -f "$err"
}
