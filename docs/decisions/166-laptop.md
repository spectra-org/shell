# 166 Laptops: Spectra works well on a laptop
Status: accepted, every look picked (2026-12-08); rounds 1–2 built on laptop, live test pending · Source: you (2026-12-08: "while you do that also work on making this project work well for laptops", then on the ten gaps "all good suggestions. i need it all. for each that could need design make our usual mockups") + inferred (the gap list from a survey of every repo, the split, the defaults below)

**Decision:** ten parts, built in three rounds. Mockups for every part with a look (also https://claude.ai/artifact/BusoQZDzjE5pCoMGuucYmY): `docs/designs/mockups/LaptopPower.dc.html`, `LaptopNetwork.dc.html`, `LaptopScreens.dc.html`, `LaptopTouch.dc.html`.

**Picked (you, 2026-12-08: "BB1 PP1, BBW1 is fine i think, ID1, NW3, Wifi and bluetooth separated with BT1, AP1, BO1, KB is nice too, and the DS2 is an idea we need to try but im very unsure about it"):** **BB1** (icon only, fill level), **PP1** (segments in the battery popout), **BW1** (a notification at low; the critical step still to settle), **ID1** (dim with a "Screens off in 30 s" hint), **NW3** with Wi-Fi and Bluetooth as separate icons and popouts, **BT1**, **AP1**, **BO1**, the keyboard backlight OSD (KB), **DS2** as an experiment (you are unsure: built behind `density`, off by default until you have tried it). Then (you, 2026-12-08: "1c but i want to be able to do stuff then via reactions we built. 2 restore layout would be very cool and a notification for it is nice too i guess. 3. touch do what you think is best idk, we need to test it out and see what feels right"): **critical battery: warn only, no built-in action** (part 1's `critical_action` is dropped); instead the reactions (127) get power conditions (`battery` percent below/above, `power = "battery"|"ac"`, `profile`) so a rule can suspend, hibernate, switch the profile or anything else; **DK2** (layouts restored, with the pill); Touch: **TP1 + NA1 + GS2** as the start (inferred, your "do what you think is best"), tuned once you have tried them.

**Round 1, power**
1. **Battery** (mockup LaptopPower: BB, BW): a `power` daemon feature over UPower (percent, charging, time left, the AC line), a `battery` bar entry with a popout, notifications at `low` (default 15 %) and `critical` (5 %), and a `critical_action` (`"suspend"|"hibernate"|"off"`, default `"hibernate"` when a swap can take it, else `"suspend"`) after a countdown that plugging in cancels. The lock card keeps its look and gains the time left.
2. **NixOS laptop preset** (no look): `programs.spectra.laptop.enable` turns on `services.upower`, `services.power-profiles-daemon`, a udev rule (or logind) so the user can write the panel's backlight, and the lid defaults of part 6. Each piece stays its own option.
3. **Power profiles** (LaptopPower: PP): power-profiles-daemon over D-Bus (performance, balanced, power-saver), switched from the battery popout and the launcher, and a reactions condition (`power = "battery"|"ac"`, `profile = …`) so rules can switch them (127).
4. **Idle on battery** (LaptopPower: ID): `[idle.battery]` with its own `dim_after`, `lock_after`, `screens_off_after`, `suspend_after`; a dim stage before screens off (the panel's backlight down, back on input). Idle stays off by default; a laptop preset turns it on.

**Round 2, radios and screens**
5. **Wi-Fi and Bluetooth** (LaptopNetwork: NW, BT, AP): bar entries with popouts (networks with signal and lock, connect with a password field, forget; Bluetooth devices with battery, connect, pair), airplane mode over rfkill. NetworkManager and BlueZ (Quickshell's `Networking` and `Bluetooth` where they suffice, verified first). Passwords go to NetworkManager, never into Spectra's config or logs.
6. **Lid** (no look; LaptopScreens shows the cases): closed with an external screen: the panel off, windows and workspaces move to the external; closed alone: lock, then logind's suspend. A `switch:Lid` handler in the hyprland crate, logind's `HandleLidSwitchDocked = "ignore"` from the preset.
7. **Backlight** (LaptopScreens: BO): logind `Session.SetBrightness` instead of brightnessctl, the value watched (sysfs `actual_brightness`) so other tools' changes show; the brightness keys change the focused monitor's screen (option `keys = "focused"|"all"|"panel"`, default `"focused"`), the OSD says which. Keyboard backlight (`kbd_backlight`, XF86KbdBrightness keys) with its own OSD.

- Built round 2 (inferred): Wi-Fi and Bluetooth in the shell through Quickshell's `Networking` and `Bluetooth` (they suffice but for pairing questions); the daemon's new `radios` feature does airplane mode (rfkill) and pairing with its own BlueZ agent, registered only on the pairing connection (never the default agent). The lid from logind's LidClosed, not a `switch:Lid` bind (nothing to bind). `[brightness] keys` default `"focused"` keeps your desktop as it was. Entries `status`, `wifi`, `bluetooth` are not in the default bar entries. Not built: the band (5 GHz) in the Wi-Fi card (Quickshell has no frequency), typed passkeys and legacy PINs (refused), the AP2 launcher toggle.

**Round 3, input, layouts, cost**
8. **Touchpad and tap forms** (LaptopTouch: TP): Hyprland gesture defaults (3-finger swipe for workspaces) in the module; every hover-only control gets a tap/click form (bar popouts open on click too; notification actions reachable without hover). Shares the rule of the touchscreen milestone (gaps "Later").
9. **Dock and undock** (LaptopScreens: DK): a layout per set of connected monitors (remembered roles and workspace placement keyed by the monitors' names), workspaces moved back on replug; widgets that need a second monitor fall back as today, with a "too crowded: hide" rule per widget (`single_monitor = "show"|"hide"`).
10. **Small screens and battery cost** (LaptopScreens: DS): a `density` on Look (`"comfortable"|"compact"|"auto"`; auto by logical screen size) so bar, launcher, popouts and widgets shrink together; checked at 1366 × 768 and 1920 × 1200 at 1.25 and 1.5; a battery mode (stats polling slower, fewer animations), measured with `tools/perf/measure`.

**Why:** you want to use Spectra on a laptop too; today only the lock screen knows a battery, and nothing knows Wi-Fi, lids or profiles.

**Flaws:**
- You have no laptop to test on (inferred): battery, lid, backlight and radios get tested against fakes (UPower, NetworkManager and BlueZ mocks on a private bus, a fake sysfs) until one is at hand; live bugs will come later.
- More bar entries crowd a vertical bar on a small screen: density and which entries a laptop shows need picks.
- Wi-Fi and Bluetooth pickers are click-to-configure by nature; they are runtime pickers because config can't name a network you haven't met yet (the declarative rule's exception).
- The dock layouts remember state: what's remembered must stay inspectable (`spectra monitors layouts`).

**Open:**
- Your picks per mockup board.
- Whether the preset lives in the shell's NixOS module or a separate `nixosModules.laptop`.
- Hibernate needs swap and a resume device; the preset can only check, not set them.
- Whether airplane mode also mutes Bluetooth audio devices' reconnect.
