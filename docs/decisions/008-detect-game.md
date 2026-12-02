# 008 Detecting "game"
Status: done (method: 057) · Source: you + spike

**Decision:** "Gaming" = a game is **on screen**: the visible window on its monitor's active workspace, focused or not.
- Glancing at Discord or the stats on another monitor → still GAMING
- Game's monitor switches workspace, or game minimized/closed → GAMING ends

**"On screen" (spike):** the window's workspace = the monitor's `activeWorkspace` **or** `specialWorkspace`. That covers your `SUPER+G` → `special:other`. The daemon follows Hyprland's event socket, so it's event-driven, no polling.

**"Is it a game" (in this order):**
1. `contentType == "game"`: Hyprland 0.56 already reports the Wayland content-type per window. Free and exact, but only if the game sets it (most don't yet).
2. Steam: the window's `pid` has `SteamAppId`/`SteamGameId` in `/proc/<pid>/environ`. Covers all Steam/Proton games.
3. Override list in config (Minecraft, Hytale, other non-Steam).

**Flaws:**
- **Steam check (2026-10-23):** the window's own pid carries `SteamAppId`/`SteamGameId` (Space Engineers 2). Option 2 works. Its `contentType` was `"none"`, as expected.
- **Built so far:** options 1-3 (class list defaults include `^steam_app_\d+$`; Steam env via `/proc/<pid>/environ`).
- **Live check (2026-10-23):** with `games = []`, Space Engineers 2 was detected via the Steam env alone.
- `/proc` reading is Linux-only. Fine (016).
- Two games on screen at once = still one GAMING mode.
- **Superseded in part by 057** (2026-11-20): desktop files, process ancestry, `[gaming] not_games`/`launchers` and the user's marks (`spectra game`) are now rules too.
