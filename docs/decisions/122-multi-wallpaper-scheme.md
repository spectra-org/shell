# 122 Scheme from several wallpapers
Status: done (merged 2026-11-25; accepted: you, 2026-11-25: "go 122"; default `"main"`, addendum) · Source: you (2026-11-24: "I have 3 monitors with different wallpapers on each. With theming, it would be cool if the colours came from all 3 (averaged, or whatever you do with one wallpaper) instead of one."; 2026-11-25: MW1b default, the others as config values, all visible monitors, no swatch mockup) + inferred (options, measurements)

**Decision:** **MW1b** (built as `wallpapers = "all"`, an option; the default is `"main"` since the addendum below): the seed comes from all monitors' wallpapers at once. Each picture's 128-colour histogram (the Celebi quantization 098 already runs) is cached; the shown pictures' histograms are merged, each scaled to the same weight, and the same Score picks the seed. Variant and mode come from the weighted mean of the pictures' cached colourfulness and tone. Config: `[theme] wallpapers = "all"` (MW1b, default) | `"main"` (MW0, today: the `[theme] monitor` picture alone) | `"nudge"` (MW2) | `"pick"` (MW3); `[theme] weight = "equal"` (default) | `"area"` (by monitor pixels). MW4 (per-monitor accents) is a separate, later key.

**Today (098, read from crates/theme/src/dynamic):** one picture drives everything: `follow.rs` takes the wallpaper of the monitor `[theme] monitor` names (default `"main"`; when it shows no picture, the first monitor by name that does). Its analysis (`Analysis {seed, colourfulness, tone}`) is cached per picture (`theme-seeds.json`, 4096 entries, ~100 B each, made ahead in the background), so a wallpaper change or a preview is a lookup and the scheme is built inline in ~1 ms. Held while sharing and on the sharing wallpaper (120: picked or configured). A preview only counts on the driving monitor.

**Your setup (read-only, 2026-11-24):** `[theme] source = "wallpaper"`, no `monitor` key, so "main" = DP-1 (roles: main DP-1, media DP-2). Wallpapers (wallpaper.json): DP-1 mountain-lake-3, DP-2 mountain-valley, DP-3 landscape (all ulrich.art). Live theme.json: dark, from DP-1.

**Measured** (`cargo run --release -p spectra-theme --example multi_wall -- <a> <b> <c> …`: 128 px thumbnails, the real analyse/Score; the first picture stands for main; hex (HCT hue/chroma/tone)):

| Triple | Per-picture seeds | MW0 main | naive mean pixel | MW1a pixels joined | **MW1b merged** | MW1b top-32 only | MW2 nudged | MW3 picked |
|---|---|---|---|---|---|---|---|---|
| yours: mountain-lake-3, mountain-valley, landscape | #6e98b4, #94b7cb, #f0dea5 | #6e98b4 (h238 c29) | #55606a (c12) | #729cba (h239) | **#6e98b4** (h238 c29) | #7aa3bf | #7497af (c25) | #6e98b4 |
| golden-light, planet, winter | #db9845, #c68a6d, #7c9d83 | #db9845 (h69 c42) | #565658 (c3) | #e4a64b (h74) | **#d68f3d** (h66 c44) | #e1a854 | #cf9c62 (c31) | #db9845 |
| mountain-sketches, live-stream-546, mountains | #c1aa61, #9cc6c9, #aaa352 | #c1aa61 (h94 c32) | #535a53 (c7) | #a6a84e (h112) | **#9ea142** (h113 c42) | #7cacbc (h220!) | #c0aa66 | #9cc6c9 (h203) |
| synthetic red, green, blue on near-black | #c63636, #36a646, #3656c6 | #c63636 | #303034 (c4) | #36a646 | **#36a646** | #36a646 | #bf3e3c | #3656c6 |
| synthetic sunset, ocean, grey fog | #da7a3a, #2f9fad, #a4a6aa | #da7a3a | #6a6d6a (c4) | #da7a3a | **#da7a3a** | #da7a3a | #c5845c (c32) | #2f9fad |
| synthetic blue, blue-violet, teal | #3f6fd5, #6f4fd5, #2f9fb5 | #3f6fd5 | #253964 | #30a0b6 | **#2f9fb5** (h215) | #2f9fb5 | #4470cf | #6f4fd5 |

What it shows:
- **Averaging pixels is grey.** The naive mean pixel is chroma 3–12 in every triple: mud. Never average colours.
- **Merging before Score never muddies:** Score picks a real colour of one picture; what the other monitors add is hue population, which steers the pick toward a hue they share (sketches triple: two yellow-green pictures pull the seed from main's h94 to the shared h113, chroma 32 → 42). MW1a (one quantization over all pixels) and MW1b agree in hue in every triple; MW1b needs no decode.
- **Your current triple gives exactly today's seed** (#6e98b4): two blue pictures and one pale yellow one; blue wins either way. You'd see a difference only with wallpapers that disagree more.
- **Cutting histograms to 32 colours changes the result** (sketches triple: h113 → h220), so the full 128 must be kept.
- Score's quirk (caelestia-cli's cutoff loop prefers tone > 60) also decides between equally common hues (blue triple: the lighter teal wins over blue and violet). Same as for one picture today.

**Options:**
- **MW1a, one quantization over all shown pictures' pixels** (area-weighted by repeating pixels). Quality: as MW1b. Cost: decodes every shown thumbnail and runs Celebi on 3× the pixels on each change (tens of ms, and the round-3 sync (098) depends on lookups, not decodes); a cache per picture set is useless (sets rarely repeat). Not recommended.
- **MW1b, merged cached histograms, then Score (recommended).** Quality: no mud (above); every monitor counts. Cost: the cache keeps each picture's 128 colours + counts (~1 KB binary, ~2 KB as JSON; × 4096 = too big for the one JSON file that is rewritten per batch), so histograms go in their own store: one small file per key under `$XDG_CACHE_HOME/spectra/theme-hists/` (written once, read on demand, pruned with the thumbnails); made in the same background pass as the analysis (the quantization is already done there; today it is thrown away). Merge + Score of 384 colours: well under a millisecond (estimated: 384 HCT conversions and a sort; not timed), so still inline and in sync with the picture's first frame. One monitor's change: the seed may stay (your triple) or jump to a colour from another picture (a pick, not a blend). Preview: a preview on any monitor swaps that monitor's histogram in (today only the driving monitor's preview counts), so browsing on DP-3 recolours too.
- **MW2, main's seed, chroma nudged by the others** (main's hue and tone, chroma the mean of the seeds'). Quality: always main's hue, a little duller (yours: c29 → c25; golden: c42 → c31). Cost: nothing new (cached seeds). Other monitors barely show; with a grey side monitor everything goes greyer. Weak answer to the ask; an option only.
- **MW3, pick one monitor's seed by cross-monitor hue population** (colourful pixels only). Quality: never mud, but it disagrees with Score (sunset triple: ocean over the orange that Score prefers; sketches: the one blue picture over two yellow-green ones). Cost: nothing new. A change on any monitor can swap the whole theme to another monitor's colours. MW1b does the same job with Score's weighting; an option only.
- **MW4, per-monitor accents:** each monitor's bar/panels in its own wallpaper's scheme, one shared scheme (MW1b or main) for apps and theme.json. Quality: best match per screen. Cost: large: Theme is one QML singleton today; every surface would need a per-screen Theme (098 "Later: per-monitor themes (DM3)"); popouts and the launcher that move between monitors would change colour; the music/calendar/home apps stay on the shared one. Not now; later, if MW1b isn't enough.

**Sharing and private wallpapers:** unchanged rules. While sharing the theme holds (no recolour at share start, 098); the sharing wallpaper (picked or configured, 120) never counts; when any monitor shows it the last scheme holds, as today on the driving monitor. Private pictures (095, 120) count outside a share like any other: only a seed leaves the picture, and the theme is held during a share anyway. Mode wallpapers (gaming, locked) count on the monitors they show on, as they do today on main. A monitor with no picture (a colour fill) or not connected is left out; none left: today's fallback (the scheme file).

**Weight:** equal per monitor by default: you picked a wallpaper per screen, a bigger screen isn't a more important one. `weight = "area"` for those who disagree; with your three monitors it makes no difference if they are the same size.

**Flaws:**
- It is a pick, not a blend: "averaged" in the literal sense gives grey, so the result is always one picture's colour, nudged by what the monitors share. With your current wallpapers nothing visibly changes.
- A change on a side monitor can recolour everything (expected, but new: today only main does).
- Variant and mode from the mean of per-picture colourfulness/tone, not of the joined pixels: colourfulness differs most when the pictures differ (sunset triple 54 vs 77), both far above the tonalspot threshold; a one-bright-monitor setup stays dark (mean tone), which is probably right.
- A second cache store (per-key files) and a background pass over every wallpaper once more after the upgrade (histograms aren't in the old cache).
- Score's tone > 60 preference picks the lighter of equal hues, across monitors now too.
- Score's tone cutoff dominates the weights: between two equally common colours of different tone, the lighter wins at almost any weight ratio (the tests use equal tones for that reason), and a dark background's faint hue votes too.

**Built (2026-11-25, branch multi-wall-scheme):**
- Config `[theme]`: `wallpapers = "all"` | `"main"` (the default since the addendum below) | `"nudge"` | `"pick"` (all four built: cheap once the histograms are cached); `weight = "equal"` (default) | `"area"`; `monitor` is main's monitor for `"main"`/`"nudge"` and the tie-break for `"pick"`. Config keys only, no UI (AGENTS: declarative over click-to-configure).
- `crates/theme/src/dynamic/`: `hist` (one `<key>.bin` per picture under `<cache>/spectra/theme-hists/`, 8 bytes per colour, ~1 KB; deleted when the analysis cache lets its key go), `analyse_with_histogram` (the quantization already done, now kept), `combine` (the four ways; parts scaled to their weight share), `gather` (cached parts or the pictures to decode; a picture gone or undecodable is left out, not blocking), `follow` (every connected monitor's picture, or main's; previews on any monitor except with `"main"`; held while sharing and while any monitor shows the sharing wallpaper). The background pass also fills histograms missing from the old cache. One picture needs no histogram (a single monitor works as before).
- `ThemeInfo.source` is the picture new in the set (else main's), so the shell still starts the colours on that picture's first frame.
- **Timing (release, `cargo run --release -p spectra-theme --example multi_wall`, 2000 runs each):** merge + Score of 3 x 128 colours **112–114 µs** on your real triples (18–20 µs synthetic); the whole change path (3 histogram files read + merge + Score + scheme) **258–266 µs**; one picture's scheme alone ~140 µs. Debug build (as tools/dev runs it): 271 µs and 541 µs. Still inline, no debounce.
- Tests: hist round trip and store; combine (empty, one part, main, never grey on red/green/blue, shared hue wins, weights, means, missing histogram, nudge, pick and its tie); follow (all/main sets, area weights, disconnected and empty monitors, holds, previews per mode); gather; config keys; end to end (a side monitor change and a side monitor preview recolour, the end goes back; `"main"` ignores the others).

**Open:**
- A spec list of monitors (`wallpapers = ["main", "DP-2"]`) if "all visible" turns out too broad.
- Whether `"all"` (or another way) should become the default again: you tried it live, "works kinda, I don't love it".

**Later:** MW4 per-monitor accents (with 098 DM3).

**Addendum: `"main"` is the default (2026-11-25).** Source: you (after the live test of `"all"`: "works kinda, I don't love it"; then: the default is one monitor, as before). `[theme] wallpapers = "main"` (only `monitor`'s wallpaper, as in 098) is the default; `"all"`, `"nudge"` and `"pick"` stay options. Flaws: the other monitors' wallpapers don't count unless you set it.
