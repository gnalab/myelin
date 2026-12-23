# shellcheck shell=sh
# tests/lib/suite.sh, sourced first by a test.sh (`export SUITE=<suite>; . "$T/lib/suite.sh"`): sets S
# (the suite folder), sources env.sh, shell.sh and report.sh, removes runtime folders on exit, empties
# $OUT/result.txt.
# shellcheck disable=SC2034
S=$T/${SUITE:?set SUITE=<suite> before sourcing suite.sh}
. "$T/lib/env.sh"
. "$T/lib/shell.sh"
. "$T/lib/report.sh"
trap cleanup EXIT
: > "$OUT/result.txt"
