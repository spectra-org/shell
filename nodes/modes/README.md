# modes node

The daemon's modes as a contract, and the bar's modes pill as its view (198). The modes themselves (conditions, settings, rules) are the reactions engine's ([crates/rules](../../crates/rules/README.md)); this node only shows them and switches them.

## How it works now
- **The provider** is `crates/rules/src/node.rs`, linked into the daemon. The engine publishes `ModeStatesChanged` whenever a listed mode's on, setting or reason changes (a forced mode that was already on counts); the node keeps the last one and publishes it as `modes@1`.
- **`modes@1`** ([docs](../../docs/contracts/modes.md)): every mode but the hidden helpers, presets first: `name`, `on`, `setting` (`auto`, or forced `on`/`off`), `switchable` (`locked` is not), `reason` ("its condition holds", "set by hand", "set by rule <name>", empty at rest). `set { mode, setting }` is the same message as `spectra mode`.
- **The view (`ModesPill.qml`, id `modes`):** one glyph per mode that is on; no layout space when none is. It uses minimal's extras for the share chip (`SharingChip`). The bar tells it through `host` which share look this monitor has (`shareLook`) and which entry shows the chip (`shareAt`: `sharing` or `privacy` means another entry does). While `modes@1` has no provider it shows the daemon's modes (`Spectra.modes`), so a share never goes unseen.
- The protocol v1 `state.modes` is unchanged: the designs, modules and plugins that react to modes still read it.
