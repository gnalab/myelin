#!/usr/bin/env python3
"""noevent.py <file> <text> <old> <new>: a change of <file> that only a
second read finds. Writes <text> over the file's text (the same length, one
write: one change a watcher sees), waits until another process has read the
file (inotify: closed without writing; up to 10 s), then puts <new> for <old>
(the same length) through mmap, which no watcher sees. Exits 1 when nothing
read the file."""

import ctypes
import mmap
import os
import select
import sys

IN_CLOSE_NOWRITE = 0x10


def main():
    path, text, old, new = sys.argv[1:5]
    data = text.encode()
    if len(old) != len(new) or os.path.getsize(path) != len(data):
        sys.exit("noevent.py: the texts must keep the file's length")
    libc = ctypes.CDLL(None, use_errno=True)
    ino = libc.inotify_init()
    if ino < 0 or libc.inotify_add_watch(ino, path.encode(), IN_CLOSE_NOWRITE) < 0:
        sys.exit("noevent.py: no inotify watch")
    fd = os.open(path, os.O_WRONLY)
    os.pwrite(fd, data, 0)
    os.close(fd)
    if not select.select([ino], [], [], 10)[0]:
        sys.exit("noevent.py: nothing read the file")
    i = data.find(old.encode())
    if i < 0:
        sys.exit("noevent.py: no old text")
    with open(path, "r+b") as f:
        m = mmap.mmap(f.fileno(), 0)
        m[i : i + len(new)] = new.encode()
        m.flush()
        m.close()


if __name__ == "__main__":
    main()
