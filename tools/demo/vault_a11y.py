#!/usr/bin/env python3
# org.a11y.Bus on the sandbox's private session bus, as spectra-org/vault/tools/vault-test
# atspi.sh does: GetAddress gives the private accessibility bus; the
# org.a11y.Status switch starts off and the vault turns it on (autofill's
# `accessibility`), with PropertiesChanged as the real bus launcher sends.
#   vault_a11y.py <accessibility bus address>
import sys

from gi.repository import Gio, GLib

XML = """<node><interface name="org.a11y.Bus"><method name="GetAddress"><arg type="s" direction="out"/></method></interface>
<interface name="org.a11y.Status"><property name="IsEnabled" type="b" access="readwrite"/>
<property name="ScreenReaderEnabled" type="b" access="read"/></interface></node>"""
node = Gio.DBusNodeInfo.new_for_xml(XML)
state = {"on": False}


def call(conn, sender, path, iface, method, params, inv):
    inv.return_value(GLib.Variant("(s)", (sys.argv[1],)))


def prop(conn, sender, path, iface, name):
    return GLib.Variant("b", state["on"] if name == "IsEnabled" else False)


def setp(conn, sender, path, iface, name, value):
    state["on"] = value.get_boolean()
    conn.emit_signal(None, path, "org.freedesktop.DBus.Properties", "PropertiesChanged",
                     GLib.Variant("(sa{sv}as)", (iface, {name: value}, [])))
    return True


def got(conn, name):
    for i in node.interfaces:
        conn.register_object("/org/a11y/bus", i, call, prop, setp)


Gio.bus_own_name(Gio.BusType.SESSION, "org.a11y.Bus", 0, got, None, None)
GLib.MainLoop().run()
