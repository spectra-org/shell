#!/usr/bin/env python3
# A fake browser MPRIS player on the bus in
# DBUS_SESSION_BUS_ADDRESS (always a private one, run.sh): it behaves like
# Zen/Firefox at their worst:
#   - Position can't be read for the first 2 s (GetAll leaves it out, Get
#     fails), and Position never sends PropertiesChanged (as the spec says);
#   - mpris:length arrives 1.5 s after the track, in a later Metadata update;
#   - at 3 s a Metadata update drops mpris:length again (same track);
#   - at 5 s the track changes (new url and title, position 0, no length);
#     its length arrives at 5.5 s.
# argv[2] = "frozen": Zen as seen on a real session bus
# instead: Position always 0 while Playing, never an mpris:length, no
# signals at all.
# Writes its start time (epoch ms) to the file in argv[1]; quits after 9 s.
import os
import sys
import time

import dbus
import dbus.service
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib

ROOT = "org.mpris.MediaPlayer2"
PLAYER = "org.mpris.MediaPlayer2.Player"
PROPS = "org.freedesktop.DBus.Properties"
MODE = sys.argv[2] if len(sys.argv) > 2 else ""
FROZEN = MODE == "frozen"
DROP = MODE == "drop"


class Fake(dbus.service.Object):
    def __init__(self, bus):
        super().__init__(bus, "/org/mpris/MediaPlayer2")
        self.start = time.monotonic()
        self.track_start = self.start
        self.track = 1
        self.length = None
        self.artist = "Alec Steele"
        # drop mode: Zen with no timeline (0) until a pause/play anchors it
        self.zero = DROP
        self.status = "Playing"
        self.anchor = 0.0
        self.anchor_t = self.start

    def now(self):
        return time.monotonic() - self.start

    def metadata(self):
        m = {
            "mpris:trackid": dbus.ObjectPath("/org/mpris/MediaPlayer2/firefox/track/%d" % self.track),
            "xesam:url": "https://www.youtube.com/watch?v=%s" % ("a" if self.track == 1 else "b"),
            "xesam:title": "Track %d" % self.track,
            "xesam:artist": dbus.Array([self.artist], signature="s"),
        }
        if self.length is not None:
            m["mpris:length"] = dbus.Int64(self.length * 1_000_000)
        return dbus.Dictionary(m, signature="sv")

    def position(self):
        if DROP:
            if self.zero:
                return dbus.Int64(0)
            run = 0 if self.status != "Playing" else time.monotonic() - self.anchor_t
            return dbus.Int64(int((self.anchor + run) * 1_000_000))
        if FROZEN:
            return dbus.Int64(0)
        return dbus.Int64(int((time.monotonic() - self.track_start) * 1_000_000))

    def player_props(self, with_position):
        p = {
            "PlaybackStatus": self.status,
            "LoopStatus": "None",
            "Rate": dbus.Double(1.0),
            "Shuffle": False,
            "Metadata": self.metadata(),
            "Volume": dbus.Double(1.0),
            "MinimumRate": dbus.Double(1.0),
            "MaximumRate": dbus.Double(1.0),
            "CanGoNext": True,
            "CanGoPrevious": False,
            "CanPlay": True,
            "CanPause": True,
            "CanSeek": True,
            "CanControl": True,
        }
        if with_position:
            p["Position"] = self.position()
        return dbus.Dictionary(p, signature="sv")

    def root_props(self):
        return dbus.Dictionary({
            "CanQuit": False, "CanRaise": False, "HasTrackList": False,
            "Identity": "Mozilla zen", "DesktopEntry": "zen",
            "SupportedUriSchemes": dbus.Array([], signature="s"),
            "SupportedMimeTypes": dbus.Array([], signature="s"),
        }, signature="sv")

    def readable(self):
        return FROZEN or DROP or self.now() >= 2.0

    @dbus.service.method(PROPS, in_signature="ss", out_signature="v")
    def Get(self, iface, name):
        if iface == PLAYER and name == "Position":
            if not self.readable():
                raise dbus.exceptions.DBusException("no position yet", name="org.freedesktop.DBus.Error.Failed")
            return self.position()
        props = self.player_props(True) if iface == PLAYER else self.root_props()
        return props[name]

    @dbus.service.method(PROPS, in_signature="s", out_signature="a{sv}")
    def GetAll(self, iface):
        return self.player_props(self.readable()) if iface == PLAYER else self.root_props()

    @dbus.service.method(PROPS, in_signature="ssv")
    def Set(self, iface, name, value):
        pass

    @dbus.service.signal(PROPS, signature="sa{sv}as")
    def PropertiesChanged(self, iface, changed, invalidated):
        pass

    @dbus.service.signal(PLAYER, signature="x")
    def Seeked(self, position):
        pass

    @dbus.service.method(ROOT)
    def Raise(self):
        pass

    @dbus.service.method(ROOT)
    def Quit(self):
        pass

    @dbus.service.method(PLAYER)
    def Next(self):
        pass

    @dbus.service.method(PLAYER)
    def Previous(self):
        pass

    @dbus.service.method(PLAYER)
    def Play(self):
        pass

    @dbus.service.method(PLAYER)
    def Pause(self):
        pass

    @dbus.service.method(PLAYER)
    def PlayPause(self):
        pass

    @dbus.service.method(PLAYER)
    def Stop(self):
        pass

    @dbus.service.method(PLAYER, in_signature="x")
    def Seek(self, offset):
        pass

    @dbus.service.method(PLAYER, in_signature="ox")
    def SetPosition(self, track, position):
        pass

    @dbus.service.method(PLAYER, in_signature="s")
    def OpenUri(self, uri):
        pass

    def send_metadata(self):
        self.PropertiesChanged(PLAYER, dbus.Dictionary({"Metadata": self.metadata()}, signature="sv"), dbus.Array([], signature="s"))


def main():
    DBusGMainLoop(set_as_default=True)
    bus = dbus.SessionBus()
    name = dbus.service.BusName("org.mpris.MediaPlayer2.firefox.instance_1_42", bus)
    fake = Fake(bus)
    with open(sys.argv[1], "w") as f:
        f.write(str(int(time.time() * 1000)))
    with open(sys.argv[1] + ".pid", "w") as f:
        f.write(str(os.getpid()))
    loop = GLib.MainLoop()

    def at(sec, fn):
        GLib.timeout_add(int(sec * 1000), lambda: (fn(), False)[1])

    def length_1():
        fake.length = 300
        fake.send_metadata()

    def drop_length():
        fake.length = None
        fake.artist = "Alec Steele (live)"
        fake.send_metadata()

    def track_2():
        fake.track = 2
        fake.track_start = time.monotonic()
        fake.length = None
        fake.send_metadata()

    def length_2():
        fake.length = 200
        fake.send_metadata()

    if not FROZEN and not DROP:
        at(1.5, length_1)
        at(3.0, drop_length)
        at(5.0, track_2)
        at(5.5, length_2)

    # drop (Zen as seen live): no timeline until a pause and
    # play at 2 s give Position 768 and length 2134; at 4 s a Metadata update
    # of the same track drops the length and Position answers 0 again; at
    # 6.5 s a real track change (no timeline).
    def status(s):
        fake.status = s
        fake.PropertiesChanged(PLAYER, dbus.Dictionary({"PlaybackStatus": s}, signature="sv"), dbus.Array([], signature="s"))

    def pause():
        fake.zero = False
        fake.anchor = 768.0
        status("Paused")

    def play():
        fake.anchor_t = time.monotonic()
        fake.length = 2134
        fake.send_metadata()
        status("Playing")

    def drop():
        fake.anchor += time.monotonic() - fake.anchor_t
        fake.anchor_t = time.monotonic()
        fake.zero = True
        fake.length = None
        fake.artist = "Alec Steele (live)"
        fake.send_metadata()

    def change():
        fake.track = 2
        fake.send_metadata()

    if DROP:
        at(2.0, pause)
        at(2.3, play)
        at(4.0, drop)
        at(6.5, change)
    at(9.0, loop.quit)
    _ = name
    loop.run()


main()
