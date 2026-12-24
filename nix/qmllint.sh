#!/usr/bin/env bash
# Lints the config the way quickshell resolves it (every directory is module `qs.<dir>`, `pragma Singleton`
# files are singletons): builds that tree with qmldir files in a temp dir and runs qmllint. First checks the
# project's own rules below.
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

# Views and modules read a setting as Settings.values.<path>; Settings.valueAt is for the settings page,
# IPC and the tests
if [ -d "$src/modules" ] || [ -d "$src/island/views" ]; then
  reads=$(find "$src/modules" "$src/island/views" -name '*.qml' -o -name '*.js' 2>/dev/null \
    | grep -vE '/island/views/Settings(View|Row)\.qml$' | sort | xargs -r grep -nE '\bvalueAt\(' || true)
  if [ -n "$reads" ]; then
    echo "${reads//"$src/"/shell/}" | sed 's/$/: read Settings.values.<key path>, not valueAt()/'
    exit 1
  fi
fi

# Every file says `pragma ComponentBehavior: Bound`
missing=$(find "$src" -name '*.qml' | sort | xargs -r grep -L '^pragma ComponentBehavior: Bound$' || true)
if [ -n "$missing" ]; then
  echo "${missing//"$src/"/shell/}" | sed 's/$/: add pragma ComponentBehavior: Bound/'
  exit 1
fi

# The files outside a module's gallery/ (fixtures, in the gallery's copy only)
mapfile -t own < <(find "$src" -name '*.qml' -not -path '*/gallery/*' | sort)

# Quickshell imports a folder only when a scanned file imports it: only modulelist/ imports the modules,
# and every module folder is in modulelist/Modules.qml
leaks=$(printf '%s\n' "${own[@]}" | grep -v "^$src/modulelist/" | xargs -r grep -lE '^\s*import qs\.modules\.' || true)
if [ -n "$leaks" ]; then
  echo "${leaks//"$src/"/shell/}" | sed 's/$/: imports a module; only modulelist\/ does/'
  exit 1
fi
for m in "$src"/modules/*/Module.qml; do
  [ -e "$m" ] || continue
  name=$(basename "$(dirname "$m")")
  if ! grep -q "^import qs\.modules\.$name as " "$src/modulelist/Modules.qml"; then
    echo "shell/modules/$name: not in shell/modulelist/Modules.qml (add its import and its line)"
    exit 1
  fi
done

# One type per name: of two folders exporting one name the later import wins, silently (Module.qml and
# Main.qml are only imported under the module's qualifier)
dups=$(printf '%s\n' "${own[@]}" | xargs -rn1 basename | grep -vxE 'Module\.qml|Main\.qml' | sort | uniq -d)
if [ -n "$dups" ]; then
  echo "$dups" | sed 's/$/: more than one file of this name in shell\//'
  exit 1
fi

# One IpcHandler per target: Quickshell only warns and the second does nothing
dups=$(printf '%s\n' "${own[@]}" | xargs -r grep -hoE '^\s*target: "[^"]+"' | sed 's/^ *//' | sort | uniq -d)
if [ -n "$dups" ]; then
  echo "$dups" | sed 's/$/: more than one IpcHandler has this target/'
  exit 1
fi

# No layout in a view: views only place pieces, a shared piece gives sizes and gaps. A line fails for
# spacing, a margin or padding; a height or width that isn't a child's size, ListView.view.width or
# parent.width; a Layout's preferred, maximum or minimum size; a layout, Rectangle or Text; a font property,
# a control's or piece's size.
# The exceptions are pieces or surfaces of their own, one pattern each:
mapfile -t views < <(cd "$src" && {
  find modules island/views -name '*.qml' -not -path '*/gallery/*' 2> /dev/null
  find island/bar -name '*Part.qml' 2> /dev/null
  ls island/DockItem.qml lock/LockContent.qml 2> /dev/null
} | sort -u)
if [ "${#views[@]}" -gt 0 ]; then
  layoutPattern='spacing:|Margin:|margins:|[Pp]adding:|(^|[^A-Za-z])(height|width|implicitWidth|implicitHeight): '
  layoutPattern+='|Layout\.(preferred|maximum|minimum)(Width|Height):'
  layoutPattern+='|(^|[^A-Za-z.])(RowLayout|ColumnLayout|GridLayout|Row|Column|Rectangle|Text) *\{|font\.|(^|[^A-Za-z])size:'
  exceptions=(
    # the notification image grab: a 1 px item holding the image at its size
    '^modules/notifications/NotificationStore\.qml:[0-9]+: *((implicitWidth|implicitHeight): 1|(width|height): root\.imageSize)$'
    # the wallpaper thumbnails' decode size
    '^modules/wallpaper/Wallpapers\.qml:[0-9]+: *sourceSize\.(width|height): [0-9]+$'
    # the lock is one surface: its Columns, their gaps and line widths in its unit (Theme.lockPx)
    '^lock/LockContent\.qml:[0-9]+: *(Column \{|(spacing|topPadding): Theme\.lockPx\(.*|width: Math\.min\(implicitWidth, (field\.width|Theme\.lockPx\(.*)\))$'
    # the bar is one surface: its height, its width around the zones and the zones' inset (bar tokens)
    '^island/views/BarView\.qml:[0-9]+: *(implicitWidth: Math\.max\(Theme\.barMinWidth, .*|implicitHeight: Theme\.barHeight|anchors\.(left|right)Margin: Theme\.barPadding)$'
    # the rest notch is one surface: its height and its width around the dots
    '^island/views/RestView\.qml:[0-9]+: *(implicitWidth: .*Theme\.restPadding : Theme\.restEmptyWidth|implicitHeight: Theme\.restHeight)$'
    # a peek is a sheet as wide as its kind (its height its row's)
    '^island/views/PeekView\.qml:[0-9]+: *implicitWidth: wide \? Theme\.notificationPeekWidth : Theme\.peekWidth$'
    # one dock icon is a piece: its square, its glyph, its hover disc and press shade
    '^island/DockItem\.qml:[0-9]+: *((implicitWidth|implicitHeight): Theme\.dockItemSize|(width|height): Theme\.iconMedium|Rectangle \{)$'
    # inside a bar part its own gap stays: the battery's glyph and level, the tray's icons
    '^island/bar/BatteryPart\.qml:[0-9]+: *(Row \{|spacing: Theme\.lineGap)$'
    '^modules/tray/TrayPart\.qml:[0-9]+: *(Row \{|spacing: Theme\.trayGap)$'
    # the clock gives way: it elides to the room its zone leaves it (BarPart.maxWidth)
    '^island/bar/ClockPart\.qml:[0-9]+: *(implicitWidth: Math\.max\(0, Math\.min\(naturalWidth, maxWidth\)\)|width: Math\.max\(0, Math\.min\(Math\.ceil\(implicitWidth\), root\.maxWidth\)\))$'
  )
  layout=$(cd "$src" && grep -nHE "$layoutPattern" "${views[@]}" | LAYOUT_EXCEPTIONS=$(IFS='|'; echo "${exceptions[*]}") awk '
    { line = $0; sub(/^[^:]+:[0-9]+:/, "", line) }
    line ~ /^ *\/\// { next }
    line ~ /(^|[^A-Za-z])(height|width|implicitWidth|implicitHeight): *(ListView\.view\.width|parent\.width|[a-z][A-Za-z0-9_]*\.(implicitWidth|implicitHeight|width|height)) *$/ && line !~ /: *root\./ { next }
    $0 ~ ENVIRON["LAYOUT_EXCEPTIONS"] { next }
    { print }' || true)
  if [ -n "$layout" ]; then
    printf '%s\n' "$layout" | sed -E 's|^([^:]+:[0-9]+): *|shell/\1: |; s|$|: layout in a view; a shared piece places it (a piece of its own: an exception in nix/qmllint.sh)|'
    failed=1
  fi
fi

# The gap scale (Theme.gapTight ... gapLarge) is Theme's own, to build the role gaps from: nothing else reads it
scale=$(cd "$src" && find . \( -name '*.qml' -o -name '*.js' \) -not -path './theme/*' | sort \
  | xargs -r grep -nHE 'Theme\.(gapTight|gapSmall|gap|gapMedium|gapLarge)\b' || true)
if [ -n "$scale" ]; then
  printf '%s\n' "$scale" | sed -E 's|^\./([^:]+:[0-9]+): *|shell/\1: |; s|$|: a step of the gap scale; read a role gap (Theme.rowGap, lineGap, ...)|'
  failed=1
fi
[ -z "${failed:-}" ] || exit 1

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

# Absolute paths: with relative ones qmllint misses the qmldir singletons. Module gallery fixtures are left
# out: they need the gallery's services (the gallery's config is linted too).
mapfile -t files < <(find "$tmp/qs" -name '*.qml' -not -path "$tmp/qs/modules/*/gallery/*" | sort)
qmllint --max-warnings 0 -I "$tmp" "${imports[@]}" "${files[@]}" 2>&1 | sed "s|$tmp/qs/|shell/|g"
