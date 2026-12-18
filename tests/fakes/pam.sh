# tests/fakes/pam.sh: sourced. PAM services for the lock: the shell's lock
# reads them from lock.pam.directory (or the test's PAMDIR).
# pam_dir <dir>: writes the services
#   ok    any password unlocks
#   no    no password unlocks
#   slow  any password unlocks after 2 s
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
}
