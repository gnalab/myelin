# tests/fakes/sysfs.sh: sourced. A fake /sys for the display module's
# brightness (the shell reads $MYELIN_SYSFS in place of /sys): a backlight
# and a keyboard light; the fake busctl writes into it as logind would.
# sysfs_setup <dir>: intel_backlight at 89 of 200 (firmware), the
# keyboard light tpacpi::kbd_backlight at 1 of 3; export MYELIN_SYSFS=<dir>
# for the shell
sysfs_setup() {
  b=$1/class/backlight/intel_backlight k=$1/class/leds/tpacpi::kbd_backlight
  mkdir -p "$b" "$k"
  echo firmware > "$b/type"; echo 200 > "$b/max_brightness"; echo 89 > "$b/actual_brightness"; echo 89 > "$b/brightness"
  echo 3 > "$k/max_brightness"; echo 1 > "$k/brightness"
}
