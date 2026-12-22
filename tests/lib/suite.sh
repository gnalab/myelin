# tests/lib/suite.sh: sourced first by a suite's test.sh (`. "$T/lib/suite.sh"
# <suite>`, T the tests folder). S, the suite's folder; env.sh, shell.sh and
# report.sh sourced; the run's runtime folders removed on exit; an empty
# $OUT/result.txt.
S=$T/$1
. "$T/lib/env.sh" "$1"
. "$T/lib/shell.sh"
. "$T/lib/report.sh"
trap cleanup EXIT
: > "$OUT/result.txt"
