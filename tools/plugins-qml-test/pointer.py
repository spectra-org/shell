"""A virtual pointer for a headless sway, driven by lines on stdin.

    move X Y    put the pointer at X, Y (pixels on the 1920x1080 output)
    click       press and release the left button

One pointer for the whole run: sway gives clients a pointer only while
a pointer device exists, so a new pointer per click (as wlrctl makes)
loses the click before the shell has bound it.

    python3 pointer.py <scratch dir>   (WAYLAND_DISPLAY: the sway; the
    dev shell's python3 with pywayland, wlr-protocols and wayland-scanner on XDG_DATA_DIRS)
"""

import os
import subprocess
import sys
import time

WIDTH, HEIGHT = 1920, 1080
BTN_LEFT = 0x110
PROTOCOL = "wlr-protocols/unstable/wlr-virtual-pointer-unstable-v1.xml"
CORE = "wayland/wayland.xml"


def find_share(relative):
    for share in os.environ.get("XDG_DATA_DIRS", "").split(":"):
        path = os.path.join(share, relative)
        if os.path.exists(path):
            return path
    sys.exit(f"pointer.py: no {relative} on XDG_DATA_DIRS")


def generate_bindings(scratch):
    """pywayland's scanner writes Python modules for the core protocol
    and the virtual pointer into one package."""
    package = os.path.join(scratch, "vpointer")
    os.makedirs(package, exist_ok=True)
    open(os.path.join(package, "__init__.py"), "w").close()
    subprocess.run(
        [sys.executable, "-m", "pywayland.scanner", "-i", find_share(PROTOCOL), find_share(CORE), "-o", package],
        check=True,
        # Without pkg-config the scanner falls back on its defaults.
        env={**os.environ, "PKG_CONFIG": "false"},
    )
    sys.path.insert(0, scratch)


def connect():
    from pywayland.client import Display
    from vpointer.wlr_virtual_pointer_unstable_v1 import ZwlrVirtualPointerManagerV1

    display = Display()
    display.connect()
    found = {}

    def on_global(registry, name, interface, version):
        if interface == "zwlr_virtual_pointer_manager_v1":
            found["manager"] = registry.bind(name, ZwlrVirtualPointerManagerV1, 1)

    registry = display.get_registry()
    registry.dispatcher["global"] = on_global
    display.roundtrip()
    # No seat: the compositor's default one.
    pointer = found["manager"].create_virtual_pointer(None)
    display.roundtrip()
    return display, pointer


def now_ms():
    return int(time.monotonic() * 1000) & 0xFFFFFFFF


def main():
    generate_bindings(sys.argv[1])
    display, pointer = connect()
    print("ready", flush=True)
    for line in sys.stdin:
        words = line.split()
        if words[:1] == ["move"]:
            pointer.motion_absolute(now_ms(), int(words[1]), int(words[2]), WIDTH, HEIGHT)
            pointer.frame()
        elif words[:1] == ["click"]:
            for state in (1, 0):
                pointer.button(now_ms(), BTN_LEFT, state)
                pointer.frame()
                display.flush()
                time.sleep(0.05)
        display.flush()
        display.roundtrip()
        print("done", flush=True)


if __name__ == "__main__":
    main()
