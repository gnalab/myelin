# shellcheck shell=sh
# tests/fakes/pam.sh: sourced. PAM services for the lock: the shell's lock
# reads them from lock.pam.directory (or the test's PAMDIR).
# pam_dir <dir>: writes the services
#   ok    any password unlocks
#   no    no password unlocks
#   slow  any password unlocks after 2 s
#   hang  asks for the password, then never answers (pam_exec of a script
#         that waits until the PAM process that ran it ends: an abort ends
#         it within a second)
#   other denies: libpam reads it for a service it doesn't find. Without it
#         libpam logs "no default config" through syslog, which takes glibc's
#         time zone lock; quickshell forks its PAM child (no exec) while its
#         log thread may hold that lock, and the child then waits on it
#         forever (the test's login never answers)
pam_dir() {
  mkdir -p "$1"
  echo "auth required pam_deny.so" > "$1/other"
  echo "auth required pam_permit.so" > "$1/ok"
  echo "auth required pam_deny.so" > "$1/no"
  printf 'auth required pam_exec.so quiet %s 2\nauth required pam_permit.so\n' "$(command -v sleep)" > "$1/slow"
  # ($PPID: the script's own, in it)
  # shellcheck disable=SC2016
  printf '#!%s\nexec %s --pid="$PPID" -f /dev/null\n' "$(command -v sh)" "$(command -v tail)" > "$1/hang.sh"
  chmod +x "$1/hang.sh"
  printf 'auth required pam_exec.so expose_authtok quiet %s\nauth required pam_permit.so\n' "$1/hang.sh" > "$1/hang"
}
