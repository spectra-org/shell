# power node

Provides `power@1` (docs/contracts/power.md) and the bar's battery item in `indicator@1` (docs/contracts/indicator.md), from UPower, power-profiles-daemon and logind, as a Rust node linked into the daemon (`process = "daemon"`: `crates/power/src/node/`, over the power feature's `port::Backend`). It ships the battery popout (`PowerPopout.qml`, the view `power-popout`).

## How it works now
- **power@1 state:** the laptop battery from UPower's DisplayDevice (`present`, `percent`, `charge`, `onBattery`, `timeLeftS`, `rateW`), `upower`, the `[power]` thresholds `low` and `critical`, every battery UPower lists (`batteries`: laptop, mouse, keyboard, headset, gamepad; read again on any UPower signal) and the profiles (`profile`, `profiles`, `degraded`).
- **A machine without a battery** still provides it: `present` false, no battery item, the profiles as usual.
- **Commands:** `set_profile` (one of `profiles`, else an error), `act` (`suspend`, `hibernate`, `poweroff`, `reboot` through logind, which may ask through polkit). No consumer of the shell sends `act`: the launcher runs its own power commands.
- **Config:** `[power]` through config@1. `enable = false`: nothing is read and the state is empty.
- **The bar item (`node/item.rs`):** the glyph in seven fill steps (charging ones; `power` on AC), `charge` `charging` | `low` | `critical` for the colours, the words as its accessible name; a click or hover opens the popout. None without a laptop battery.
- **Popout (`PowerPopout.qml`, `BatteryRow.qml`, the view `power-popout`):** reads `power@1`; `BatteryRules` and `BatteryTone` from minimal's extras (`Spectra.Design.Minimal`, `extras = ["minimal"]`).
- **Consumers:** the bar (BarIndicator, the status pill), the lock's battery card (`LockBatteryCard`). The daemon's own consumers (low and critical notices, rules, idle, stats, battery mode, the lid) read the power feature's `state.power` from the same UPower, not the contract.
