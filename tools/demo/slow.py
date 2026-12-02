#!/usr/bin/env python3
# Sets the demo's slow motion (151): writes clock.c's file, anchored now, so
# that from here on every process with the shim sees time run <rate> times
# slower (1: real time again; the fake clocks go on from where they are).
# Runs without the shim itself: its clock readings are the real ones.
#   slow.py <file> <rate>
import os
import struct
import sys
import time

path, rate = sys.argv[1], round(float(sys.argv[2]) * 1000)
try:
    with open(path, "rb") as f:
        old = struct.unpack("7q", f.read(56))
except (OSError, struct.error):
    old = (0, 0, 0, 0, 0, 0, 1000)

vals = []
for i, clock in enumerate((time.CLOCK_MONOTONIC, time.CLOCK_REALTIME, time.CLOCK_BOOTTIME)):
    real = time.clock_gettime_ns(clock)
    a, fake, r = old[2 * i], old[2 * i + 1], old[6] or 1000
    vals += [real, fake + (real - a) * 1000 // r]
fd = os.open(path, os.O_RDWR | os.O_CREAT, 0o644)
# The anchors first, the rate last: a reader between the two writes still
# gets the old rate, which matches the new anchors to within a moment.
os.pwrite(fd, struct.pack("6q", *vals), 0)
os.pwrite(fd, struct.pack("q", rate), 48)
os.close(fd)
