# 066 The project is called Spectra
Status: done · Source: you ("it has nothing to do with lcars anymore, maybe some other theme could be lcars but it's not the identity of this project"; picked "spectra" from a brainstorm: one shell, light split into many looks) + inferred

**Decision:** The project, binary, crates and everything named after it are **spectra** (was lcars). LCARS stays only as the name of one future design (002, 021).
- **Renamed:** the binary `spectra`, crates `spectra-*`, env vars `SPECTRA_*`, `~/.config/spectra`, `$XDG_STATE_HOME/spectra`, `$XDG_RUNTIME_DIR/spectra` (socket, lock marker), Hyprland globals `spectra:*` (Caelestia's `caelestia:*` names from 053 stay), layer namespaces `spectra-*`, the PAM file `spectra-lock`, the Nix package `spectra`, the home-manager option `programs.spectra` and its user service `spectra`.
- **Repo:** referred to as `spectra`; the checkout folder is renamed to `spectra` after the merge (you).
- **Old folders (inferred):** when the new config file is missing but `~/.config/lcars/config.toml` exists, or `~/.local/state/lcars` exists and the new state folder is unused, the daemon logs one line with the `mv` to run. It never moves or reads them itself.
- **History:** older plans keep the old name; decisions and other docs use the new one.

**Flaws:**
- nixpkgs has an unrelated C++ library called `spectra` (headers, no binary). Our package comes from this flake, so nothing clashes, but a search for "spectra" finds both.
- Anything outside the repo that says lcars (your Hyprland binds if any, scripts, shell history) breaks silently: an old `lcars:` global just does nothing.
- The lock marker moved to `$XDG_RUNTIME_DIR/spectra`, so with `[lock] at_start = true` the first start after the rename locks once more in the same Hyprland session.

**Open:** none.
