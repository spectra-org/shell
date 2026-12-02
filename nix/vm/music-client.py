"""The music service's socket from the VM test (108 addendum).

  music-client play    wait for the library, play every song
  music-client state   one JSON line: pid, exe, playing, position (now)
"""

import json
import os
import socket
import sys
import time

SOCK = os.path.join(os.environ["XDG_RUNTIME_DIR"], "spectra-music.sock")


class Link:
    def __init__(self):
        self.s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        self.s.settimeout(10)
        self.s.connect(SOCK)
        self.r = self.s.makefile("r")
        self.send({"type": "hello", "client": "vm-test"})

    def send(self, m):
        self.s.sendall((json.dumps(m) + "\n").encode())

    def until(self, pred):
        while True:
            line = self.r.readline()
            if not line:
                raise SystemExit("the service closed the connection")
            m = json.loads(line)
            if pred(m):
                return m


def state():
    link = Link()
    hello = link.until(lambda m: m["type"] == "hello")
    music = link.until(lambda m: m["type"] == "state")["music"]
    p = music.get("player") or {}
    pos = p.get("position", 0.0)
    if p.get("playing"):
        pos += (time.time() * 1000 - p.get("position_at", 0)) / 1000
    print(json.dumps({
        "pid": hello["pid"],
        "exe": hello.get("exe", ""),
        "playing": bool(p.get("playing")),
        "position": pos,
        "index": p.get("index", 0),
    }))


def play():
    link = Link()
    for _ in range(60):
        link.send({"type": "music_list", "req": "s", "kind": "songs",
                   "sort": "alpha", "size": 10})
        res = link.until(lambda m: m["type"] == "music_result")
        ids = [i["id"] for i in res["items"]]
        if ids:
            link.send({"type": "music", "req": "p", "action": "play",
                       "items": ids, "start": 0})
            done = link.until(lambda m: m["type"] == "music_done")
            if not done["ok"]:
                raise SystemExit(f"play: {done}")
            print(f"playing {len(ids)} songs")
            return
        link.send({"type": "music", "action": "sync"})
        time.sleep(2)
    raise SystemExit("no songs in the library")


{"play": play, "state": state}[sys.argv[1]]()
