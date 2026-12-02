#!/usr/bin/env python3
# A fake Hyprland for poll.sh: answers Quickshell's requests from a scripted
# state, sends events, counts requests per phase and watches the qs log for
# the placements it expects. Prints "POLL ..." lines; exit 1 on a failure.
#   fake_hypr.py <hypr instance dir> <qs log> <phase seconds>
import json
import os
import socket
import sys
import threading
import time

inst, qslog, phase_s = sys.argv[1], sys.argv[2], float(sys.argv[3])
lock = threading.Lock()
requests = []  # (time, request)
listeners = []
state = {"windows": []}  # [{at, size}] on workspace 1 (monitor A)


def mon(name, mid, x, ws):
    return {
        "id": mid,
        "name": name,
        "description": name,
        "x": x,
        "y": 0,
        "width": 1920,
        "height": 1080,
        "scale": 1.0,
        "activeWorkspace": {"id": ws, "name": str(ws)},
        "specialWorkspace": {"id": 0, "name": ""},
        "reserved": [0, 0, 0, 0],
        "focused": mid == 0,
    }


def answer(req):
    if "monitors" in req:
        return [mon("A", 0, 0, 1), mon("B", 1, 1920, 2)]
    if "workspaces" in req:
        return [
            {"id": 1, "name": "1", "monitor": "A", "monitorID": 0, "windows": len(state["windows"])},
            {"id": 2, "name": "2", "monitor": "B", "monitorID": 1, "windows": 0},
        ]
    if "clients" in req:
        return [
            {
                "address": "0x%x" % (0x1000 + i),
                "mapped": True,
                "hidden": False,
                "at": w["at"],
                "size": w["size"],
                "workspace": {"id": 1, "name": "1"},
                "floating": True,
                "monitor": 0,
                "class": "fake",
                "title": "",
            }
            for i, w in enumerate(state["windows"])
        ]
    return {}


def serve_requests():
    s = socket.socket(socket.AF_UNIX)
    s.bind(os.path.join(inst, ".socket.sock"))
    s.listen(16)
    while True:
        c, _ = s.accept()
        req = c.recv(4096).decode(errors="replace")
        with lock:
            requests.append((time.monotonic(), req))
            body = answer(req)
        c.sendall((json.dumps(body) if "j/" in req else "ok").encode())
        c.close()


def serve_events():
    s = socket.socket(socket.AF_UNIX)
    s.bind(os.path.join(inst, ".socket2.sock"))
    s.listen(4)
    while True:
        c, _ = s.accept()
        with lock:
            listeners.append(c)


def event(line):
    with lock:
        for c in listeners:
            try:
                c.sendall((line + "\n").encode())
            except OSError:
                pass


def placements():
    try:
        with open(qslog) as f:
            return [ln.split("placement: ", 1)[1].strip() for ln in f if "placement: " in ln]
    except OSError:
        return []


def wait_for(monitor, timeout):
    t0 = time.monotonic()
    while time.monotonic() - t0 < timeout:
        p = placements()
        if p and json.loads(p[-1]).get("weather:A", {}).get("monitor") == monitor:
            return time.monotonic() - t0
        time.sleep(0.05)
    return None


def count(since):
    with lock:
        return sum(1 for t, _ in requests if t >= since)


threading.Thread(target=serve_requests, daemon=True).start()
threading.Thread(target=serve_events, daemon=True).start()
fails = 0


def report(name, ok, detail):
    global fails
    fails += 0 if ok else 1
    print("POLL %s %s: %s" % ("OK" if ok else "FAIL", name, detail), flush=True)


# Start: qs connects, the widget is put in and placed at home.
t = wait_for("A", 20)
report("start", t is not None, "placed on A" if t is not None else "never placed")
time.sleep(2)

# At rest, nothing on screen.
t0 = time.monotonic()
time.sleep(phase_s)
n = count(t0)
report("rest-empty", True, "%d requests in %.0f s (%.0f/min)" % (n, phase_s, n * 60 / phase_s))

# A window opens over the widget's corner (top-right of A): it moves to B.
with lock:
    state["windows"] = [{"at": [1400, 0], "size": [520, 500]}]
t0 = time.monotonic()
event("openwindow>>1000,1,fake,")
event("activewindow>>fake,")
event("activewindowv2>>1000")
t = wait_for("B", 3)
report("open-covers", t is not None, "moved to B after %.2f s" % t if t is not None else "did not move")
time.sleep(2)

# At rest, a window on screen.
t0 = time.monotonic()
time.sleep(phase_s)
n = count(t0)
report("rest-busy", True, "%d requests in %.0f s (%.0f/min)" % (n, phase_s, n * 60 / phase_s))

# Dragged away without an event: the slow poll sees it, it comes back.
with lock:
    state["windows"] = [{"at": [100, 500], "size": [520, 500]}]
t = wait_for("A", 6)
report("drag-uncovers", t is not None, "back on A after %.2f s" % t if t is not None else "did not come back")

# Closed (an event) while the desk is busy elsewhere: nothing to move; the
# desk is empty again, so the poll stops.
with lock:
    state["windows"] = []
event("closewindow>>1000")
time.sleep(2)
t0 = time.monotonic()
time.sleep(phase_s / 2)
n = count(t0)
report("rest-after-close", True, "%d requests in %.0f s" % (n, phase_s / 2))
sys.exit(1 if fails else 0)
