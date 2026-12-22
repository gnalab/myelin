# shellcheck shell=sh
# tests/fakes/sysfs.sh: sourced. A fake /sys (the shell reads $MYELIN_SYSFS
# in place of /sys): for the display module's brightness a backlight and a
# keyboard light, which the fake brightnessctl writes into; for the lock's
# Caps Lock a keyboard's Caps Lock LED.
# sysfs_setup <dir>: intel_backlight at 89 of 200 (firmware), the
# keyboard light tpacpi::kbd_backlight at 1 of 3; export MYELIN_SYSFS=<dir>
# for the shell
sysfs_setup() {
  b=$1/class/backlight/intel_backlight k=$1/class/leds/tpacpi::kbd_backlight
  mkdir -p "$b" "$k"
  echo firmware > "$b/type"; echo 200 > "$b/max_brightness"; echo 89 > "$b/actual_brightness"; echo 89 > "$b/brightness"
  echo 3 > "$k/max_brightness"; echo 1 > "$k/brightness"
}
# sysfs_caps <dir> <0|1>: the Caps Lock LED input3::capslock off or lit
sysfs_caps() {
  mkdir -p "$1/class/leds/input3::capslock"
  echo "$2" > "$1/class/leds/input3::capslock/brightness"
}
