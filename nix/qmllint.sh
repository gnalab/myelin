#!/usr/bin/env bash
# Lint the config the way quickshell resolves it: every directory under the
# config root is the module `qs.<dir>`, and files with `pragma Singleton` are
# singletons. Builds that module tree with qmldir files in a temp dir and runs
# qmllint on it. First checks that no module or view reads a setting by its
# string path and that every file says `pragma ComponentBehavior: Bound`.
#
# Usage: qmllint.sh <config dir> <qml import dir>...
set -euo pipefail

src=$(realpath "$1")
shift
imports=()
for dir in "$@"; do imports+=(-I "$dir"); done
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

cp -r "$src" "$tmp/qs"
chmod -R u+w "$tmp/qs"

# Views and modules read a setting one way, Settings.values.<key path>; the
# string path (Settings.valueAt) is the settings page's (SettingsView,
# SettingsRow), IPC's and the tests'
if [ -d "$src/modules" ] || [ -d "$src/island/views" ]; then
  reads=$(find "$src/modules" "$src/island/views" -name '*.qml' -o -name '*.js' 2>/dev/null \
    | grep -vE '/island/views/Settings(View|Row)\.qml$' | sort | xargs -r grep -nE '\bvalueAt\(' || true)
  if [ -n "$reads" ]; then
    echo "${reads//"$src/"/shell/}" | sed 's/$/: read Settings.values.<key path>, not valueAt()/'
    exit 1
  fi
fi

# Every file says `pragma ComponentBehavior: Bound`: its delegates and inline
# components read the file's ids, and model data through required properties
missing=$(find "$src" -name '*.qml' | sort | xargs -r grep -L '^pragma ComponentBehavior: Bound$' || true)
if [ -n "$missing" ]; then
  echo "${missing//"$src/"/shell/}" | sed 's/$/: add pragma ComponentBehavior: Bound/'
  exit 1
fi

find "$tmp/qs" -type d | while read -r dir; do
  rel=${dir#"$tmp/"}
  {
    echo "module ${rel//\//.}"
    for f in "$dir"/*.qml; do
      [ -e "$f" ] || continue
      name=$(basename "$f" .qml)
      if grep -q '^pragma Singleton' "$f"; then
        echo "singleton $name 1.0 $name.qml"
      else
        echo "$name 1.0 $name.qml"
      fi
    done
  } > "$dir/qmldir"
done

# Absolute paths: with relative ones qmllint misses the qmldir singletons.
# Output is mapped back to paths in the repo. A module's gallery fixtures
# (modules/<name>/gallery/) are left out: they need the gallery's services,
# and the gallery's config, which has them in place, is linted too.
mapfile -t files < <(find "$tmp/qs" -name '*.qml' -not -path "$tmp/qs/modules/*/gallery/*" | sort)
qmllint --max-warnings 0 -I "$tmp" "${imports[@]}" "${files[@]}" 2>&1 | sed "s|$tmp/qs/|shell/|g"
