#!/usr/bin/env python3
# Fake tray items for the demo: invented apps as StatusNotifierItems on the
# session bus in DBUS_SESSION_BUS_ADDRESS (the sandbox's private one), each on
# its own connection, registered with the shell's StatusNotifierWatcher once
# it is there. Icons are Papirus panel icons by name; Parley has a
# com.canonical.dbusmenu menu (entries, a radio submenu, separators).
# Activate, secondary activate, scroll and menu events are logged to stderr,
# nothing else happens. TRAY_TOOLTIP: every item's tooltip description (a
# check that it goes nowhere).
#   tray.py
import os
import sys

import dbus
import dbus.service
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib

SNI = "org.kde.StatusNotifierItem"
MENU = "com.canonical.dbusmenu"
PROPS = "org.freedesktop.DBus.Properties"
WATCHER = "org.kde.StatusNotifierWatcher"

# id, title, icon, category, menu
ITEMS = [
    ("parley", "Parley", "signal-tray", "Communications", True),
    ("huddle", "Huddle", "discord-tray", "Communications", False),
    ("cloudlet", "Cloudlet", "dropboxstatus-idle", "ApplicationStatus", False),
    ("tunnel", "Tunnel VPN", "protonvpngui-connected", "SystemServices", False),
    ("lumen", "Lumen", "redshift-status-on", "Hardware", False),
    ("clipjar", "Clipjar", "copyq-normal", "ApplicationStatus", False),
    ("linkup", "Linkup", "kdeconnect-tray", "Hardware", False),
]

# Parley's menu: id -> (props, children)
MENU_TREE = {
    0: ({"children-display": "submenu"}, [1, 2, 3, 4, 10, 11]),
    1: ({"label": "Open Parley", "icon-name": "window-new"}, []),
    2: ({"label": "Mute for an hour", "icon-name": "notifications-disabled"}, []),
    3: ({"type": "separator"}, []),
    4: ({"label": "Status", "children-display": "submenu"}, [5, 6, 7]),
    5: ({"label": "Online", "toggle-type": "radio", "toggle-state": 1}, []),
    6: ({"label": "Away", "toggle-type": "radio", "toggle-state": 0}, []),
    7: ({"label": "Do not disturb", "toggle-type": "radio", "toggle-state": 0}, []),
    10: ({"type": "separator"}, []),
    11: ({"label": "Quit", "icon-name": "application-exit"}, []),
}


def variant(v):
    if isinstance(v, bool):
        return dbus.Boolean(v, variant_level=1)
    if isinstance(v, int):
        return dbus.Int32(v, variant_level=1)
    return dbus.String(v, variant_level=1)


class Menu(dbus.service.Object):
    def __init__(self, conn):
        super().__init__(conn, "/MenuBar")
        self.revision = 1

    def node(self, i, depth):
        props, children = MENU_TREE[i]
        kids = []
        if depth != 0:
            kids = [dbus.Struct(self.node(c, depth - 1), signature="ia{sv}av", variant_level=1) for c in children]
        p = dbus.Dictionary({k: variant(v) for k, v in props.items()}, signature="sv")
        if "visible" not in p:
            p["visible"] = variant(True)
        if "enabled" not in p:
            p["enabled"] = variant(True)
        return (dbus.Int32(i), p, dbus.Array(kids, signature="v"))

    @dbus.service.method(MENU, in_signature="iias", out_signature="u(ia{sv}av)")
    def GetLayout(self, parent, depth, names):
        return (dbus.UInt32(self.revision), self.node(parent, depth))

    @dbus.service.method(MENU, in_signature="aias", out_signature="a(ia{sv})")
    def GetGroupProperties(self, ids, names):
        out = []
        for i in ids or MENU_TREE.keys():
            if i in MENU_TREE:
                _, p, _ = self.node(i, 0)
                out.append(dbus.Struct((dbus.Int32(i), p), signature="ia{sv}"))
        return dbus.Array(out, signature="(ia{sv})")

    @dbus.service.method(MENU, in_signature="is", out_signature="v")
    def GetProperty(self, i, name):
        return variant(MENU_TREE.get(i, ({}, []))[0].get(name, ""))

    @dbus.service.method(MENU, in_signature="isvu", out_signature="")
    def Event(self, i, event, data, ts):
        print(f"tray: menu {i} {event}", file=sys.stderr, flush=True)

    @dbus.service.method(MENU, in_signature="a(isvu)", out_signature="ai")
    def EventGroup(self, events):
        for i, event, data, ts in events:
            self.Event(i, event, data, ts)
        return dbus.Array([], signature="i")

    @dbus.service.method(MENU, in_signature="i", out_signature="b")
    def AboutToShow(self, i):
        return False

    @dbus.service.method(MENU, in_signature="ai", out_signature="aiai")
    def AboutToShowGroup(self, ids):
        return (dbus.Array([], signature="i"), dbus.Array([], signature="i"))

    @dbus.service.signal(MENU, signature="ui")
    def LayoutUpdated(self, revision, parent):
        pass

    @dbus.service.method(PROPS, in_signature="ss", out_signature="v")
    def Get(self, iface, name):
        return self.GetAll(iface)[name]

    @dbus.service.method(PROPS, in_signature="s", out_signature="a{sv}")
    def GetAll(self, iface):
        return dbus.Dictionary({
            "Version": dbus.UInt32(3, variant_level=1),
            "TextDirection": dbus.String("ltr", variant_level=1),
            "Status": dbus.String("normal", variant_level=1),
            "IconThemePath": dbus.Array([], signature="s", variant_level=1),
        }, signature="sv")


class Item(dbus.service.Object):
    def __init__(self, conn, ident, title, icon, category, menu):
        super().__init__(conn, "/StatusNotifierItem")
        self.props = {
            "Category": dbus.String(category, variant_level=1),
            "Id": dbus.String(ident, variant_level=1),
            "Title": dbus.String(title, variant_level=1),
            "Status": dbus.String("Active", variant_level=1),
            "IconName": dbus.String(icon, variant_level=1),
            "IconThemePath": dbus.String("", variant_level=1),
            "ItemIsMenu": dbus.Boolean(False, variant_level=1),
            "ToolTip": dbus.Struct(("", dbus.Array([], signature="(iiay)"), title, os.environ.get("TRAY_TOOLTIP", "")),
                                   signature="sa(iiay)ss", variant_level=1),
        }
        if menu:
            self.props["Menu"] = dbus.ObjectPath("/MenuBar", variant_level=1)
            self.menu = Menu(conn)

    @dbus.service.method(PROPS, in_signature="ss", out_signature="v")
    def Get(self, iface, name):
        if name not in self.props:
            raise dbus.exceptions.DBusException("no such property", name="org.freedesktop.DBus.Error.UnknownProperty")
        return self.props[name]

    @dbus.service.method(PROPS, in_signature="s", out_signature="a{sv}")
    def GetAll(self, iface):
        return dbus.Dictionary(self.props, signature="sv")

    @dbus.service.method(SNI, in_signature="ii", out_signature="")
    def Activate(self, x, y):
        print(f"tray: activate {self.props['Id']}", file=sys.stderr, flush=True)

    @dbus.service.method(SNI, in_signature="ii", out_signature="")
    def SecondaryActivate(self, x, y):
        print(f"tray: secondary {self.props['Id']}", file=sys.stderr, flush=True)

    @dbus.service.method(SNI, in_signature="ii", out_signature="")
    def ContextMenu(self, x, y):
        pass

    @dbus.service.method(SNI, in_signature="is", out_signature="")
    def Scroll(self, delta, orientation):
        print(f"tray: scroll {self.props['Id']} {int(delta)} {orientation}", file=sys.stderr, flush=True)

    @dbus.service.signal(SNI, signature="")
    def NewIcon(self):
        pass


def main():
    DBusGMainLoop(set_as_default=True)
    conns = []
    for n, spec in enumerate(ITEMS):
        conn = dbus.SessionBus(private=True)
        name = dbus.service.BusName(f"org.kde.StatusNotifierItem-{n + 1}-{spec[0]}", conn)
        conns.append((conn, name, Item(conn, *spec)))
    pending = list(conns)

    def register():
        bus = dbus.SessionBus()
        if not bus.name_has_owner(WATCHER):
            return True
        for conn, name, _ in pending:
            w = conn.get_object(WATCHER, "/StatusNotifierWatcher")
            w.RegisterStatusNotifierItem(name.get_name(), dbus_interface=WATCHER)
        print(f"tray: {len(pending)} items registered", file=sys.stderr, flush=True)
        return False

    if register():
        GLib.timeout_add(200, register)
    GLib.MainLoop().run()


main()
