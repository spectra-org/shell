import Quickshell
import QtQuick
import "trayMatch.js" as M

// Tests for tray groups by desktop category (137) against fake desktop
// entries. Run with run.sh (it copies shell/modules/bar/trayMatch.js next
// to this file). Prints "TRAYMATCH OK <n>" or "TRAYMATCH FAIL ..." lines.
ShellRoot {
    Component.onCompleted: {
        let n = 0;
        let fails = 0;
        function eq(name, got, want) {
            n++;
            const g = JSON.stringify(got), w = JSON.stringify(want);
            if (g !== w) {
                fails++;
                console.log("TRAYMATCH FAIL " + name + ": got " + g + " want " + w);
            }
        }
        const app = (id, o) => Object.assign({
                id: id,
                name: "",
                startupClass: "",
                command: [],
                categories: []
            }, o);
        const apps = [app("signal.desktop", {
                name: "Signal",
                command: ["signal-desktop", "--no-sandbox", "%U"],
                categories: ["Network", "InstantMessaging", "Chat"]
            }), app("com.rtosta.zapzap", {
                name: "ZapZap",
                command: ["zapzap"],
                categories: ["Network", "InstantMessaging"]
            }), app("vesktop.desktop", {
                name: "Vesktop",
                startupClass: "vesktop",
                categories: ["Network", "InstantMessaging"]
            }), app("org.example.wrapper", {
                name: "Odd Name",
                startupClass: "oddclass",
                command: ["/usr/bin/env", "oddexe"],
                categories: ["Network", "InstantMessaging"]
            }), app("bitwarden.desktop", {
                name: "Bitwarden",
                categories: ["Utility"]
            }), app("steam.desktop", {
                name: "Steam",
                command: ["steam", "%U"],
                categories: ["Network", "Game"]
            })];
        const item = (id, title) => ({
                    id: id,
                    title: title ?? ""
                });

        // entryFor: id or title against desktop file name, class, exe, name
        eq("electron id -> file name", M.entryFor(item("Signal_status_icon_1"), apps)?.id, "signal.desktop");
        eq("reverse-DNS id", M.entryFor(item("com.rtosta.zapzap"), apps)?.id, "com.rtosta.zapzap");
        eq("title when id is useless", M.entryFor(item("chrome_status_icon_1", "ZapZap"), apps)?.id, "com.rtosta.zapzap");
        eq("exe name", M.entryFor(item("signal-desktop"), apps)?.id, "signal.desktop");
        eq("startup class", M.entryFor(item("oddclass"), apps)?.id, "org.example.wrapper");
        eq("exe behind env", M.entryFor(item("oddexe"), apps)?.id, "org.example.wrapper");
        eq("name", M.entryFor(item("x", "Odd Name"), apps)?.id, "org.example.wrapper");
        eq("file name beats a name", M.entryFor(item("vesktop"), [app("a.desktop", {
                name: "Vesktop"
            }), app("vesktop.desktop")])?.id, "vesktop.desktop");
        eq("unknown item", M.entryFor(item("nothing-here"), apps), null);
        eq("empty item", M.entryFor(item(""), apps), null);
        eq("no apps", M.entryFor(item("signal"), []), null);
        eq("no apps (undefined)", M.entryFor(item("signal"), undefined), null);
        eq("short key is not a prefix match", M.entryFor(item("sig"), apps), null);

        // assign with categories
        const g = [
            {
                name: "chat",
                items: [],
                categories: ["InstantMessaging"]
            },
            {
                name: "net",
                items: [],
                categories: ["Network"]
            }
        ];
        const items = [item("Signal_status_icon_1"), item("steam"), item("bitwarden"), item("unknown")];
        eq("categories fill groups", M.assign(items, g, {}, apps), [0, 1, -1, -1]);
        eq("no apps: as before", M.assign(items, g, {}, []), [-1, -1, -1, -1]);
        eq("apps omitted: as before", M.assign(items, g, {}), [-1, -1, -1, -1]);
        const g2 = [
            {
                name: "chat",
                items: [],
                categories: ["InstantMessaging"]
            },
            {
                name: "pinned",
                items: ["signal-desktop"]
            }
        ];
        eq("explicit item beats category", M.assign(items, g2, {}, apps), [1, -1, -1, -1]);
        eq("placed beats category", M.assign(items, g, {
            signal: "net"
        }, apps), [1, 1, -1, -1]);
        eq("placed none beats category", M.assign(items, g, {
            signal: ""
        }, apps), [-1, 1, -1, -1]);
        const g3 = [
            {
                name: "net",
                categories: ["Network"]
            },
            {
                name: "chat",
                categories: ["InstantMessaging"]
            }
        ];
        eq("first group wins", M.assign([item("zapzap")], g3, {}, apps), [0]);
        eq("missing categories key", M.assign(items, [
            {
                name: "x",
                items: []
            }
        ], {}, apps), [-1, -1, -1, -1]);

        console.log(fails === 0 ? "TRAYMATCH OK " + n : "TRAYMATCH FAIL count " + fails);
        Qt.quit();
    }
}
