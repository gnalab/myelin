# tests/fakes/pam.sh: sourced. PAM services for the lock: the shell's lock
# reads them from lock.pam.directory (or the test's PAMDIR).
# pam_dir <dir>: writes the services
#   ok    any password unlocks
#   no    no password unlocks
#   slow  any password unlocks after 2 s
pam_dir() {
  mkdir -p "$1"
  echo "auth required pam_permit.so" > "$1/ok"
  echo "auth required pam_deny.so" > "$1/no"
  printf 'auth required pam_exec.so quiet %s 2\nauth required pam_permit.so\n' "$(command -v sleep)" > "$1/slow"
}
