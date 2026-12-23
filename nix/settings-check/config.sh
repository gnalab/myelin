#!/bin/sh
# config.sh <shell dir> <out dir>: the light config of the settings checks: only services/Settings.qml,
# lib/, registry/, modulelist/Modules.qml and modules/*/Module.qml. Qt compiles every singleton of an
# imported folder, so the rest stays out. The caller puts its own shell.qml in <out dir>.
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
