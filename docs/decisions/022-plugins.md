# 022 Plugins
Status: rejected · Source: you

**Decision:** No plugin system. Replaced by 023 (modular monolith).
**Why rejected:**
- Many executables are unwanted.
- A public plugin API is a versioned contract with no real consumers. You're the main author, and on Nix a rebuild is normal anyway.

**Kept from it:** features are toggled declaratively (home-manager options). Outsiders can still script against the `spectra` CLI/IPC (017) without a plugin system.
