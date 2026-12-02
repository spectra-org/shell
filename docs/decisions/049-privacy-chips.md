# 049 Privacy chips: share, microphone, camera
Status: done (PR1 merged 2026-11-27, spectra 0.3.0); round 2 done (PC2, merged 2026-11-29) · Source: you + inferred

**Decision:** The sharing strip (029) gets a bar entry `privacy` alongside it: chips for screen sharing, the microphone and the camera (you: "a variation of the first", PR1). There's no panel (you): a chip is a switch, and hovering it names the apps using it.

**Chips:**
- **Screen share:** an indicator only, lit while a share runs. The hover names the app and the shared monitors. Stopping a share is the sharing app's job, so spectra doesn't offer it.
- **Microphone, a switch (you: "dont allow, allow"):**
  - A click blocks it: every input source is muted through PipeWire.
  - Another click allows it again: the sources go back to how they were.
  - While blocked, the chip is crossed out in red. Filled orange means an app is recording right now.
- **Camera, an indicator for now (you: "full block at some point, for now indicator is fine"):** it lights up while an app has the camera open, and the hover names it.
- `[bar] privacy.show = "used"` (default: a chip appears while in use or blocked) | `"always"` (dim outlines when idle).
- The look comes from 048. PR1 chips are the default; PR2 (one pill) and PR3 (dots) are variants.

**How (inferred):**
- The microphone runs in the shell through Quickshell's PipeWire: input streams for "in use", and the `muted` state of the sources for the block.
- The camera runs in the daemon. It checks which of your own processes have `/dev/video*` open: it reads `/proc` every 2 s while the bar shows the entry, which needs no root. It publishes only that a camera is in use and the app names, never window titles (009).
- The share chip uses the existing sharing state (029). Built by 101 as the default (`[sharing.indicator] look = "chip"`, the strip deleted); `privacy` will show this same chip.

**Built (inferred, 2026-11-27):**
- `"privacy"` is a bar entry, not in the default entries (add it to `[bar] entries`); `[bar.privacy] show` (per monitor too). It holds the 101 share chip (with 130's PB1 dot) unless a `"sharing"` entry places it; then the modes entry drops its sharing glyph.
- Hover card per chip (bar popout, like the share card) instead of a tooltip: who uses it and what a click does. Right-click pins it; a left click on the camera pins it too.
- The camera watcher sits in the bar feature (it knows whether any bar lists the entry), publishing `state.camera`; no new crate.
- "In use" for the mic leaves out output captures (`stream.capture.sink`, `stream.monitor`) and pavucontrol's "Peak detect" meters. "In use" is a stream existing, not sound flowing.
- The block survives a QML reload (PersistentProperties), not a qs restart: after a restart the sources stay muted and the chip shows allowed.
- Gallery page PrivacyChips (all three styles).
- Fix (2026-11-27, "the mic thing shows up very late"): the entry's `empty` read the chips' `visible`, which is false while the bar hides the empty entry, so once hidden a chip came back only when the bar was rebuilt (config reload, daemon reconnect, QML reload). `empty` now comes from the statuses. PipeWire itself is fast: on a private PipeWire the stream reached `Privacy.micApps` 11-15 ms after `pw-record`/`parecord` started and left within 1 ms of the stop. A stream also counts only once its properties are in, so a level meter or output capture never flashes the chip. Tests: `tools/privacy-test/run.sh`.

**Flaws:**
- **Blocking the mic mutes it for everything,** calls included. It's one switch, not per app.
- **An app can unmute a source itself.** Some call apps do, which would undo the block. spectra mutes it again and shows that this happened (inferred).
- **The camera can't be blocked yet.** A full block for every app needs a system rule you add yourself (later).
- **Polling `/proc` costs a little CPU** while the entry is shown. Apps using the camera through PipeWire are found by both checks.
- **Screen share can't be switched off** from spectra.

**Round 2 (you, 2026-11-27: "privacy design is not great though, could use some more iteration"; picked: "PC2"):**
- **Built: PC2, replacing PR1's look** (PR1 code removed; its mockups and this history stay; no second variant in code, 126). One quiet pill (Look.surfaceColor("high"), workspace-sized slots) with glyphs for the share, mic and camera; the dot rule below; idle glyphs in the outline colour with `show = "always"`. The share glyph joins the pill with 130's PB1 dot (yellow while something is shown, else a pulsing red); hovering it opens the share card, the sharePrivacy key pins it from there. Mic and camera open one combined card: "Privacy", a share row that opens the share card, Microphone (status pill, the allow switch, app rows, the re-mute warning), Camera (status pill, app rows, "can't block yet"). App rows: the desktop entry's icon, found by the stream's portal app id, icon name or binary (`Privacy.micAppIds`; the camera by its process name), else a glyph. Clicks as PR1: left on the mic flips the block. Gallery PrivacyChips shows the six board states and three cards.
- Mockup `docs/designs/mockups/PrivacyChips2` (inferred): PC1 one solid peach pill for everything capturing that grows by the app's icon for a moment; PC2 one quiet pill with a dot per glyph; PC3 bare bar icons, peach with a dot when used, red mic_off when blocked, a card per glyph with a real switch (recommended: looks like the bar's other entries, peach is the only warm colour in it); PC4 today's chips joined into a segmented capsule.
- One rule in every variant: a dot means an app has it open; peach = allowed, red = blocked. Blocked is no longer the loudest state.
- New card in every variant: a status pill, app rows with icons, a switch instead of "Click the chip…" text, 300 wide. PC2/PC4: one card for the whole entry (share row opens the share card).
- What is off today (on the board): discs too heavy next to the bar's bare icons, three colour families (share red, peach 35 % brown, red ring), blocked louder than in use, idle rings read as disabled, three icon weights, a 200-wide card of prose.
- Flaws: PC3 has the smallest hit target look (still 32 px to click) and loses the share chip's disc (130's PB1 dot moves onto a bare glyph); PC1 is loud enough to annoy during a long call; app icons in the card need the app id from PipeWire/`/proc`, which may be missing (then a generic glyph).

**Open:**
- Your live test of PC2 (hover, the switch, the share glyph's card and key).

**Later:** camera block via one NixOS rule (you), per-app mic block, screen-share stop if Hyprland ever offers it.
