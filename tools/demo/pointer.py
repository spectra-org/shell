#!/usr/bin/env python3
# The demo's pointer, plugged in for the whole run (wlr-virtual-pointer on
# WAYLAND_DISPLAY, the nested Hyprland): a pointer that comes and goes with
# each command (wlrctl) leaves the seat without one, so the shell never sees
# the hover. Hyprland draws its cursor in software, so the capture shows it.
# Reads commands from a FIFO, one per line:
#   move <x> <y>             absolute, in the output's pixels
#   glide <x> <y> <ms>       there along an eased path
#   click [left|right|middle]
#   dblclick                 two left clicks, 120 ms apart
#   scroll <notches>         the wheel; positive down, negative up
#   pointer.py <fifo> <protocol xml> <width> <height>
import os
import sys
import tempfile
import time

from pywayland.client import Display
from pywayland.scanner import Protocol

FIFO, XML, W, H = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4])
BUTTONS = {"left": 0x110, "right": 0x111, "middle": 0x112}

# The protocol's Python module, generated at start (pywayland ships only the core).
gen = tempfile.mkdtemp(prefix="vptr")
pkg = os.path.join(gen, "vptr")
os.mkdir(pkg)
proto = Protocol.parse_file(XML)
proto.output(pkg, {"wl_seat": "wayland", "wl_output": "wayland",
                   "zwlr_virtual_pointer_manager_v1": proto.name, "zwlr_virtual_pointer_v1": proto.name})
open(os.path.join(pkg, "__init__.py"), "w").close()
with open(os.path.join(pkg, "wayland.py"), "w") as f:
    f.write("from pywayland.protocol.wayland import *  # noqa: F401,F403\n")
sys.path.insert(0, gen)
from vptr.wlr_virtual_pointer_unstable_v1 import ZwlrVirtualPointerManagerV1  # noqa: E402
from pywayland.protocol.wayland import WlSeat  # noqa: E402

display = Display()
display.connect()
found = {}


def on_global(registry, name, interface, version):
    if interface == "wl_seat":
        found["seat"] = registry.bind(name, WlSeat, 1)
    elif interface == "zwlr_virtual_pointer_manager_v1":
        found["manager"] = registry.bind(name, ZwlrVirtualPointerManagerV1, 1)


registry = display.get_registry()
registry.dispatcher["global"] = on_global
display.roundtrip()
pointer = found["manager"].create_virtual_pointer(found["seat"])
display.roundtrip()
print("pointer: ready", file=sys.stderr, flush=True)


def ms():
    return int(time.monotonic() * 1000) & 0xFFFFFFFF


at = [W // 2, H - 10]


def move(x, y):
    pointer.motion_absolute(ms(), x, y, W, H)
    pointer.frame()
    at[:] = [x, y]


def click(b):
    pointer.button(ms(), b, 1)
    pointer.frame()
    display.flush()
    time.sleep(0.06)
    pointer.button(ms(), b, 0)
    pointer.frame()


while True:
    with open(FIFO) as f:
        for line in f:
            words = line.split()
            if not words:
                continue
            if words[0] == "move":
                move(int(words[1]), int(words[2]))
            elif words[0] == "glide":
                # An eased path at 60 steps a second, for a visible cursor.
                x0, y0 = at
                x1, y1, steps = int(words[1]), int(words[2]), max(1, int(words[3]) * 60 // 1000)
                for i in range(1, steps + 1):
                    t = i / steps
                    e = t * t * (3 - 2 * t)
                    move(round(x0 + (x1 - x0) * e), round(y0 + (y1 - y0) * e))
                    display.flush()
                    time.sleep(1 / 60)
            elif words[0] == "click":
                click(BUTTONS[words[1] if len(words) > 1 else "left"])
            elif words[0] == "scroll":
                # Wheel notches, 0.2 s apart: positive down, negative up.
                n = int(words[1])
                for _ in range(abs(n)):
                    step = 1 if n > 0 else -1
                    pointer.axis_source(0)
                    pointer.axis_discrete(ms(), 0, 15 * step, step)
                    pointer.frame()
                    display.flush()
                    time.sleep(0.2)
            elif words[0] == "dblclick":
                click(BUTTONS["left"])
                display.flush()
                time.sleep(0.12)
                click(BUTTONS["left"])
            display.roundtrip()
