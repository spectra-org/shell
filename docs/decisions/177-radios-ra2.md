# 177 Radios: glyphs never vanish, one shared airplane block (RA2)
Status: accepted (you, 2026-12-11: "RA2"); built on try, live test pending · Source: you (2026-12-11: "bluetooh+wifi bar entries … both have airplane mode, airplane has the circle too, and bluetooth is gone when i activate it and no mention of bluetooth on the airplane thing, only wifi, maybe unify both things into one or figure out a different solution", then "RA2") + inferred (marked)

**Decision:** RA2 from the Radios board (`docs/designs/mockups/Radios.dc.html`: now, RA1 one Connections popout, RA2, RA3 a plane slot while on, RA4 Caelestia's quick toggles). Amends 166's AP1 behaviour; NW3 and BT1 (separate glyphs and popouts) stay.
- **Glyphs never vanish.** Wi-Fi off, by its switch or airplane mode: `signal_wifi_off`, dimmed (outline). Bluetooth off: `bluetooth_disabled`, dimmed. Both stay hoverable and open their popouts, so a radio off by its own switch can always be turned back on from the bar. Only missing hardware (no Wi-Fi card, no adapter) drops a slot. No plane glyph in the bar; airplane mode no longer turns the Wi-Fi slot into a plane.
- **One shared airplane block** on top of both popouts, identical in both: "Airplane mode" with "Turns Wi-Fi and Bluetooth off" when off; when on, tinted primary-container with "On · Wi-Fi and Bluetooth are off". Left out without rfkill.
- **In airplane mode** each radio's own switch turns it back on and airplane mode stays on (`radio_block`, as before); the popout's note says so ("Off by airplane mode. Turn it on here …; airplane mode stays on.").
- **Hover:** no ring or circle (barfix, 166), like the other pill entries.
- Inferred: once a radio is back on during a flight, the block says which ("On · Wi-Fi back on", "On · Bluetooth back on", "On · Wi-Fi and Bluetooth back on") instead of claiming both are off. The slots' accessible names say "off by airplane mode". A wire keeps the LAN glyph in airplane mode.

**Why:** Bluetooth vanished while off (its popout held the only switch to bring it back), airplane mode took over the Wi-Fi slot and named only Wi-Fi, and the airplane row did not say what it does.

**Flaws:**
- In the bar, airplane mode looks like both radios turned off by hand; only the popout's tinted block tells them apart (RA3's plane slot would add it as an option).
- The airplane switch still sits in two popouts (the same state in both).

**Open:**
- Whether the plane is missed in the bar after living with it (then RA3 as `[bar.status] airplane_glyph`).
- RA4's device glyphs under Bluetooth as an option (`[bar.status] devices`), not built.
