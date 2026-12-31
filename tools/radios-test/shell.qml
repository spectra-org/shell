import Quickshell
import QtQuick
import "glyphs.js" as G
import "item.js" as W
import "btitem.js" as B

// Tests for the status pill's radio glyphs (177 RA2). Run with run.sh (it
// copies shell/designs/minimal/radios/glyphs.js, nodes/network/item.js and
// nodes/bluetooth/item.js (as btitem.js) next to this file). Prints
// "RADIOS OK <n>" or "RADIOS FAIL ..." lines.
ShellRoot {
    Component.onCompleted: {
        let n = 0;
        let fails = 0;
        function eq(name, got, want) {
            n++;
            const g = JSON.stringify(got), w = JSON.stringify(want);
            if (g !== w) {
                fails++;
                console.log("RADIOS FAIL " + name + ": got " + g + " want " + w);
            }
        }
        const home = {
            name: "Home-5G",
            signal: 1,
            connecting: false
        };
        const net = o => Object.assign({
                present: true,
                enabled: true,
                wired: null,
                connectivity: "full",
                current: home
            }, o);
        const phones = {
            name: "WH-1000",
            connected: true,
            battery: 72
        };
        const bt = o => Object.assign({
                present: true,
                enabled: true,
                paired: [phones]
            }, o);
        const all = ["wifi", "bluetooth", "battery"];
        const look = l => l === null ? null : [l.glyph, l.tone];

        eq("wifi connected", look(W.wifi(net({}))), ["signal_wifi_4_bar", "status"]);
        eq("wifi off: dimmed off-glyph", look(W.wifi(net({
            enabled: false,
            current: null
        }))), ["signal_wifi_off", "quiet"]);
        eq("wifi off by airplane mode: no plane", look(W.wifi(net({
            enabled: false,
            current: null
        }), true)), ["signal_wifi_off", "quiet"]);
        eq("wired wins over off", look(W.wifi(net({
            enabled: false,
            current: null,
            wired: {
                speed: 1000
            }
        }))), ["lan", "status"]);
        eq("bt connected", look(B.look(bt({}))), ["bluetooth_connected", "active"]);
        eq("bt idle", look(B.look(bt({
            paired: []
        }))), ["bluetooth", "normal"]);
        eq("bt off: dimmed, not gone", look(B.look(bt({
            enabled: false
        }))), ["bluetooth_disabled", "off"]);
        eq("bt without an adapter: gone", B.items(bt({
            present: false
        }), false), []);
        eq("bt item: its popout", B.items(bt({}), false).map(i => [i.id, i.popout, i.actions.primary]), [["bluetooth", "bluetooth-popout", "popout"]]);
        eq("bt device glyphs", ["audio-headphones", "input-keyboard", "phone", "audio-card", ""].map(G.device), ["headphones", "keyboard", "smartphone", "speaker", "bluetooth"]);

        eq("normal: every slot", G.shown(all, true, true, true), all);
        eq("airplane: both radios stay", G.shown(all, true, B.items(bt({
            enabled: false
        }), false).length > 0, true), all);
        eq("bt off by its switch: stays", G.shown(all, true, B.items(bt({
            enabled: false
        }), false).length > 0, true), all);
        eq("desktop: nothing", G.shown(all, false, B.items(bt({
            present: false
        }), false).length > 0, false), []);
        eq("lone bluetooth entry while off", G.shown(["bluetooth"], true, B.items(bt({
            enabled: false
        }), false).length > 0, false), ["bluetooth"]);

        eq("labels: airplane", [W.label(net({
                enabled: false,
                current: null
            }), true), B.label(bt({
                enabled: false
            }), true)], ["Wi-Fi, off by airplane mode", "Bluetooth, off by airplane mode"]);
        eq("labels: normal", [W.label(net({}), false), B.label(bt({}), false)], ["Wi-Fi, Home-5G 100 %", "Bluetooth, WH-1000 72 %"]);

        eq("item: none without a device", W.items(net({
            present: false
        }), false), []);
        eq("item: a portal warns", W.items(net({
            connectivity: "portal"
        }), false)[0].tone, "warn");
        eq("item: connecting pulses", W.items(net({
            current: Object.assign({}, home, {
                connecting: true
            })
        }), false)[0].busy, true);

        eq("note off", G.airplaneNote(false, true, true), "Turns Wi-Fi and Bluetooth off");
        eq("note on", G.airplaneNote(true, false, false), "On · Wi-Fi and Bluetooth are off");
        eq("note on, wifi back", G.airplaneNote(true, true, false), "On · Wi-Fi back on");
        eq("note on, bt back", G.airplaneNote(true, false, true), "On · Bluetooth back on");
        eq("note on, both back", G.airplaneNote(true, true, true), "On · Wi-Fi and Bluetooth back on");

        console.log(fails === 0 ? "RADIOS OK " + n : "RADIOS FAILED " + fails + " of " + n);
        Qt.quit();
    }
}
