# Gallery

The real QML pieces rendered off-screen with fake data into PNGs: `nix develop -c tools/gallery/render.sh <outdir> [filled|outlined|flat|all] [Pages]`. `shell.qml` says how a page is built and grabbed; the page rules are in the root AGENTS.md ("Gallery pages set state, never behaviour").

## Contract data in a page

Components carry no gallery property. A page says what the contracts say:

- **One state for the whole page:** `Pin { contract: "indicator@1"; state: … }` (`PinWorkspaces`, `PinPrivacy` are the usual ones). It sets `Router.pinned`.
- **Cases side by side:** `Case { states: ({"power@1": {…}, "privacy@1": "mic"}); PowerPopout {} }`: every consumer created while it builds its child keeps that state (a string names one of the contract's scenarios). A consumer made later sees the page's pins.
- **Monitors:** a state that has entries per monitor (`workspaces@1`, `privacy@1` marks) can carry all cases in one pin, each case on a monitor of its own.

Where the states come from: the contracts' fakes (`shell/contracts/fakes/`), and for `indicator@1` `pages/FakeIndicators.qml`, which runs the nodes' own item code over them. The other fakes are the singletons in `pages/` (`pages/fake/`: the daemon state, notifications, weather, launcher, calendar).
