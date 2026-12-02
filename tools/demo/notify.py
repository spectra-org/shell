#!/usr/bin/env python3
# Sends one notification on the session bus (the sandbox's private one, where
# the demo daemon owns org.freedesktop.Notifications). The app icon is the
# desktop id, as real apps send it.
#   notify.py <app> <desktop id> <summary> <body> [image file]
import sys

import dbus

app, entry, summary, body = sys.argv[1:5]
hints = {"desktop-entry": entry}
if len(sys.argv) > 5:
    hints["image-path"] = "file://" + sys.argv[5]
bus = dbus.SessionBus()
n = dbus.Interface(bus.get_object("org.freedesktop.Notifications", "/org/freedesktop/Notifications"),
                   "org.freedesktop.Notifications")
n.Notify(app, dbus.UInt32(0), entry, summary, body, dbus.Array([], signature="s"),
         dbus.Dictionary(hints, signature="sv"), dbus.Int32(6000))
