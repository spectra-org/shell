pragma Singleton

import Quickshell
import QtQuick

// The connect state's words and glyph per app.
Singleton {
    function title(app: string): string {
        return ({
                music: "Music",
                calendar: "Calendar",
                home: "Home"
            })[app] ?? app;
    }
    function glyph(app: string): string {
        return ({
                music: "library_music",
                calendar: "calendar_month",
                home: "home"
            })[app] ?? "apps";
    }
}
