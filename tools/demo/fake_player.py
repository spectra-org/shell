#!/usr/bin/env python3
# A fake MPRIS player for the demo, on the bus in DBUS_SESSION_BUS_ADDRESS
# (the sandbox's private one): one invented track from the gallery's fake
# music (tools/gallery/pages/FakeMusic.qml), at 1:12 when the demo starts, its cover
# from tools/gallery/icons/covers. Play/Pause/Next work; nothing is played.
#   fake_player.py <cover dir> <epoch the first track is at 1:12>
import sys
import time

import dbus
import dbus.service
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib

ROOT = "org.mpris.MediaPlayer2"
PLAYER = "org.mpris.MediaPlayer2.Player"
PROPS = "org.freedesktop.DBus.Properties"
COVERS = sys.argv[1]
START = float(sys.argv[2])
TRACKS = [
    ("Lanterns in the Shallows", "Low Tide Choir", "Glass Harbour", 287, 1),
    ("Paper Satellites", "Mira Calder", "Paper Satellites", 241, 2),
    ("Small Hours Radio", "Otis Varga Trio", "Small Hours Radio", 263, 3),
]


class Player(dbus.service.Object):
    def __init__(self, bus):
        super().__init__(bus, "/org/mpris/MediaPlayer2")
        self.track = 0
        self.status = "Playing"
        self.offset = 72.0
        self.since = START

    def position(self):
        run = max(0.0, time.time() - self.since) if self.status == "Playing" else 0
        return dbus.Int64(int((self.offset + run) * 1_000_000))

    def metadata(self):
        title, artist, album, length, cover = TRACKS[self.track]
        return dbus.Dictionary({
            "mpris:trackid": dbus.ObjectPath("/demo/track/%d" % self.track),
            "mpris:length": dbus.Int64(length * 1_000_000),
            "mpris:artUrl": "file://%s/c%d.png" % (COVERS, cover),
            "xesam:title": title,
            "xesam:artist": dbus.Array([artist], signature="s"),
            "xesam:album": album,
        }, signature="sv")

    def player_props(self):
        return dbus.Dictionary({
            "PlaybackStatus": self.status, "LoopStatus": "None", "Rate": dbus.Double(1.0),
            "Shuffle": False, "Metadata": self.metadata(), "Volume": dbus.Double(0.8),
            "Position": self.position(), "MinimumRate": dbus.Double(1.0),
            "MaximumRate": dbus.Double(1.0), "CanGoNext": True, "CanGoPrevious": True,
            "CanPlay": True, "CanPause": True, "CanSeek": True, "CanControl": True,
        }, signature="sv")

    def root_props(self):
        return dbus.Dictionary({
            "CanQuit": False, "CanRaise": False, "HasTrackList": False,
            "Identity": "Music", "DesktopEntry": "music",
            "SupportedUriSchemes": dbus.Array([], signature="s"),
            "SupportedMimeTypes": dbus.Array([], signature="s"),
        }, signature="sv")

    def changed(self, props):
        self.PropertiesChanged(PLAYER, dbus.Dictionary(props, signature="sv"), dbus.Array([], signature="s"))

    def set_status(self, s):
        self.offset = self.position() / 1_000_000
        self.since = time.time()
        self.status = s
        self.changed({"PlaybackStatus": s})

    def skip(self, step):
        self.track = (self.track + step) % len(TRACKS)
        self.offset, self.since = 0.0, time.time()
        self.changed({"Metadata": self.metadata()})
        self.Seeked(dbus.Int64(0))

    @dbus.service.method(PROPS, in_signature="ss", out_signature="v")
    def Get(self, iface, name):
        return (self.player_props() if iface == PLAYER else self.root_props())[name]

    @dbus.service.method(PROPS, in_signature="s", out_signature="a{sv}")
    def GetAll(self, iface):
        return self.player_props() if iface == PLAYER else self.root_props()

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
    def Play(self):
        self.set_status("Playing")

    @dbus.service.method(PLAYER)
    def Pause(self):
        self.set_status("Paused")

    @dbus.service.method(PLAYER)
    def PlayPause(self):
        self.set_status("Paused" if self.status == "Playing" else "Playing")

    @dbus.service.method(PLAYER)
    def Stop(self):
        self.set_status("Paused")

    @dbus.service.method(PLAYER)
    def Next(self):
        self.skip(1)

    @dbus.service.method(PLAYER)
    def Previous(self):
        self.skip(-1)

    @dbus.service.method(PLAYER, in_signature="x")
    def Seek(self, offset):
        pass

    @dbus.service.method(PLAYER, in_signature="ox")
    def SetPosition(self, track, position):
        pass


def main():
    DBusGMainLoop(set_as_default=True)
    bus = dbus.SessionBus()
    _name = dbus.service.BusName("org.mpris.MediaPlayer2.demo", bus)
    _player = Player(bus)
    GLib.MainLoop().run()


main()
