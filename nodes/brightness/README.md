# brightness node

Provides `brightness@1` (docs/contracts/brightness.md): each controllable monitor's brightness and the keyboard backlight; set or step them, run a brightness key. Rust, linked into the daemon: `crates/brightness/src/node.rs`, beside the brightness module that does the work ([`crates/brightness`](../../crates/brightness/README.md), "How it works now"). Consumer: the shell's OSD and its keys (`shell/modules/osd`).
