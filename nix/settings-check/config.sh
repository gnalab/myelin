#!/bin/sh
# config.sh <shell dir> <out dir>: the light config the settings checks run
# (nix/settings-check.nix, tests/lib/shell.sh): of <shell dir> (shell/ or a package's
# share/myelin) only services/Settings.qml, lib/, registry/,
# modulelist/Modules.qml and each modules/*/Module.qml. Qt compiles every
# singleton of a folder it imports, so the other services, the modules' views,
# bar parts and Main.qml stay out. The caller puts its own shell.qml in <out dir>.
set -eu
src=$1
out=$2
mkdir -p "$out/services" "$out/modulelist"
cp "$src/services/Settings.qml" "$out/services/"
cp -r "$src/lib" "$src/registry" "$out/"
cp "$src/modulelist/Modules.qml" "$out/modulelist/"
for m in "$src"/modules/*/Module.qml; do
  [ -e "$m" ] || continue
  name=$(basename "$(dirname "$m")")
  mkdir -p "$out/modules/$name"
  cp "$m" "$out/modules/$name/"
done
# Copies out of the Nix store are read-only
chmod -R u+w "$out"
