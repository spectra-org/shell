# audio: notes for agents
Read the root AGENTS.md first; this file adds the rules for audio. Tier: experimental.

## Rules
- A feature crate: `spectra-core` plus serde, serde_json, schemars. It reads PipeWire only through `pw-dump` and never changes anything there (no volume, no routing).
- Privacy: app names only; never media names, titles or window titles in events, logs or trigger data.
- Event-driven: `pw-dump --monitor`, no polling loop.

## Live test
1. `nix develop -c cargo test -p spectra-audio`.
2. A daemon on a temp socket and config (see crates/rules/AGENTS.md) with a mode on `audio.capture`; start a call in a voice app and read `spectra rules explain`. Never start or stop the user's calls or devices in a check.
