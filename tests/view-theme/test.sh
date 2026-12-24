#!/bin/sh
# The view-theme suite: the Theme panel (ThemeView, ThemeRow, ExportRow) in the gallery's offscreen config,
# theme.qml cut into the gallery shell (GALLERY_HOLD: no walk; real keys and clicks, QtTest's):
#   rows      the keys' rows (the accent's only for custom), labels, paths, one height; the dock's palette
#   greyed    Scheme and Contrast on GNOME's colours: why in the path's place, no step, Enter or click
#   keys      Up/Down and Ctrl+J/K go round, the key help (F1, ?), the pointer selecting a row
#   live      each row's steps, Enter, clicks and the scheme's Menu write the override; Theme follows
#   accent    the presets (the one in use ringed), the hex field, a refused text, Esc; a move key or another row
#             selected commits it; the keyboard held only while it types
#   source    Wallpaper greyed without an image, Wallpaper and Custom without matugen: skipped, why shown
#   export    the Export section after the keys' list, its own list a row per target (label, its app's line,
#             the key's Switch); moves go from list to list, its title takes no hover; Enter and the Switch set
#             the key; Ctrl+C and the copy
#             button copy the line; without matugen: why under the title, switches greyed, Enter does nothing
#   settings  the keys stay on the settings page, Scheme among the rows as a Chip
# needs: gallery
T=$(cd "$(dirname "$0")/.." && pwd)
export SUITE=view-theme
. "$T/lib/suite.sh"

theme() {
  CFG=$W/cfg-theme
  galleryqml "$CFG" "$S/theme.qml"
  newhome "$W/h-theme"
  galleryrun theme "$CFG" "$OUT/theme.log" 180
}

job theme theme
summary
