# tests/lib/secrets.sh: sourced after report.sh. A secret a test typed or
# fed (a password, a token, a command typed with a leading space) must leave
# no trace: no log line, no file under the shell's state or cache, no
# argument of a fake tool's call (the fakes log their argv to calls.log).
# secret_check <name> <secret> <file or folder...>: one PASS, or a FAIL
# naming every file that holds it
secret_check() {
  name=$1 secret=$2
  shift 2
  [ -n "$secret" ] || { fail "$name" "empty secret (the check would match anything)"; return; }
  hits=$(grep -rlF -- "$secret" "$@" 2> /dev/null | tr '\n' ' ')
  if [ -z "$hits" ]; then pass "$name: the secret is in no log, state, cache or argv"; else fail "$name: the secret left a trace" "$hits"; fi
}
