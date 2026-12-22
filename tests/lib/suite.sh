# shellcheck shell=sh
# tests/lib/suite.sh: sourced first by a suite's test.sh (`export SUITE=<suite>`,
# then `. "$T/lib/suite.sh"`, T the tests folder). S, the suite's folder; env.sh,
# shell.sh and report.sh sourced; the run's runtime folders removed on exit; an
# empty $OUT/result.txt.
# (S: read by the suite's test.sh)
# shellcheck disable=SC2034
S=$T/${SUITE:?set SUITE=<suite> before sourcing suite.sh}
. "$T/lib/env.sh"
. "$T/lib/shell.sh"
. "$T/lib/report.sh"
trap cleanup EXIT
: > "$OUT/result.txt"
