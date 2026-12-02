# 052 Bar audio: output indicator and switch
Status: done · Source: you + inferred

**Decision:** The bar's `audio` entry (036) shows which output plays, headphones or speaker, and a click switches to the next output, like your Caelestia patch (an audio-switcher patch in your configuration; you: "more or less be like that and not the weird icon with the number"). Mockups: the canvas's Audio page.

**Look:** `[bar.audio] look = "ring"` (default, AU2; you, after seeing the mockups: "the one with the circle progress … best") | `"output"` (AU1) | `"outputs"` (AU3) | `"bar"` (AU4) | `"volume"` (048's V1, the speaker over the number; kept as an alternative, inferred).
- `output`: just the output's symbol in the bar's status colour.
- `ring`: the symbol inside a thin ring that fills with the volume.
- `outputs`: a small pill with a symbol per output, the active one filled; a click on another switches to it. Only the active output with one output.
- `bar`: the symbol over a short line that fills with the volume.
- **Muted:** the symbol is crossed out (`volume_off`, `headset_off`) in the error colour, in every look. No ready output: `no_sound`.
- **One output only:** the symbol in the quiet colour (nothing to switch).

**Which symbol (inferred):** headphones for headphones, headsets and earbuds, a TV for HDMI or DisplayPort, else a speaker. Read from the PipeWire node's form factor or icon name when it has one, else from its description and name (your patch matched "headphone" and "headset" in the name). `[bar.audio] icons = { "<node name>" = "headphones" | "speaker" | "tv" }` overrides one output.

**Clicks (configurable, you: "so its useful for more than just me"):** `[bar.audio] click = "next-output"` (default; in PipeWire's order, wrapping, any number of outputs), `middle_click = "mute"` (default), `right_click = "popout"` (default: opens the popout pinned), each one of `"next-output" | "mute" | "popout" | "none"`; `scroll = "volume"` (default) | `"output"` (next or previous output) | `"none"`. Volume uses `step` and `max` (036); the OSD (041) shows the number. Unknown values are config errors. `[bar.audio] skip = ["<node name>", …]` leaves outputs out of the switching (inferred: for monitors' HDMI outputs you never use).

**Popout (you: "the AP hover popout", canvas Audio page):** hovering the audio entry opens a popout out of the bar like the tray (050, same `BarPopout`, close delay, right-click pins it). The entry itself keeps working while it is open: a click still switches the output, and the symbol in the bar changes with it (you: "exactly like my patch does").
- **Contents:** an "Output" list (each output with its symbol and name, a check on the active one; a click switches), the output volume as a slider with its number and a mute button; then an "Input" list and slider for the microphone the same way. A slider is limited to `max`.
- **Config:** `[bar.audio.popout] enable = true` (default), `open = "hover"` (default) | `"click"` (only by a click action set to `"popout"`), `sections = ["outputs", "volume", "inputs", "mic"]` (which parts, in that order; unknown names are config errors). `skip` hides outputs from the popout list too; `skip_inputs = ["<node name>"]` does the same for microphones. Per-monitor overrides as for the other bar keys (036).

**Flaws:**
- **Hover popouts flash** when the mouse crosses the bar, as with the tray (050).
- **Guessing the symbol from names** fails for oddly named devices; `icons` fixes one by hand.
- **The volume number is gone** from the bar (except in `volume`); you see it only in the OSD while changing it.
- **Switching moves running streams** only as far as PipeWire does by itself when the default changes (Quickshell sets the default sink).

**Open:**
- none.

**Built (inferred rulings):**
- **Config:** `[bar.audio] look`, `icons`, `skip`, `skip_inputs` (in `[bar.audio]` beside `skip`, not in `.popout`), `click`, `middle_click`, `right_click`, `scroll`, `[bar.audio.popout] enable`, `open`, `sections`. Unknown values, empty node names, an empty `sections` (use `enable = false`) and a section listed twice are config errors. Published in `state.bar` (additive, protocol v1). A per-monitor `audio` replaces the whole table, `popout` included (036).
- **Outputs:** PipeWire nodes of type AudioSink (devices, not streams) in PipeWire's order; inputs the same with AudioSource. All of them are tracked so their properties (form factor, icon name) are known. A skipped output still shows while it is the default.
- **Symbol:** `icons` first, then `device.form-factor` (headphone, headset, hands-free, handset: headphones; tv: TV; speaker, internal, computer, hifi, portable, car: speaker), then the icon names (`device.icon-name`, `device.icon_name`, `node.icon-name`; generic ones like `audio-card-analog` are skipped), then the description and name; else a speaker. Checked on this machine: "Speakers" (icon `audio-speakers`) is a speaker, "Headset" is headphones.
- **Glyphs:** `speaker`, `headphones`, `tv`; muted `volume_off`, `headset_off`, `tv_off`. The TV glyph is never filled (filled it is a solid block). Inputs in the popout: `headset_mic` for a headset, else `mic`.
- **Colours:** status colour as V1; muted error; one output and no sink in the quiet bar icon colour (in outlined and flat the status colour already is that colour, so "one output" looks the same there). The ring and the line fill in primary (error when muted) in every style, on surfaceContainerHighest.
- **Sizes:** ring control.sm across with a ring-width stroke; line icon-wide, 3 high, space.xs under the symbol; output circles are workspace slots (28) in the bar's 32-wide pill (as the workspace pill; the mockup's 36 would be tight in flat's 40 bar). No sink in `outputs`: the pill with `no_sound`.
- **Clicks:** the same in every look, `volume` included (V1 keeps only its look). In `outputs`, a left click on a circle picks that output while `click = "next-output"`; with another `click` it runs that action. `scroll = "output"`: wheel down goes to the next output, up to the previous one. `popout` opens it pinned (again: closes); with `[bar.audio.popout] enable = false` it does nothing.
- **Popout:** the tray's BarPopout and controller (kind "audio"), as wide as the widest bar popout. Rows as tray menu rows (the active one lit, with a check); a divider where the sections change from output parts to input parts. Volume slider 0..`max`; the mic slider 0..100 % (`max` is for the output). Without a ready device: the slider is inert and the number reads "--"; an empty list says "No output" / "No input".

**Later:** per-app volumes (streams) in the popout.
