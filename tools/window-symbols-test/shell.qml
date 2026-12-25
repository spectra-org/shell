import Quickshell
import QtQuick
import "ownWindows.js" as W

// Tests for Spectra's own windows in the bar's workspace glyphs (102). Run
// with run.sh (it copies shell/modules/bar/ownWindows.js next to this
// file). Prints "WINSYM OK <n>" or "WINSYM FAIL ..." lines, then quits.
ShellRoot {
    Component.onCompleted: {
        let n = 0;
        let fails = 0;
        function eq(name, got, want) {
            n++;
            if (got !== want) {
                fails++;
                console.log("WINSYM FAIL " + name + ": got " + JSON.stringify(got) + " want " + JSON.stringify(want));
            }
        }
        // Own app ids (the music app's own process, 102).
        eq("music app id", W.symbol("spectra-music", ""), "music_note");
        eq("music app id, any title", W.symbol("spectra-music", "whatever"), "music_note");
        eq("home app id", W.symbol("spectra-home", ""), "home");
        eq("calendar app id", W.symbol("spectra-calendar", ""), "calendar_month");
        eq("passwords app id", W.symbol("spectra-vault", ""), "key");
        // The shell's process (class spectra): by exact title only.
        eq("shell: music", W.symbol("spectra", "Spectra Music"), "music_note");
        eq("shell: home", W.symbol("spectra", "Spectra Home"), "home");
        eq("shell: calendar", W.symbol("spectra", "Spectra Calendar"), "calendar_month");
        eq("shell: settings", W.symbol("spectra", "Spectra Settings"), "settings");
        eq("shell: welcome", W.symbol("spectra", "Spectra Welcome"), "waving_hand");
        eq("shell: other title", W.symbol("spectra", "Something else"), "looks");
        eq("shell: no title", W.symbol("spectra", ""), "looks");
        eq("shell: not exact", W.symbol("spectra", "spectra music"), "looks");
        eq("shell: prefix only", W.symbol("spectra", "Spectra Music - x"), "looks");
        eq("shell: undefined title", W.symbol("spectra", undefined), "looks");
        // Other apps: never by title, the caller's desktop lookup decides.
        eq("other app with our title", W.symbol("firefox", "Spectra Music"), "");
        eq("kitty", W.symbol("kitty", "Spectra Home"), "");
        eq("empty id", W.symbol("", "Spectra Music"), "");
        eq("near id", W.symbol("spectra-musicx", ""), "");
        eq("undefined id", W.symbol(undefined, undefined), "");

        console.log(fails === 0 ? "WINSYM OK " + n : "WINSYM FAIL " + fails + " of " + n);
        Qt.exit(fails === 0 ? 0 : 1);
    }
}
