# audio node: notes for agents
Read the root AGENTS.md first; this file adds the rules for the audio node. Tier: experimental.

## Rules
- Only this node (and, for now, `shell/modules/stats/GameAudio.qml`'s streams and `shell/modules/privacy`) imports Quickshell.Services.Pipewire; every other consumer uses `Audio {}` / `Indicator {}` (`shell/contracts/`).
- QML imports: `Spectra.Contracts`, `qs.modules.bar` (the keys' per-monitor step) and, in the popout, `Spectra.Design`; never a relative path into shell/ (a file:// copy would make second singletons).
- Streams carry the app's name only: a stream's media name can be a track title (the music privacy rule).
- `item.js` and `volumeSteps.js` stay pure (no PipeWire): the gallery and tools/shortcut-test use them.
- Never change real volume, mute or the default output in checks: tools/sandbox has no PipeWire (commands answer "no output"); `tools/audio-live-test` starts its own private one.

## Live test
1. `nix develop -c cargo test -p spectra-contracts` (the contracts and their fakes).
2. `nix develop -c tools/router-test/load.sh`: the audio node runs, audio@1 and indicator@1 are live, its commands answer.
3. Gallery: `AudioLooks`, `AudioPopout` (`GALLERY_SCALE=2`).
4. After touching this node, its levels or keys, the bar's indicators or the OSD: `nix develop -c tools/audio-live-test/run.sh /tmp/claude-$UID/<dir>` (a built spectra and fake-radios): the real shell on a nested Hyprland with a private PipeWire (two null outputs, a null mic); the wheel, middle click, click, volume keys, OSD, mixer (hover and pinned) and `spectra graph`, each read back from that PipeWire.
