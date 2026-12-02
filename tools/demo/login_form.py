#!/usr/bin/env python3
# The demo's sign-in page (149): an invented webmail's sign-in ("Northwind
# Mail", no real brand) drawn in GTK 3 like a page in a small browser window,
# app id (window class) northwind, which the demo's logins name as
# app://northwind. It opens with the focus on its button; SIGUSR1 moves the
# focus to the email field, where the vault's autofill bubble opens.
#   login_form.py
import signal
import sys
import warnings

import gi

gi.require_version("Gtk", "3.0")
gi.require_version("Gdk", "3.0")
from gi.repository import Gdk, GLib, Gtk  # noqa: E402

warnings.filterwarnings("ignore", category=DeprecationWarning)
# The Wayland app id (the window class the vault matches) is the program name.
GLib.set_prgname("northwind")

# The page's colours are GTK's named colours, as a browser maps the system
# theme into a page that follows prefers-color-scheme: the light defaults
# below are the page's own, and the user's gtk.css (USER priority, above
# this APPLICATION one) overrides them; in the demo that is the theming
# app's gtk.css, @imported from gtk-3.0/gtk.css as a real install does
# (GTK 3 reads it at start).
CSS = b"""
@define-color window_bg_color #f4f6fa;
@define-color window_fg_color #1f2633;
@define-color view_bg_color #ffffff;
@define-color view_fg_color #1f2633;
@define-color headerbar_bg_color #e6e9ef;
@define-color card_bg_color #ffffff;
@define-color accent_bg_color #0f766e;
@define-color accent_fg_color #ffffff;
@define-color accent_color #0f766e;
window { background: @window_bg_color; }
.chrome { background: @headerbar_bg_color; border-bottom: 1px solid alpha(@window_fg_color, 0.12);
          padding: 10px 16px; }
.nav { color: alpha(@window_fg_color, 0.55); font-size: 18px; }
.address { background: @view_bg_color; border: 1px solid alpha(@window_fg_color, 0.14); border-radius: 18px;
           padding: 7px 18px; }
.scheme, .path { color: alpha(@view_fg_color, 0.5); font-size: 14px; }
.host { color: @view_fg_color; font-size: 14px; font-weight: 600; }
.site { padding: 18px 40px; }
.logo { background: @accent_bg_color; color: @accent_fg_color; border-radius: 10px; font-size: 18px;
        font-weight: 800; min-width: 36px; min-height: 36px; }
.sitename { color: @window_fg_color; font-size: 18px; font-weight: 700; }
.sitelink { color: alpha(@window_fg_color, 0.7); font-size: 14px; }
.card { background: @card_bg_color; border: 1px solid alpha(@window_fg_color, 0.1); border-radius: 16px;
        padding: 36px 40px; box-shadow: 0 12px 32px alpha(black, 0.10); }
.title { color: @window_fg_color; font-size: 26px; font-weight: 700; }
.sub { color: alpha(@window_fg_color, 0.7); font-size: 14px; }
label.field { color: alpha(@window_fg_color, 0.85); font-size: 13px; font-weight: 600; margin-top: 8px; }
entry { background: @view_bg_color; color: @view_fg_color; border: 1px solid alpha(@view_fg_color, 0.2);
        border-radius: 10px; padding: 10px 14px; min-height: 22px; caret-color: @accent_color;
        box-shadow: none; font-size: 15px; }
entry:focus { border-color: @accent_color; box-shadow: 0 0 0 3px alpha(@accent_color, 0.18); }
button.signin { background: @accent_bg_color; color: @accent_fg_color; border: none; border-radius: 10px;
                padding: 11px; font-weight: 700; font-size: 15px; box-shadow: none; text-shadow: none; }
checkbutton label { color: alpha(@window_fg_color, 0.7); font-size: 13px; }
checkbutton check { background: @view_bg_color; border: 1px solid alpha(@view_fg_color, 0.3);
                    box-shadow: none; -gtk-icon-shadow: none; }
.link { color: @accent_color; font-size: 13px; font-weight: 600; }
.foot { color: alpha(@window_fg_color, 0.7); font-size: 13px; }
"""


def styled(widget, *classes):
    for c in classes:
        widget.get_style_context().add_class(c)
    return widget


def label(text, *classes, xalign=0):
    return styled(Gtk.Label(label=text, xalign=xalign), *classes)


def chrome():
    bar = styled(Gtk.Box(spacing=14), "chrome")
    for glyph in ("←", "→", "↻"):
        bar.pack_start(label(glyph, "nav"), False, False, 0)
    address = styled(Gtk.Box(spacing=0), "address")
    address.pack_start(label("https://", "scheme"), False, False, 0)
    address.pack_start(label("mail.northwind.example", "host"), False, False, 0)
    address.pack_start(label("/signin", "path"), False, False, 0)
    bar.pack_start(address, True, True, 8)
    return bar


def site_header():
    head = styled(Gtk.Box(spacing=12), "site")
    logo = label("N", "logo", xalign=0.5)
    logo.set_valign(Gtk.Align.CENTER)
    head.pack_start(logo, False, False, 0)
    head.pack_start(label("Northwind Mail", "sitename"), False, False, 0)
    head.pack_end(label("Help", "sitelink"), False, False, 0)
    head.pack_end(label("Pricing", "sitelink"), False, False, 12)
    return head


def main():
    app = Gtk.Application(application_id="org.spectra.DemoSignIn")

    def activate(a):
        prov = Gtk.CssProvider()
        prov.load_from_data(CSS)
        Gtk.StyleContext.add_provider_for_screen(Gdk.Screen.get_default(), prov,
                                                 Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION)
        w = Gtk.ApplicationWindow(application=a, title="Sign in · Northwind Mail")
        w.set_default_size(1280, 900)
        page = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        page.pack_start(chrome(), False, False, 0)
        page.pack_start(site_header(), False, False, 0)

        card = styled(Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6), "card")
        card.set_size_request(440, -1)
        card.set_halign(Gtk.Align.CENTER)
        card.set_valign(Gtk.Align.CENTER)
        card.pack_start(label("Sign in", "title"), False, False, 0)
        card.pack_start(label("to continue to Northwind Mail", "sub"), False, False, 0)
        card.pack_start(Gtk.Box(), False, False, 6)

        user = Gtk.Entry(placeholder_text="name@example.com")
        user.get_accessible().set_name("Email")
        pw = Gtk.Entry(visibility=False, placeholder_text="Password")
        pw.set_input_purpose(Gtk.InputPurpose.PASSWORD)
        pw.get_accessible().set_name("Password")

        # GTK's own Tab binding misses wtype's keymaps (it looks the key up
        # again by its keycode): the field moves on itself.
        def tab(_w, ev):
            if ev.keyval in (Gdk.KEY_Tab, Gdk.KEY_KP_Tab):
                pw.grab_focus()
                return True
            return False

        user.connect("key-press-event", tab)
        for text, entry in (("Email", user), ("Password", pw)):
            card.pack_start(label(text, "field"), False, False, 0)
            card.pack_start(entry, False, False, 0)
        row = Gtk.Box(spacing=8)
        row.pack_start(Gtk.CheckButton(label="Keep me signed in"), False, False, 0)
        row.pack_end(label("Forgot password?", "link"), False, False, 0)
        card.pack_start(row, False, False, 10)
        button = styled(Gtk.Button(label="Sign in"), "signin")
        card.pack_start(button, False, False, 4)
        foot = Gtk.Box(spacing=6, halign=Gtk.Align.CENTER)
        foot.pack_start(label("New to Northwind?", "foot"), False, False, 0)
        foot.pack_start(label("Create an account", "link"), False, False, 0)
        card.pack_start(foot, False, False, 12)

        body = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        body.pack_start(card, True, False, 0)
        page.pack_start(body, True, True, 0)
        w.add(page)
        w.show_all()
        button.grab_focus()

        def to_user():
            user.grab_focus()
            # Where the field sits in the window, for placing the demo's pointer.
            x, y = user.translate_coordinates(w, 0, 0)
            a = user.get_allocation()
            print(f"field {x} {y} {a.width} {a.height} window {w.get_allocated_width()} "
                  f"{w.get_allocated_height()}", file=sys.stderr, flush=True)
            return True

        GLib.unix_signal_add(GLib.PRIORITY_DEFAULT, signal.SIGUSR1, to_user)

    app.connect("activate", activate)
    app.run(None)


if __name__ == "__main__":
    main()
