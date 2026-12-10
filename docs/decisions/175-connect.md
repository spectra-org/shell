# 175 Connect: the phone app renamed, one bar entry, a menu and a window
Status: accepted (you: the name, one entry + menu + window); looks picked: CE2, CM2, CW1 (you, 2026-12-10: "CE2 CM2 CW1") · Source: you (2026-12-10: "phone … its not really fitting name, maybe change it to something more along the lines of kdeconnect so it makes more sense when used with stuff other than phones, i can currently connect with other devices that have it installed too, is this integration able to manage multiple devices at once btw? would be good if it could"; picked the name "connect"; after round 1's boards: "now that i see it maybe not per device bar entries, rather have a more proper menu + window") + inferred (marked)

**Supersedes in 170:** the names (`phone` → `connect`: the repo and app `spectra-connect`, `connect-core`, `crates/connect-client`, `[connect]` and connect.toml, the bar entry `connect`, the rules `connect.*`, the shell's `{"type":"connect",…}`); PP1 (one device's popout) by the menu; PS1 (the messages window) by the window's Messages page; PL2's one phone row; `[phone] device`. PB1's glyph and dots carry over into CE1.

**Decision:**
- **Rename (you):** a mechanical change of its own beside this one; no `phone` alias (nothing released).
- **One bar entry (you):** `connect` stays one slot. CE1 the first device's glyph (the `devices` order) with 170's dots and a count badge when 2+ are in reach, or CE2 a `devices` glyph with the count under it and the dots summed over all devices (recommended, inferred).
- **The menu (you: "a more proper menu"):** the popout lists every paired device as a row (the kind's glyph, name, status, charge; away ones dimmed at the end); pairing requests on top with the key and Accept/Reject, one card per asking device; "Open Connect" and "Pair a new device…" at the bottom; ↑/↓, Enter, Esc when pinned. CM1 rows expand in place to the actions, CM2 one action strip for the selected row (recommended, inferred), CM3 a compact list whose rows open the window.
- **The window (you: "a proper window"):** `spectra-connect`, a kit AppWindow in the app's own qs process; the messages window becomes its Messages page (`spectra-connect messages [device]` opens there). CW1 devices in a sidebar (with the strangers in reach and "Pair a new device…") and the device's page with tabs (recommended, inferred), or CW2 device cards as the home and a full-width page with Back. Pages (inferred): Overview (actions, battery, network, storage), Messages (SMS devices only), Files (storage roots open in Files, plus Send; no second file browser), Commands, Notifications (what it forwarded, from the history), Settings (plugins, the key, Unpair). Pairing in the window: a stranger → Pair → both keys → paired; a request from the other side as a banner over any page.
- **Away devices (inferred):** in the window always; in the menu `[connect.menu] away = "show"` (dimmed, last) or `"hide"`; their page shows last seen, the last known charge, actions off.
- **Order (inferred):** `[connect] devices = ["Pixel 8", "*"]` (names or ids; `"*"` the rest by name; default `["*"]`) for the menu, the window, the lock and CE1's first device; replaces `[phone] device`. `[connect.menu] max_rows` (default 6), then "n more in Connect".
- **Lock (kept from round 1, you didn't object):** PL2 with one battery row per paired device in reach that has a battery, in the `devices` order; messages counted per phone at "full".
- **Notifications (inferred):** forwarded ones name their device in the card's header. **Files:** unchanged (one Places row per browsable device, "Send to" per device, 170 as built).
- **CLI (inferred):** `spectra-connect app open [device] [--page …]`; the actions take `<device>` as before; `-` or none: the first device in reach in the `devices` order.
- **Rules (inferred):** `"connect.connected" = true|false` (any device) or `{ device = "…", is = … }`; `"connect.battery" = { below = 15, device = "…" }`, `device` optional.

**Not picked (you changed to menu + window):** round 1's one bar entry per device: CB1 battery ring, CB2 percent under the glyph, CB3 glyph + low dot; CO1 the rest folded into "+n" (`max_entries`); AW1 hidden / AW2 dimmed away entries; CP1 an entry per asking device / CP2 the request cards stacked in one popout. Their tiles stay at the end of the board.

**Why:** KDE Connect pairs computers, tablets and TVs too; one entry keeps the bar calm, the menu covers the quick actions, the window holds the rest that KDE's own apps did (messages, pairing, settings).

**Built (shell branch `connect-menu`, connect branch `window`; status stays accepted until merged):** the shell side: CE2 as the default bar entry and CE1 kept as `[connect.bar] look = "main"` (gallery ConnectBar, ConnectBarMain); the CM2 menu (request cards, rows in the order, away dimmed or hidden, `max_rows` with "n more in Connect", the strip with p f s m r, Open Connect o, Pair a new device… n; gallery ConnectPopout, ConnectMenuStates); a lock battery row per listed device in reach; launcher rows per device; the rules with `device`; `[connect] devices` replaces `device`; forwarded notifications name their device (kdeconnectd sets `x-kdeconnect-source-device` and `x-kde-origin-name` to the device name, 26.08.3 plugins/notifications/notification.cpp). "Pair a new device…" opens the window as it is (no pairing page in `--page`). The window (CW1) is the connect repo's part.

**Flaws:**
- `can` comes from plugins kdeconnectd loads only while a device is reachable: an away device's page can't tell "never" from "away" without kdeconnectd's `supportedPlugins` in the model (a connect-core change).
- Settings: kdeconnectd has no per-device alias (the name is the device's own, set there), which apps forward notifications is set on the phone, and per-device plugin switches need checking against kdeconnectd 26.08's D-Bus interface.
- CE1 brings back a "main device"; its count digit (10 px) is under the type scale. CE2 is 46 px tall and hides which device is low.
- CM1 changes the popout's height as rows open; CM2's strip follows the pointer across rows; CM3 puts Find my phone a window away.
- CW1 needs ~1100 px for Messages' two panes inside a page; CW2 makes switching devices two steps.
- More app: the window grows from one page (messages) to six; Files and the launcher keep their own paths to the same actions.
- Unchecked: whether kdeconnectd's forwarded notifications name their device at all.

**Mockups:** docs/designs/mockups/Connect.dc.html (round 2; round 1 at its end)

**Open:** (picked: CE2, CM2, CW1, you, 2026-12-10: "CE2 CM2 CW1"; the rest of the recommendations taken as defaults: all six tabs, Messages only with SMS, `[connect.menu] away = "show"`, `max_rows = 6`, the `devices` order) the tab set (Notifications and Commands as their own tabs or inside Overview); whether the lock shows tablets and laptops or phones only; the rule shape.
