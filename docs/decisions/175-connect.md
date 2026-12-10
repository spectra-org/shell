# 175 Connect: the phone app renamed, several devices on screen
Status: accepted (you: the name, one bar entry per device, "build both now"); looks pending (mockup Connect) · Source: you (2026-12-10: "phone … its not really fitting name, maybe change it to something more along the lines of kdeconnect so it makes more sense when used with stuff other than phones, i can currently connect with other devices that have it installed too, is this integration able to manage multiple devices at once btw? would be good if it could"; picks: the name "connect", one bar entry per device, both built now) + inferred (marked)

**Supersedes in 170:** the names (`phone` → `connect`: the repo and app `spectra-connect`, `connect-core`, `crates/connect-client`, `[connect]` and connect.toml, the bar entry `connect`, the rules `connect.*`, the shell's `{"type":"connect",…}`); PB1's one entry for "the main phone" (`phone.js` `main`/`shown`, `[phone] device`); PL2's one phone row. Everything else in 170 stands.

**Decision:**
- **Rename (you):** the mechanical rename is its own change, done beside this one; no alias for `phone` (nothing is released yet).
- **One bar entry per device (you):** `connect` in `[bar] entries` becomes one slot per paired device in reach. Each has its glyph by KDE Connect's device type (`smartphone`, `tablet_android`, `laptop`, `desktop_windows`, `tv`, `devices` for unknown), its battery, and its own popout: PP1 for that device, with only the actions its plugins offer (Messages only with SMS).
- **Pairing (you):** one Accept/Reject card per asking device, with its own key. Where: CP1 an entry per asking device (recommended, inferred) or CP2 the cards stacked in the first entry's popout. Strangers in reach (not asking) keep 170's one outlined entry with Pair in its list.
- **Order (inferred):** `[connect] devices = ["Pixel 8", "*"]` (names or ids; `"*"` the rest by name; default `["*"]`: by name); a device it doesn't match is left out of the bar and the lock. Replaces `[phone] device`.
- **Cap (inferred):** `[connect.bar] max_entries` (default 3); the rest fold into a "+n" pill (CO1) whose popout lists them and opens one's PP1 in place; the pill shows the strongest dot it folds.
- **Away (inferred):** `[connect.bar] away = "hide"` (AW1, recommended) or `"dim"` (AW2: outline glyph, last seen, actions off).
- **Bar look:** CB1 battery ring, CB2 percent under the glyph, CB3 glyph only with a peach dot when low (recommended: your PB1 plus the dot); `[connect.bar] look`.
- **Lock (inferred):** PL2 with one row per paired device in reach that has a battery, in the bar's order, capped by `max_entries`; messages counted per phone at "full".
- **Messages window (inferred):** one device at a time as built; a device chip in the status line when two or more devices have SMS. **Files:** nothing new: Places has one row per browsable device and "Send to" one per device already (170, as built).
- **CLI (inferred):** already per device (`<device>`: name, id or a unique start); `-` or none: the first device in reach in the `devices` order.
- **Rules (inferred):** `"connect.connected" = true|false` means any device (one in reach; none); `{ device = "Pixel 8", is = true }` names one; `"connect.battery" = { below = 15, device = "…" }` with `device` optional, a trigger per device.
- **Notifications (inferred):** forwarded ones show the device's name in the card's header (the kind's glyph, "Pixel 8 · Chat").

**Why:** KDE Connect pairs computers, tablets and TVs too; the 170 shell showed one phone and hid the rest.

**Flaws:**
- Every entry is 32 px of the left bar; three devices plus audio crowd the bottom (hence the cap).
- Two devices of one kind look alike in CB1/CB3: only the order and the hover tell them apart.
- `can` comes from plugins kdeconnectd loads only while a device is reachable, so an away device's popout can't tell "never" from "away": needs kdeconnectd's `supportedPlugins` in the model (inferred, a connect-core change).
- Anyone on the network can ask to pair: with CP1 each request takes a slot until answered or timed out (the cap holds it).
- Unchecked: whether kdeconnectd's forwarded notifications name their device at all (summary, app name or a hint); if not, the server can't add it.
- Rules over "any device" are vaguer than 170's one phone; a laptop coming in reach now fires `connect.connected`.

**Mockups:** docs/designs/mockups/Connect.dc.html

**Open:** your picks: CB1–CB3, AW1/AW2, CO1 and its default, CP1/CP2; whether a letter or a name tells two devices of one kind apart; whether the lock shows laptops and tablets or phones only; the rule shape.
