# spectra-power

The power module (166): the laptop battery from UPower and the power profile from power-profiles-daemon, published as `state.power`; a notification at `low` and at `critical`; the power kinds for the reactions (127). On by default; quiet where there is no battery or no daemon. The bar, its popout and the lock card read the same things as `power@1` from the `power` node (nodes/power/README.md, 197).

## How it works now
- On the system bus (`DBUS_SYSTEM_BUS_ADDRESS` moves it): UPower's DisplayDevice (Percentage, State, TimeToEmpty/TimeToFull, EnergyRate, Type, IsPresent) and OnBattery; power-profiles-daemon (`org.freedesktop.UPower.PowerProfiles`, else `net.hadess.PowerProfiles`): ActiveProfile, Profiles, PerformanceDegraded; logind: LidClosed. Both are read once and again on every PropertiesChanged. A service that is not running or activatable leaves its half empty (logged once); a hung bus is given up after 3 s.
- `state.power`: `present` (a laptop battery), `upower`, `percent`, `charge` (`charging`, `discharging`, `full`, `pending` = on AC but held by a charge limit, `unknown`), `on_battery`, `time_left_s` (to empty or to full, 0 unknown), `rate_w` (null unknown), `profile`, `profiles`, `degraded`, `lid_closed` (logind's LidClosed; a change after the first reading also goes out as `LidChanged`, which crates/hyprland acts on), and the `low`/`critical` thresholds for the shell's colours. Each change also goes on the bus as `PowerChanged { before, now }`.
- Warnings (BW1): one Spectra notification when the discharging battery reaches `low` ("Battery low · 15 %", "About 38 min left. Plug in soon."), another at `critical`; plugging in rearms them. The daemon's start warns when already low, a config reload does not. No action of its own (166: warn only).
- Profile: `set_profile` of `power@1` from the battery popout, or the rule action `power.profile`; an unknown name or no daemon is an error (and reported to the rule).
- Reactions (127): triggers `power.battery = { below = N }` / `{ above = N }` (the percent crosses it; strict), `power.source = "battery"|"ac"` (the source switches), `power.profile = "…"` (the profile switches); the same three as conditions (they hold now; a desktop counts as `ac`); the action `power.profile = "…"`. Suspend or hibernate from a rule: the launcher's `launcher.power = "suspend"|"hibernate"|…`.
- Battery mode: `state.power.battery_mode` holds while on the battery with `[power.battery_mode] enable` (true). Then the stats panel samples every 5 s (2 s), FPS once a second (250 ms), the daemon polls its config and `rules.d` every 2 s (0.5 s); the shell sets the kit's `Look.reducedMotion` (`LookMotion.qml`: the long animations take 200 ms; a kit without it is left alone), holds the sharing and privacy dots still and polls widget placement every 5 s (2 s). Rules: trigger and condition `power.battery_mode = true|false`.
- Config `[power]`: `enable` (true), `low` (15), `critical` (5, under low; 0 = none), `notify` (true). `[power.battery_mode]`: `enable` (true).

```toml
# Hibernate at 4 % on battery (the launcher's hibernate command; needs swap and a resume device).
[[rules]]
name = "battery-empty"
on = { "power.battery" = { below = 5 } }
when = [{ "power.source" = "battery" }]
then = [{ "launcher.power" = "hibernate" }]

# Power saver on battery under 20 %, back to balanced on AC.
[modes.saver]
active_while = { all = [{ "power.source" = "battery" }, { "power.battery" = { below = 20 } }] }
on_start = [{ "power.profile" = "power-saver" }]
on_stop = [{ "power.profile" = "balanced" }]
```

## Files
- `src/run.rs`: the loop (readings → state, `PowerChanged`, warnings, profile requests); `src/warn.rs`: once-per-discharge warnings and their text; `src/kinds.rs`: the reaction kinds.
- `src/port.rs`: the `Backend` port; `src/dbus/`: its UPower, power-profiles-daemon and logind adapter (`devices.rs`: the battery list; `props.rs` reads one object's properties).
- `src/feature.rs`: `PowerFeature`; `src/node/`: the `power@1` node and its bar item; `src/tests/`; `examples/fake-power.rs`: a fake UPower + power-profiles-daemon for checks.
- `nodes/power/`: the node.toml and the popout; `shell/modules/power/`, `shell/designs/minimal/battery/`: what the designs share.
