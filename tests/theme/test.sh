#!/bin/sh
# The theme suite: Theme's colours in an offscreen copy of the installed shell
# with theme.qml as shell.qml (THEME_PHASE picks its steps):
#   gnome     theme.source "gnome": every colour Theme has, for theme.mode
#             auto, dark and light, GNOME's color-scheme unset, "default",
#             "prefer-dark" and "prefer-light" and every accent (unset and an
#             unknown name too), the same as gnome.txt; a second pass with
#             theme.accent, theme.scheme and theme.contrast changed gives the
#             same colours
#   material  theme.source "custom" and "wallpaper" over the fake matugen
#             (fakes/bin/fake as matugen, its plans from this file): no run
#             and no state file while the source is "gnome"; a run's
#             arguments (own --config, --source-color-index 0 for an image,
#             --type, --contrast=, never --mode); Theme's roles from the
#             scheme for the style; a style change starts no run; changes in
#             one moment start one run; the scheme kept in
#             <state>/theme/scheme.json (folder 700); exit 1, a panic (101)
#             and output that isn't a scheme: GNOME's roles and one warning
#             each, its line without colour codes; no wallpaper: no run
#   cache     theme.source "custom" with <state>/theme/scheme.json there: its
#             roles at once, before the run that follows ends
T=$(cd "$(dirname "$0")/.." && pwd)
export SUITE=theme
. "$T/lib/suite.sh"
PHASES=${PHASES:-gnome material cache}
# The warnings the material phase provokes
ALLOW=' theme: matugen '

CFG=$W/cfg
shellcopy "$CFG"
cp "$S/theme.qml" "$CFG/shell.qml"
chmod u+w "$CFG/shell.qml"
testlib "$CFG"

# One shell of the phase over the fake matugen alone (no dconf: GnomeTheme's
# keys are the test's), its plans and the schemes in $wd/fake
phase() {
  ph=$1 wd=$W/$1
  rm -rf "$wd"
  mkdir -p "$wd/bin" "$wd/fake"
  ln -s "$FAKEBIN/matugen" "$wd/bin/matugen"
  cp "$S/scheme-a.json" "$S/scheme-b.json" "$wd/fake/"
  newhome "$W/h-$ph"
  case $ph in
  material) plans_material "$wd/fake" ;;
  cache) plans_cache "$wd/fake" "$H" ;;
  esac
  runqml "$CFG" "$OUT/$ph.log" 90 THEME_PHASE="$ph" FAKEDIR="$wd/fake" \
    TEST_PATH="$wd/bin:$(dirname "$(command -v sh)"):$(dirname "$(command -v cat)")"
  qmllog "$ph" "$OUT/$ph.log"
  [ "$ph" = material ] || return 0
  expect "material: one warning per failure, without colour codes" "$(sed -n 's/.*qml: \(theme: matugen .*\)$/\1/p' "$OUT/$ph.log")" \
    "theme: matugen failed for /walls/missing.png (exit code 1: Failed to get source color.); using GNOME's colours
theme: matugen failed for /walls/odd.avif (exit code 101: The application panicked (crashed).); using GNOME's colours
theme: matugen failed for #3584e4 (no colour scheme in its output); using GNOME's colours"
  expect "material: the state folder 700" "$(stat -c %a "$H/state/myelin/theme")" 700
}

# The fake's runs in order: each writes its arguments to matugen.args.<run>,
# then answers
plans_material() {
  args='printf "%s\n" "$@" > "$FAKEDIR/matugen.args.$c"'
  cat > "$1/matugen.plan" << EOF
$args; cat "\$FAKEDIR/scheme-a.json"
$args; cat "\$FAKEDIR/scheme-a.json"
$args; cat "\$FAKEDIR/scheme-b.json"
$args; printf '\033[91mError:\033[0m \n   0: \033[91mFailed to get source color.\033[0m\n   1: \033[91mCould not get source color from image\033[0m\n' >&2; exit 1
$args; printf '\033[31mThe application panicked (crashed).\033[0m\nMessage:  \033[36mbad image\033[0m\n' >&2; exit 101
$args; echo 'not a scheme'
$args; cat "\$FAKEDIR/scheme-a.json"
EOF
}

# The cache: scheme-b's roles for the inputs of the settings; the run after
# it answers scheme-a, slowly
plans_cache() {
  printf '%s\n' 'sleep 2; cat "$FAKEDIR/scheme-a.json"' > "$1/matugen.plan"
  mkdir -p "$2/state/myelin/theme"
  "$PY" -B - "$S/scheme-b.json" "$2/state/myelin/theme/scheme.json" << 'EOF'
import json, sys
src, out = sys.argv[1:3]
c = json.load(open(src))["colors"]
inputs = {"source": "custom", "seed": "#3584e4", "scheme": "scheme-tonal-spot", "contrast": 0}
json.dump({"inputs": inputs, **{m: {k: v[m]["color"] for k, v in c.items()} for m in ("dark", "light")}}, open(out, "w"))
EOF
  echo '{ "theme": { "source": "custom" } }' > "$2/config/myelin/settings.json"
}

gnome() {
  phase gnome
  sed -n 's/.*qml: COLOUR \(.*\)$/\1/p' "$OUT/gnome.log" > "$OUT/gnome.txt"
  if [ -n "${UPDATE:-}" ]; then
    grep -v '^keys ' "$OUT/gnome.txt" > "$S/gnome.txt" && pass "theme: gnome.txt written"
    return
  fi
  expect "gnome: colours like gnome.txt" "$(grep -v '^keys ' "$OUT/gnome.txt" | diff "$S/gnome.txt" - | head -n 4)" ""
  if grep -q '^keys ' "$OUT/gnome.txt"; then
    expect "gnome: theme.accent, theme.scheme and theme.contrast change nothing" \
      "$(sed -n 's/^keys //p' "$OUT/gnome.txt" | diff "$S/gnome.txt" - | head -n 4)" ""
  fi
}

for ph in $PHASES; do
  case $ph in
  gnome) job gnome gnome ;;
  material | cache) job "$ph" phase "$ph" ;;
  *) fail "theme: phase $ph" "no such phase" ;;
  esac
done
summary
