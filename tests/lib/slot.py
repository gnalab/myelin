#!/usr/bin/env python3
"""One of a run's shell slots, held for one process: at most <n> shells of a
run (every suite and mutant of it) run at once (lib/shell.sh slot_take,
slot_give; run.sh sets SHELL_SLOTS and MAX_SHELLS).

  slot.py <slot dir> <n> <go fifo> <pid fifo>

Takes a free slot of <n> (an flock on <slot dir>/<i>; blocks while all are
taken, without polling: a thread waits on each, the first freed wins), then
writes "go" to <go fifo>, reads a pid from <pid fifo> and holds the slot
until that process ends. The kernel drops the lock when this process ends,
however it ends; it ends when the pid's process ends, when its parent (the
test's shell, which took the slot) ends, or when no pid comes.
"""

import ctypes
import fcntl
import os
import queue
import select
import signal
import sys
import threading


def take(folder, n):
    os.makedirs(folder, exist_ok=True)
    fds = [os.open(os.path.join(folder, str(i)), os.O_RDWR | os.O_CREAT, 0o644) for i in range(n)]
    for fd in fds:
        try:
            fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
            return fd
        except BlockingIOError:
            pass
    got = queue.Queue()

    def wait(fd):
        fcntl.flock(fd, fcntl.LOCK_EX)
        got.put(fd)

    for fd in fds:
        threading.Thread(target=wait, args=(fd,), daemon=True).start()
    first = got.get()

    # The slots the other threads take later go back at once
    def give_back():
        while True:
            fcntl.flock(got.get(), fcntl.LOCK_UN)

    threading.Thread(target=give_back, daemon=True).start()
    return first


def main():
    if len(sys.argv) != 5:
        sys.exit(__doc__)
    # Ends with the shell that started it (PR_SET_PDEATHSIG): a test killed
    # before it handed over its pid leaves no slot taken
    parent = os.getppid()
    ctypes.CDLL(None, use_errno=True).prctl(1, signal.SIGKILL)
    if os.getppid() != parent:
        sys.exit(1)
    # The go fifo first: whatever fails after it, the caller reads no "go"
    # and gives up, instead of waiting for a writer that never comes
    with open(sys.argv[3], "w") as g:
        folder, n, pidfifo = sys.argv[1], int(sys.argv[2]), sys.argv[4]
        if n < 1:
            sys.exit(f"slot.py: {n} slots")
        take(folder, n)
        g.write("go\n")
    with open(pidfifo) as p:
        line = p.readline().strip()
    if not line.isdigit():
        sys.exit(1)
    try:
        fd = os.pidfd_open(int(line))
    except ProcessLookupError:
        return
    select.select([fd], [], [])


if __name__ == "__main__":
    main()
