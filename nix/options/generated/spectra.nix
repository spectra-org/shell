# Generated from Spectra's Rust config types (107). Do not edit by hand:
# run tools/nix-options/gen (the test crates/spectra/tests/nix_options.rs
# fails while this file and the Rust types differ).
{ lib, o }:
let
  t = lib.types;
  d.Account = t.submodule { options = {
    calendars = o.opt { type = (t.attrsOf d.CalendarOverride); description = "By calendar id (the last part of its address, see `spectra calendar list`)."; };
    kind = o.opt { type = d.Kind; description = "The account type; only CalDAV so far."; rust = "caldav"; };
    name = o.req { type = t.str; description = "The account's name: unique, 1-64 letters, digits, `.`, `_`, `-`;\nalso its keyring key."; };
    password_command = o.opt { type = t.str; description = "A shell command (`sh -c`) that prints the password."; rust = null; };
    password_file = o.opt { type = t.str; description = "A file holding the password (trimmed); else `password_command`,\nelse the keyring."; rust = null; };
    url = o.req { type = t.str; description = "The CalDAV address (https; http only to localhost)."; };
    username = o.opt { type = t.str; description = "The CalDAV user."; rust = null; };
    web_url = o.opt { type = t.str; description = "The account's calendar in a browser (https only). Unset: Nextcloud's\n(`/apps/calendar/` next to `/remote.php/dav` in `url`), else none."; rust = null; };
  }; };
  d.Account2 = t.submodule { options = {
    api_key_command = o.opt { type = t.str; description = "A shell command that prints the API key (Audiobookshelf: its API\ntoken); `api_key_file` goes first, then this, then the keyring."; rust = null; };
    api_key_file = o.opt { type = t.str; description = "OpenSubsonic API key (Navidrome 0.55+), used instead of the password."; rust = null; };
    format = o.opt { type = t.str; description = "Stream format (Subsonic `format`, e.g. \"opus\", \"mp3\", \"raw\")."; rust = null; };
    hide_libraries = o.opt { type = (t.listOf t.str); description = "Audiobookshelf libraries (names or ids) left out entirely: never\nsynced or listed; their stored items go at the next sync."; rust = [ ]; };
    kind = o.opt { type = d.Kind2; description = "The server type: only Subsonic/OpenSubsonic is built; the\nothers parse so the error can say \"not yet\" instead of \"unknown\"."; rust = "subsonic"; };
    max_bit_rate = o.opt { type = t.ints.u32; description = "Stream transcoding (Subsonic `maxBitRate`, kbit/s; 0 = as stored)."; rust = null; };
    name = o.req { type = t.str; description = "The account's name: unique, used in ids and the keyring key\n(`music/<name>`)."; };
    password_command = o.opt { type = t.str; description = "A shell command (`sh -c`) that prints the server password."; rust = null; };
    password_file = o.opt { type = t.str; description = "A file holding the server password (trimmed); else\n`password_command`, else the keyring."; rust = null; };
    proxy_auth = o.opt { type = d.ProxyAuth; description = "A proxy in front of the server: `basic` sends HTTP Basic with\nevery request (Authelia forward-auth on `/rest`)."; rust = "none"; };
    proxy_password_command = o.opt { type = t.str; description = "A shell command that prints the proxy password."; rust = null; };
    proxy_password_file = o.opt { type = t.str; description = "A file holding the proxy password (with `proxy_auth = \"basic\"`)."; rust = null; };
    proxy_same = o.opt { type = t.bool; description = "The proxy takes the server's password (one secret, not two)."; rust = false; };
    proxy_username = o.opt { type = t.str; description = "The proxy's user (default: `username`)."; rust = null; };
    separate_libraries = o.opt { type = (t.listOf t.str); description = "Audiobookshelf libraries (names or ids) kept apart: their own\nsidebar entry and page, left out of the merged pages and Home."; rust = [ ]; };
    url = o.req { type = t.str; description = "The server's base address (the one the web UI has), https."; };
    username = o.opt { type = t.str; description = "Subsonic user; not needed with an API key."; rust = null; };
  }; };
  d.Action = t.anything;
  d.After = t.enum [ "clipboard" "editor" "file" ];
  d.Alone = t.enum [ "lock" "nothing" ];
  d.AppLook = t.submodule { options = {
    font = o.opt { type = t.str; description = "`rubik` | `inter` | `geist`."; rust = null; };
    style = o.opt { type = t.str; description = "`filled` | `outlined` | `flat`."; rust = null; };
  }; };
  d.AppShell = t.submodule { options = {
    no_account = o.opt { type = d.NoAccount; description = "With no account: its bar entry and desktop widget are hidden\n(`hide`) or show a quiet \"Connect\" that opens Add account (`connect`)."; rust = "hide"; };
  }; };
  d.AppTheme = t.submodule { options = {
    scheme = o.opt { type = t.str; description = "A scheme name: `catppuccin-macchiato` (built in) or a file\n`~/.config/spectra/schemes/<name>.json` (as Spectra's); or an\nabsolute or `~/` path to a base16 YAML (light or dark from its\n`variant`). A bad file logs and the default applies."; rust = null; };
  }; };
  d.AppsInfo = t.submodule { options = {
    calendar = o.opt { type = d.AppShell; description = "The calendar app (its widget)."; rust = { no_account = "hide"; }; };
    home = o.opt { type = d.AppShell; description = "The home app (its bar entry and widget)."; rust = { no_account = "hide"; }; };
    music = o.opt { type = d.AppShell; description = "The music app (its widget, `[music] place = \"widget\"`)."; rust = { no_account = "hide"; }; };
    nextcloud = o.opt { type = d.AppShell; description = "The nextcloud app (its bar entry; `connect` shows the entry's sign-in)."; rust = { no_account = "hide"; }; };
  }; };
  d.AudioClick = t.enum [ "next-output" "mute" "none" "popout" ];
  d.AudioIcon = t.enum [ "headphones" "speaker" "tv" ];
  d.AudioLook = t.enum [ "output" "ring" "outputs" "bar" "volume" ];
  d.AudioPopout = t.submodule { options = {
    enable = o.opt { type = t.bool; description = "Off: the bar's audio entry has no popout."; rust = true; };
    open = o.opt { type = d.AudioPopoutOpen; description = "How the audio popout opens: on hover, or only by a click action\nset to `popout`."; rust = "hover"; };
    sections = o.opt { type = (t.listOf d.AudioSection); description = "Which parts, in this order."; rust = [ "outputs" "volume" "inputs" "mic" ]; };
  }; };
  d.AudioPopoutOpen = t.enum [ "hover" "click" ];
  d.AudioScroll = t.enum [ "volume" "none" "output" ];
  d.AudioSection = t.enum [ "outputs" "volume" "inputs" "mic" ];
  d.Autoplay = t.submodule { options = {
    enable = o.opt { type = t.bool; description = "Autoplay's starting value; the queue toggle overrides it until this\nchanges in the config."; rust = true; };
    history = o.opt { type = (t.ints.between 0 1000); description = "Tracks played this recently are not suggested again (0-1000)."; rust = 50; };
    source = o.opt { type = d.AutoplaySource; description = "Where suggestions come from: the server's Subsonic endpoints\n(`getSimilarSongs2`, `getSimilarSongs`, `getTopSongs`; an AudioMuse\nNavidrome plugin answers these too), or AudioMuse-AI's own API\n(not built yet: rejected)."; rust = "subsonic"; };
  }; };
  d.AutoplaySource = t.enum [ "subsonic" "audiomuse" ];
  d.Away = t.enum [ "show" "hide" ];
  d.Bar = t.submodule { options = {
    icon = o.opt { type = t.str; description = "The entry's Material Symbols glyph; filled while a light is on."; rust = "home"; };
    look = o.opt { type = d.BarLook; description = "The bar entry: a room chip or the glyph only."; rust = "chip"; };
    open = o.opt { type = d.Open; description = "What opens the popout from the bar entry."; rust = "hover"; };
  }; };
  d.Bar2 = t.submodule { options = {
    look = o.opt { type = d.BarLook2; description = "`devices`: a devices glyph with the count in reach under it (CE2);\n`main`: the first device's glyph with a count badge (CE1)."; rust = "devices"; };
  }; };
  d.BarAudio = t.submodule { options = {
    click = o.opt { type = d.AudioClick; description = "What a click on the bar's audio entry does.\n\n- `next-output`\n- `mute`\n- `none`\n- `popout`: Opens the popout pinned."; rust = "next-output"; };
    icons = o.opt { type = (t.attrsOf d.AudioIcon); description = "Node name -> symbol, overriding the guess."; rust = { }; };
    look = o.opt { type = d.AudioLook; description = "How the bar's audio entry is drawn: the output's symbol in a volume\nring (default), alone, a pill with every output, over a volume line, or\na plain volume bar."; rust = "ring"; };
    max = o.opt { type = t.number; description = "Highest volume the entry and its popout set, as a fraction (1.0 = 100 %)."; rust = 1.0; };
    middle_click = o.opt { type = d.AudioClick; description = "What a click on the bar's audio entry does.\n\n- `next-output`\n- `mute`\n- `none`\n- `popout`: Opens the popout pinned."; rust = "mute"; };
    popout = o.opt { type = d.AudioPopout; description = "The audio popout."; rust = { enable = true; open = "hover"; sections = [ "outputs" "volume" "inputs" "mic" ]; }; };
    right_click = o.opt { type = d.AudioClick; description = "What a click on the bar's audio entry does.\n\n- `next-output`\n- `mute`\n- `none`\n- `popout`: Opens the popout pinned."; rust = "popout"; };
    scroll = o.opt { type = d.AudioScroll; description = "What the wheel on the bar's audio entry does.\n\n- `volume`\n- `none`\n- `output`: Next or previous output."; rust = "volume"; };
    skip = o.opt { type = (t.listOf t.str); description = "Output node names left out of the switching and the popout."; rust = [ ]; };
    skip_inputs = o.opt { type = (t.listOf t.str); description = "Input node names left out of the popout."; rust = [ ]; };
    step = o.opt { type = t.number; description = "Volume change per wheel step, as a fraction (0.05 = 5 %)."; rust = 0.05; };
  }; };
  d.BarClock = t.submodule { options = {
    format = o.opt { type = t.str; description = "A Qt date-time format (`hh`, `mm`, `ddd` …); a newline breaks the\nline. Default: hours over minutes."; rust = "hh\nmm"; };
  }; };
  d.BarCorners = t.enum [ "all" "round" "square" ];
  d.BarLook = t.enum [ "chip" "glyph" ];
  d.BarLook2 = t.enum [ "devices" "main" ];
  d.BarNextcloud = t.submodule { options = {
    show = o.opt { type = d.NextcloudShow; description = "When the Nextcloud entry shows (174).\n\n- `active`: Only while something happens: a run longer than 2 s, a conflict, an error, a pause or a sign-in needed (NB1).\n- `always`: Always, a quiet cloud while all is synced (NB2)."; rust = "active"; };
  }; };
  d.BarPosition = t.enum [ "left" "right" ];
  d.BarPrivacy = t.submodule { options = {
    show = o.opt { type = d.PrivacyShow; description = "When the privacy entry shows its microphone and camera chips.\n\n- `used`: A chip only while in use (or the microphone is blocked).\n- `always`: Always, dim outlines while idle."; rust = "used"; };
  }; };
  d.BarSpecial = t.submodule { options = {
    icons = o.opt { type = (t.attrsOf t.str); description = "Special workspace name (without `special:`) -> Material Symbol glyph,\nover the built-in ones."; rust = { }; };
    name = o.opt { type = t.bool; description = "The open special workspace also shows its name (upright)."; rust = false; };
    place = o.opt { type = d.SpecialPlace; description = "Where special workspaces sit: their own pill under the workspaces,\nat the end of the workspace pill, or over the workspaces while one is open."; rust = "pill"; };
    show = o.opt { type = d.SpecialShow; description = "Which special workspaces show: every one that exists, or only the\nopen one."; rust = "all"; };
    when = o.opt { type = d.SpecialWhen; description = "When special workspaces show at all: only while one is open on the\nbar's monitor (like Caelestia), or always."; rust = "open"; };
    windows = o.opt { type = t.bool; description = "The open special workspace also shows its windows' symbols."; rust = false; };
  }; };
  d.BarStatus = t.submodule { options = {
    discover = o.opt { type = t.bool; description = "The Bluetooth popout searches for new devices while it is open."; rust = true; };
    icons = o.opt { type = (t.listOf t.str); description = "The pill's glyphs, in order: `wifi`, `bluetooth`, `battery`. A glyph\nwithout its hardware takes no space; Bluetooth also goes while off."; rust = [ "wifi" "bluetooth" "battery" ]; };
    portal_url = o.opt { type = t.str; description = "Opened by the Wi-Fi popout's \"Open the sign-in page\" on a captive\nportal (a plain http page the portal can intercept)."; rust = "http://neverssl.com"; };
  }; };
  d.BarTray = t.submodule { options = {
    groups = o.opt { type = (t.listOf d.TrayGroup); description = "Tray groups, in order; items in no group follow as one more group."; rust = [ ]; };
    look = o.opt { type = d.TrayLook; description = "How tray groups are drawn: own pill each, or one pill with dividers."; rust = "pills"; };
    menu_icons = o.opt { type = d.TrayMenuIcons; description = "What a tray menu entry's icon shows: a theme glyph, the app's icon\nin one colour, or the app's icon as sent."; rust = "glyphs"; };
    move_menu = o.opt { type = t.bool; description = "\"Move to group\" in a tray item's right-click menu, remembered in the\nstate dir. Off: the menu shows only the tray id, and groups picked\nthere before are set aside (kept, not used), so `groups` applies."; rust = false; };
    recolour = o.opt { type = t.bool; description = "Tray icons in the bar drawn in one theme colour."; rust = true; };
    rest_collapsed = o.opt { type = t.bool; description = "The items in no group are folded behind a chevron."; rust = false; };
    spread_by = o.opt { type = d.TraySpreadBy; description = "With `tint = \"spread\"`: which of the spread colours an icon gets."; rust = "hue"; };
    submenu = o.opt { type = d.TraySubmenu; description = "How a tray menu's submenu opens: over the list with a title, or inline."; rust = "title"; };
    tint = o.opt { type = d.TrayTint; description = "How menu and bar icons are tinted."; rust = "spread"; };
    tint_strength = o.opt { type = (t.numbers.between 0.0 1.0); description = "How much of the accent a tinted icon gets, 0.0-1.0: 1.0 the\nfull accent, lower closer to the bar's muted icon colour."; rust = 0.6; };
  }; };
  d.BarWorkspaces = t.submodule { options = {
    focused = o.opt { type = t.bool; description = "With `only = \"active\"`: only the focused window's symbol is filled,\nthe others outlined; off: all filled. `only = \"all\"` always fills all."; rust = true; };
    look = o.opt { type = d.WorkspacesLook; description = "How the bar's workspaces are drawn: dot or number labels, with one\nwindow-symbol row per window, or merged backgrounds for runs of used ones."; rust = "dots"; };
    max_windows = o.opt { type = (t.ints.between 0 30); description = "At most this many window symbols per workspace, the rest as \"+N\"\n(the focused one stays in); 0: no cap. 0-30."; rust = 0; };
    only = o.opt { type = d.WorkspacesOnly; description = "Which workspaces the bar shows: every one (`all`), or only its\nmonitor's active one, its number and its windows (`active`)."; rust = "all"; };
    per_monitor = o.opt { type = t.ints.u32; description = "Workspaces per monitor block (ids 1-10, 11-20, …); 0 lists the\nworkspaces on the bar's monitor by name instead."; rust = 10; };
    scroll = o.opt { type = t.bool; description = "The wheel over the workspaces moves the bar's monitor to the next or\nprevious workspace."; rust = true; };
    shown = o.opt { type = (t.ints.between 1 30); description = "At least this many workspace slots show (more while a higher one is\nactive or used), 1-30."; rust = 5; };
    special = o.opt { type = d.BarSpecial; description = "Special workspaces in the bar: where, which, and what the open one\nshows. `icons` maps a bare name (no `special:`) to a Material Symbol; the\nshell has built-in ones and falls back to the first letter."; rust = { icons = { }; name = false; place = "pill"; show = "all"; when = "open"; windows = false; }; };
    windows = o.opt { type = t.bool; description = "Each shown workspace lists its windows' symbols (by app class,\nnever the title); the merged looks never do."; rust = true; };
  }; };
  d.Battery = t.submodule { options = {
    dim_after = o.opt { type = (t.ints.between 0 86400); description = "Seconds idle before the panel dims (0-86400; unset: no dim)."; rust = null; };
    dim_hint = o.opt { type = t.bool; description = "While dimmed, a pill says when the screens go off."; rust = true; };
    dim_percent = o.opt { type = (t.ints.between 0 100); description = "While dimmed the panel's backlight is at this percent of its value (0-100)."; rust = 30; };
    lock_after = o.opt { type = (t.ints.between 0 86400); description = "Seconds idle before the session locks (0-86400; unset: `lock_after_min`)."; rust = null; };
    screens_off_after = o.opt { type = (t.ints.between 0 86400); description = "Seconds idle before the screens turn off (0-86400; unset: `screens_off_after_min`)."; rust = null; };
    suspend_after = o.opt { type = (t.ints.between 0 86400); description = "Seconds idle before the computer suspends (0-86400; unset: never).\nRuns the launcher's suspend command."; rust = null; };
  }; };
  d.BatteryMode = t.submodule { options = {
    enable = o.opt { type = t.bool; description = "Turn battery mode on while running on the battery."; rust = true; };
  }; };
  d.CalendarOverride = t.submodule { options = {
    color = o.opt { type = t.str; description = "A palette role (blue, mauve, green, peach, teal, pink, yellow, sky,\nred) or `#rrggbb`, instead of the server's colour."; rust = null; };
    enable = o.opt { type = t.bool; description = "false: the calendar is not used at all."; rust = true; };
    name = o.opt { type = t.str; description = "Shown instead of the server's name."; rust = null; };
  }; };
  d.Clips = t.submodule { options = {
    dir = o.opt { type = t.str; description = "Where saved clips go: an absolute path or one starting with `~/`."; rust = "~/Videos/Clips"; };
    enable = o.opt { type = t.bool; description = "Keep a replay buffer of the game's monitor while a game session lives."; rust = false; };
    length_s = o.opt { type = (t.ints.between 5 300); description = "Seconds kept, 5-300."; rust = 30; };
  }; };
  d.Close = t.enum [ "hide" "quit" ];
  d.CloseMode = t.enum [ "hide" "quit" ];
  d.Compat = t.submodule { options = {
    caelestia_shortcuts = o.opt { type = t.bool; description = "Answer Caelestia's Hyprland globals (caelestia:launcher, lock,\nscreenshot, brightnessUp, brightnessDown) like the spectra: ones."; rust = false; };
  }; };
  d.Cond = t.anything;
  d.Config = t.submodule { options = {
    clips = o.opt { type = d.Clips; description = "The replay buffer (gpu-screen-recorder) while a game session lives."; };
    dock = o.opt { type = d.GamingDock; description = "A dock on the stats panel's edge: slide out for it, or stay beside it."; rust = "replace"; };
    games = o.opt { type = (t.listOf t.str); description = "Class patterns that are games."; rust = [ "^steam_app_\\d+$" "^gamescope$" ]; };
    launchers = o.opt { type = (t.listOf t.str); description = "Process names: a window whose process or a parent is one is a game."; rust = [ "gamescope" "wine" "wine64" "wine-preloader" "wine64-preloader" "proton" "heroic" "lutris" "legendary" "umu-run" ]; };
    mixer = o.opt { type = d.Mixer; description = "The overlay's sound card: the game's own streams, these voice apps\n(names as the media widget matches them) and the default mic."; };
    not_games = o.opt { type = (t.listOf t.str); description = "Class patterns that are never games unless marked."; rust = [ "(?i)^steam$" "(?i)^heroic$" "(?i)lutris" "(?i)prismlauncher" "(?i)^itch$" "(?i)bottles" "(?i)minigalaxy" ]; };
    overlay = o.opt { type = d.Overlay; description = "`[gaming.overlay]`, `[gaming.clips]`, `[gaming.mixer]`."; };
    session_grace_s = o.opt { type = (t.ints.between 0 86400); description = "Seconds a game session outlives the game leaving the screen;\n0 ends it at once. 0-86400."; rust = 300; };
  }; };
  d.Config10 = t.submodule { options = {
    animation = o.opt { type = t.bool; description = "Animate lock and unlock."; rust = true; };
    animation_look = o.opt { type = d.LockMotion; description = "`blur` (the desktop blurs into the lock, default) or `push` (it shrinks back, the lock slides up).\n\n- `blur`: The desktop blurs and dims into the lock (default).\n- `push`: The desktop shrinks back, the lock slides up."; rust = "blur"; };
    at_start = o.opt { type = t.bool; description = "Lock once at session start."; rust = false; };
    background = o.opt { type = t.str; description = "`wallpaper` (that monitor's wallpaper, blurred), `color`, or an absolute image path."; rust = "wallpaper"; };
    battery = o.opt { type = d.LockBattery; description = "`[lock.battery]`: the battery and devices entry."; rust = { look = "devices"; }; };
    before_sleep = o.opt { type = t.bool; description = "Lock before the machine sleeps (holds a logind delay inhibitor)."; rust = true; };
    blur = o.opt { type = t.ints.u32; description = "Blur radius of the background picture, 0-64 (0 = none)."; rust = 32; };
    color = o.opt { type = t.str; description = "The background colour with `background = \"color\"`, opaque `#RRGGBB`."; rust = "#000000"; };
    debug = o.opt { type = t.bool; description = "Write a timing log, lock-debug.log in the state dir."; rust = false; };
    enable = o.opt { type = t.bool; description = "Lock on request (CLI, shortcut, idle, sleep); off: requests are ignored\nand no sleep inhibitor is held."; rust = true; };
    entries = o.opt { type = (t.listOf t.str); description = "What the lockscreen shows, in order: `clock`, `date`, `password`, then the\ncards top to bottom (steady first: `weather`, `battery`, `media`, `calendar`,\n`notifications`); unknown ones are left out."; rust = [ "clock" "date" "password" ]; };
    fingerprint = o.opt { type = d.FingerprintMode; description = "`auto`: a finger unlocks too, when fprintd has a reader and you an\nenrolled finger (PAM file `spectra-lock-fingerprint`); `off`: password only.\n\n- `auto`: On when fprintd has a reader and the user an enrolled finger.\n- `off`: Password only."; rust = "auto"; };
    fingerprint_fresh_ms = o.opt { type = (t.ints.between 0 10000); description = "A finger match this soon (ms, 0-10000) after the reader first asks,\nafter a lock or a wake, is ignored and the reader asked again: a reader\nin the power button keeps the press that woke the machine. 0: off."; rust = 1500; };
    input = o.opt { type = t.str; description = "Where the password field goes: `main` (default), `focused`, `all`, or a\nmonitor spec (role, port, `desc:`)."; rust = "main"; };
    layout = o.opt { type = d.LockLayout; description = "`split` (clock and field left, cards on the right edge), the only layout."; rust = "split"; };
    lock_from = o.opt { type = d.LockFade; description = "What the lock fades in from and the unlock fades out to."; rust = "desktop"; };
    monitors = o.opt { type = (t.listOf d.Override3); description = "`[[lock.monitors]]`: per-monitor overrides; the first whose `match` fits a monitor applies."; };
    on_lock = o.opt { type = (t.listOf (t.listOf t.str)); description = "Commands (argv lists) run in order once locked, each capped at 10 s."; rust = [ ]; };
    on_unlock = o.opt { type = (t.listOf (t.listOf t.str)); description = "Commands (argv lists) run in order once unlocked, each capped at 10 s."; rust = [ ]; };
    pam_dir = o.opt { type = t.str; description = "Folder with the PAM files (absolute path); unset: the ones shipped with the shell."; rust = null; };
    privacy = o.opt { type = (t.attrsOf d.LockPrivacy); description = "Privacy per entry, merged over the defaults."; rust = { }; };
    sleep_wait_ms = o.opt { type = t.ints.unsigned; description = "How long sleep waits for the whole lock, in ms (0-4500, default 4000)."; rust = 4000; };
    unlock_to = o.opt { type = d.LockFade; description = "What the lock fades in from and the unlock fades out to."; rust = "desktop"; };
    widgets = o.opt { type = d.LockWidgets; description = "How entries are drawn: `cards` (default) or `chips`."; rust = "cards"; };
  }; };
  d.Config11 = t.submodule { options = {
    enable = o.opt { type = t.bool; description = "Settings › Fingerprints (its rail row), the global\n`spectra:fingerprints` and `spectra fingerprint`. fprintd is\nasked only while the page shows."; rust = true; };
  }; };
  d.Config12 = t.submodule { options = {
    battery = o.opt { type = d.Battery; description = "`[idle.battery]`: the stages while on battery (needs `[power]`)."; };
    except_modes = o.opt { type = (t.listOf d.Mode); description = "With `mode = \"context\"`: no idle actions while one of these modes is on."; rust = [ "gaming" "sharing" ]; };
    lock_after_min = o.opt { type = (t.ints.between 0 1440); description = "Minutes idle before the session locks (0-1440, 0 = never)."; rust = 10; };
    mode = o.opt { type = d.IdleMode; description = "When idle actions run.\n\n- `off`: No idle actions.\n- `timer`: Lock and screens off after the timeouts, always.\n- `context`: The timer, but not while one of `except_modes` is on."; rust = "off"; };
    respect_inhibitors = o.opt { type = t.bool; description = "Apps that ask to stay awake (a playing video, a call) hold the idle actions off."; rust = true; };
    screens_off_after_min = o.opt { type = (t.ints.between 0 1440); description = "Minutes idle before the screens turn off (0-1440, 0 = never)."; rust = 15; };
  }; };
  d.Config13 = t.submodule { options = {
    battery_mode = o.opt { type = d.BatteryMode; description = "`[power.battery_mode]`: while on the battery, the stats panel samples\nevery 5 s instead of 2 s, the shell shortens its long animations and\nholds its pulsing dots still, and desktop widgets look for windows less\noften. Back on AC everything is as before."; };
    critical = o.opt { type = (t.ints.between 0 100); description = "Percent at or under which the battery is critical: another\nnotification, the bar entry in error (0-100, under `low`; 0 = none)."; rust = 5; };
    enable = o.opt { type = t.bool; description = "Read the battery (UPower) and the power profile (power-profiles-daemon)."; rust = true; };
    low = o.opt { type = (t.ints.between 1 100); description = "Percent at or under which the battery is low: a notification once\nper discharge, the bar entry in peach (1-100)."; rust = 15; };
    notify = o.opt { type = t.bool; description = "Send the low and critical notifications."; rust = true; };
  }; };
  d.Config14 = t.submodule { options = {
    enable = o.opt { type = t.bool; description = "Airplane mode over rfkill and Bluetooth pairing through Spectra's\nagent. Wi-Fi and Bluetooth themselves are the bar's (`wifi`,\n`bluetooth` entries)."; rust = true; };
  }; };
  d.Config15 = t.submodule { options = {
    enable = o.opt { type = t.bool; description = "Off: no OSD."; rust = true; };
    entries = o.opt { type = (t.listOf t.str); description = "What it shows, in order: `\"volume\"`, `\"mic\"`, `\"brightness\"`, `\"keyboard\"`\n(the keyboard backlight; only where there is one)."; rust = [ "volume" "brightness" "keyboard" ]; };
    hide_delay_ms = o.opt { type = (t.ints.between 200 30000); description = "Milliseconds it stays up after the last change (and while the pointer\nis on it), 200-30000."; rust = 2000; };
    hover = o.opt { type = t.bool; description = "A 1 px strip on every monitor's free right edge shows the OSD on hover."; rust = true; };
    look = o.opt { type = d.OsdLook; description = "How the OSD draws its values: rings on one drawer joined to the\nscreen edge (default), rings on their own discs, rings on one card,\nbare rings, sliders on a card."; rust = "drawer"; };
    modes = o.opt { type = (t.attrsOf d.ModeView); description = "Per mode (`gaming`, `sharing`, `locked` or one of `[modes.<name>]`):\n`\"normal\"` or `\"hidden\"`."; };
    monitor = o.opt { type = t.str; description = "Where it shows: `\"focused\"`, `\"all\"`, a role (`\"main\"`) or a monitor\nspec; a spec that matches nothing falls back to the focused monitor."; rust = "focused"; };
    orientation = o.opt { type = d.OsdOrientation; description = "The OSD's direction: `auto` follows its spot (a column on a left or\nright edge, a row on the top or bottom)."; rust = "auto"; };
  }; };
  d.Config16 = t.submodule { options = {
    enable = o.opt { type = t.bool; description = "Off: no media widget or media key actions."; rust = true; };
    modes = o.opt { type = (t.attrsOf d.ModeView); description = "Per mode (`gaming`, `sharing`, `locked` or one of `[modes.<name>]`):\n`\"normal\"` or `\"hidden\"`."; };
    pause_on_idle = o.opt { type = t.bool; description = "Pause while idle has the screens off; resumes on wake."; rust = false; };
    pause_on_lock = o.opt { type = t.bool; description = "Pause while locked; on unlock only what Spectra paused resumes."; rust = false; };
    player = o.opt { type = d.Player; description = "Which player the media widget shows.\n\n- `follow`: The one playing now; if none plays, the one that played last.\n- `prefer`: The first open player in `prefer`, else as `follow`."; rust = "follow"; };
    prefer = o.opt { type = (t.listOf t.str); description = "MPRIS identities (e.g. `\"YT Music\"`) for `player = \"prefer\"`; the\nfirst open one wins."; rust = [ ]; };
    widget = o.opt { type = d.WidgetConfig; description = "`[media.widget]`: the desktop media widget."; };
  }; };
  d.Config17 = t.submodule { options = {
    enable = o.opt { type = t.bool; description = "Off: no monitor is detected or controlled."; rust = true; };
    ignore = o.opt { type = (t.listOf t.str); description = "Monitor specs (role, port or `desc:`) never controlled."; rust = [ ]; };
    keys = o.opt { type = d.Keys; description = "Which screens the brightness keys change: `\"focused\"` (the monitor\nthe pointer is on), `\"all\"` or `\"panel\"` (the laptop's own; the\nfocused one without a panel).\n\n- `focused`: The monitor the pointer is on (what the keys always did).\n- `all`: Every controllable monitor.\n- `panel`: The laptop's panel; the focused monitor when there is none."; };
    step_percent = o.opt { type = (t.ints.between 1 50); description = "Percent per brightness up/down step, 1-50."; rust = 5; };
  }; };
  d.Config18 = t.submodule { options = {
    enable = o.opt { type = t.bool; description = "Off: no weather is fetched or shown."; rust = true; };
    ip_lookup = o.opt { type = d.IpLookupKind; description = "`\"ip-api\"` (a lookup over plain http) or `false` (none)."; rust = "ip-api"; };
    location = o.opt { type = t.str; description = "A place name (`\"Vienna\"`, looked up once by the geocoder) or\n`\"lat,lon\"`; unset: located by IP (`ip_lookup`)."; rust = null; };
    modes = o.opt { type = (t.attrsOf d.ModeView); description = "Per mode (`gaming`, `sharing`, `locked` or one of `[modes.<name>]`):\n`\"normal\"` or `\"hidden\"`."; };
    name = o.opt { type = t.str; description = "The shown place name (e.g. for coordinates)."; rust = null; };
    provider = o.opt { type = d.ProviderKind; description = "The weather source; only Open-Meteo so far."; };
    refresh_min = o.opt { type = (t.ints.between 15 360); description = "Minutes between fetches, 15-360."; rust = 30; };
    units = o.opt { type = d.Units; description = "Shown units; the cache stays metric, so a change needs no refetch.\n\n- `metric`: °C and km/h.\n- `imperial`: °F and mph."; rust = "metric"; };
    widget = o.opt { type = d.WidgetConfig2; description = "`[weather.widget]`: the desktop weather widget."; };
  }; };
  d.Config19 = t.submodule { options = {
    modes = o.opt { type = (t.attrsOf d.ModeView); description = "Per mode (`gaming`, `sharing`, `locked` or one of `[modes.<name>]`):\n`\"normal\"` or `\"hidden\"`. Unset, `locked` is `\"hidden\"` (the lock\ndraws its own clock)."; };
    widget = o.opt { type = d.WidgetConfig3; description = "`[clock.widget]`: the lock's clock and date on the desktop, under windows."; };
  }; };
  d.Config2 = t.submodule { options = {
    gpu = o.opt { type = t.str; description = "Overrides which DRM card to read GPU load from (e.g. `card1`).\nDefault: the card with the most VRAM."; rust = null; };
    monitor = o.opt { type = t.str; description = "Which monitor shows the stats panel: a role (`comms`, `leftmost`, ...),\n`desc:`, `make:`, `model:`, `serial:` or a connector name. Never the\nmain monitor or the game's; without a match the panel goes to the\n`comms` monitor, else the nearest other one (none: no panel)."; rust = null; };
  }; };
  d.Config20 = t.submodule { options = {
    enable = o.opt { type = t.bool; description = "On: it shows by itself once, on the first login without\n`$XDG_STATE_HOME/spectra/welcome.json`, after the first unlock and\nnever in game or sharing mode. Off: only `spectra welcome` and the\nlauncher row open it."; rust = true; };
    extra = o.opt { type = (t.listOf d.Extra); description = "Your own checks in the checks step, e.g. Tailscale or the sops age\nkey. They run only while the welcome is open."; };
    signed_in_timeout_min = o.opt { type = (t.ints.between 0 1440); description = "Minutes after the login until `spectra-signed-in.target` starts\nanyway (with a notification) when neither the vault nor the\nwelcome started it; 0: never."; rust = 10; };
  }; };
  d.Config21 = t.submodule { options = {
    accounts = o.opt { type = (t.listOf d.Account); description = "Optional: accounts live in the app (its Accounts page or\n`spectra-calendar login`). One declared here is read-only in the\napp; with `password_file` / `password_command` it needs no sign-in."; rust = [ ]; };
    default_calendar = o.opt { type = t.str; description = "`\"<account>/<calendar id>\"`: where new events go. Unset: the\nfirst writable shown calendar."; rust = null; };
    edit = o.opt { type = t.bool; description = "The shell may add, change and delete events."; rust = true; };
    enable = o.opt { type = t.bool; description = "Turns the calendar on (the service, the widget, the window). Default:\non in calendar.toml (the app's own file), off as `[calendar]` in config.toml."; rust = false; };
    lock = o.opt { type = d.LockConfig; description = "`[calendar.lock]`: the lock screen entry."; };
    modes = o.opt { type = d.Modes; description = "`[calendar.modes]`: what each mode shows."; };
    refresh_min = o.opt { type = (t.ints.between 5 240); description = "Minutes between syncs, 5-240."; rust = 15; };
    time_format = o.opt { type = d.TimeFormat; description = "How times are shown: 24-hour or 12-hour (am/pm)."; rust = "24h"; };
    undo_sec = o.opt { type = (t.ints.between 0 30); description = "Seconds a delete is held for undo, 0-30."; rust = 6; };
    week_start = o.opt { type = d.WeekStart; description = "The first day of the week in month and week views."; rust = "monday"; };
    widget = o.opt { type = d.WidgetConfig4; description = "`[calendar.widget]`: the desktop widget."; };
    window = o.opt { type = d.WindowConfig; description = "`[calendar.window]`: the calendar window."; };
  }; };
  d.Config22 = t.submodule { options = {
    accounts = o.opt { type = (t.listOf d.Account2); description = "Optional: accounts live in the app (its Accounts page or\n`spectra-music login`). One declared here is read-only in the app;\nwith `password_file` / `password_command` it needs no sign-in. Any\nnumber, names unique; the first is the default."; };
    audio_rate = o.opt { type = t.ints.u32; description = "The output sample rate in Hz: 0 (default) follows each file (joins\nwithin an album are bit-exact, PipeWire resamples; a rate change\nbetween tracks reopens the output, about 20 ms of silence); a fixed\nrate (8000-384000) never reopens it, mpv resamples other rates with a\nsmall seam at their joins. Takes effect when the player starts mpv\nagain (`spectra music restart`, or idle)."; rust = 0; };
    autoplay = o.opt { type = d.Autoplay; description = "`[music.autoplay]`."; };
    close = o.opt { type = d.CloseMode; description = "Closing the app window: hide (default) or quit."; rust = "hide"; };
    cover_cache_mb = o.opt { type = (t.ints.between 20 100000); description = "The cover cache's size limit in MB, 20-100000."; rust = 500; };
    decorations = o.opt { type = d.Decorations2; description = "With place = \"window\": the desktop's title bar or the window's own\nbuttons."; rust = "auto"; };
    enable = o.opt { type = t.bool; description = "Turns music on (the service, the app, the shell's music parts). Default:\non in music.toml (the app's own file), off as `[music]` in config.toml."; rust = false; };
    explicit = o.opt { type = d.Explicit; description = "Explicit podcasts, episodes and books: `hide` (default) or `show`."; rust = "hide"; };
    home = o.opt { type = (t.listOf d.Shelf); description = "Home's shelves (`[[music.layout.home]]` wins when set)."; rust = [ "recent" "newest" "starred" "random" ]; };
    home_look = o.opt { type = d.HomeLook; description = "How the `home` shelves look: `shelves` or `grid` (see `layout`)."; rust = "shelves"; };
    layout = o.opt { type = d.Layout2; description = "`[music.layout]`: the app's starting layout."; };
    look = o.opt { type = d.AppLook; description = "The app's own style and font, only while Spectra writes no\ntheme.json."; };
    lyrics = o.opt { type = d.Lyrics; description = "`[music.lyrics]`."; };
    modes = o.opt { type = d.Modes2; description = "`[music.modes]`: what each mode shows."; };
    monitor = o.opt { type = t.str; description = "The monitor for the overlay places and the widget: a role (`main`,\n`secondary`, `left-of-main` ...), a `model:`/`serial:`/`make:`/`desc:`\nspec or a connector. With Spectra, \"Show on\" on the widget is\nremembered and wins."; rust = "main"; };
    place = o.opt { type = d.Place4; description = "Where the library opens: an app window (the default), a shell\noverlay, an edge drawer, a dock panel\nor a desktop widget."; rust = "window"; };
    player_handover = o.opt { type = d.Handover; description = "`link` (default) or `build`."; rust = "link"; };
    podcasts = o.opt { type = d.Podcasts; description = "`[music.podcasts]`: order and play next."; };
    position = o.opt { type = d.Position3; description = "An edge or a corner (drawer and dock: its edge; widget: its corner)."; rust = "right"; };
    refresh_min = o.opt { type = (t.ints.between 5 1440); description = "Minutes between library syncs, 5-1440."; rust = 60; };
    search = o.opt { type = d.Search; description = "`[music.search]`."; };
    shuffle_button = o.opt { type = t.bool; description = "A shuffle button in the playback controls (off by default; S, the\nqueue header and the page buttons shuffle anyway)."; rust = false; };
    spoken = o.opt { type = d.Spoken; description = "`[music.spoken]`: smart rewind, the provider's progress."; };
    theme = o.opt { type = d.AppTheme; description = "The app's own look, only while Spectra writes no theme.json."; };
    window = o.opt { type = d.WindowMode; description = "With place = \"window\"."; rust = "float"; };
  }; };
  d.Config23 = t.submodule { options = {
    area = o.opt { type = t.str; description = "The HA area this computer is in (id or name): only the default;\nthe room is chosen in the app (the Accounts page, or\n`spectra-home area`), which wins."; rust = null; };
    bar = o.opt { type = d.Bar; description = "`[bar]`: the \"home\" entry in Spectra's bar."; };
    dashboards = o.opt { type = d.Dashboards; description = "`[dashboards]`: HA's Lovelace dashboards in the\noverview window's sidebar. Listed: the ones HA shows in its sidebar,\nminus `hide`, plus HA-hidden ones named in `show` (url path or title,\nany case). Dashboards with nothing we render are left out anyway."; };
    enable = o.opt { type = t.bool; description = "Turns home on (the service, the bar entry, the overview, the widget).\nDefault: on in home.toml (the app's own file), off as `[home]` in config.toml."; rust = false; };
    entities = o.opt { type = d.Entities; description = "Overrides of what discovery finds: `pin` adds entities from\noutside the area, `hide` drops some, `order` puts these first within\ntheir section, `rename` gives a name; unavailable entities (HA says\n`unavailable` or `unknown`) are left out unless `show_unavailable` or pinned."; };
    facts = o.opt { type = d.Facts; description = "`[facts]`: the headline numbers that are not just the room's first\nsensor of a kind. `power`: the computer's plug (shown as the room's\npower fact; pinned, so it may be outside the area). Without it no power\nfact: a lamp's plug is not the PC."; };
    modes = o.opt { type = d.Modes3; description = "`[modes]`: what a mode hides (the bar entry and the widget)."; };
    name = o.opt { type = t.str; description = "The keyring entry is `home/<name>`."; rust = "default"; };
    overview = o.opt { type = d.Overview; description = "`[overview]`: the whole home, a card per room."; };
    react = o.opt { type = d.React; description = "`[react]`: Spectra's modes drive Home Assistant. Empty by default."; };
    token_command = o.opt { type = t.str; description = "A shell command (`sh -c`) that prints the access token."; rust = null; };
    token_file = o.opt { type = t.str; description = "A file holding the long-lived access token (trimmed); else\n`token_command`, else the keyring."; rust = null; };
    url = o.opt { type = t.str; description = "Optional: the account lives in the app (the overview's Accounts\npage or `spectra-home login`). Set here, Home Assistant's address,\ne.g. `https://home.example.org`, read-only in the app; with\n`token_file` / `token_command` it needs no sign-in."; rust = null; };
    widget = o.opt { type = d.Widget; description = "`[widget]`: the home widget on the desktop or in the dock."; };
  }; };
  d.Config24 = t.submodule { options = {
    bar = o.opt { type = d.Bar2; description = "`[bar]`: Spectra's connect bar entry."; rust = { look = "devices"; }; };
    devices = o.opt { type = (t.listOf t.str); description = "Optional: a fixed order of the paired devices in Spectra's menu, the\nwindow and the lock, instead of the runtime one (the main device picked\nin the window or with `spectra-connect main`, then the most recently in\nreach, then by name). Names (any case) or ids, `\"*\"` the rest by name;\na paired device none of them names is left out. While it names a\ndevice, no main device can be picked. A command without a device goes\nto the first one in reach in the order."; rust = [ "*" ]; };
    enable = o.opt { type = t.bool; description = "Use the connect app (on where it is installed unless set)."; rust = false; };
    menu = o.opt { type = d.Menu; description = "`[menu]`: Spectra's connect menu (the bar entry's popout)."; rust = { away = "show"; max_rows = 6; }; };
    sms = o.opt { type = d.Sms; description = "`[sms]`: the conversations."; rust = { messages = 30; }; };
    window = o.opt { type = d.Window; description = "`[window]`: the window."; rust = { decorations = "auto"; }; };
  }; };
  d.Config25 = t.submodule { options = {
    providers = o.opt { type = (t.attrsOf t.str); description = "The provider of each `single` contract, by node name, e.g.\n`{ \"network@1\" = \"network\" }`. Unset: the only one (or the first by\nname)."; rust = { }; };
  }; };
  d.Config3 = t.submodule { options = {
    comms = o.opt { type = t.str; description = "The monitor for calls and screen shares: a monitor spec or a role\n(`secondary`, `left-of-main`, `right-of-main`, `leftmost`,\n`rightmost`); none by default."; rust = null; };
    layouts = o.opt { type = t.bool; description = "Dock and undock layouts: remember which workspaces were on which\nmonitor per set of connected monitors, and put them back when a\nknown set is plugged in again (a 3 s pill says so). Default: on\nonce a laptop panel (`eDP`, `LVDS`, `DSI`) was seen, so a desktop\nis untouched. `spectra monitors layouts` lists and forgets them."; rust = null; };
    main = o.opt { type = t.str; description = "The main monitor (a monitor spec). Default: the largest monitor."; rust = null; };
    media = o.opt { type = t.str; description = "The monitor for media: a monitor spec or a role, as `comms`; none by\ndefault."; rust = null; };
    widget_menu = o.opt { type = t.bool; description = "Right-click a desktop widget to pick its monitor on a map (\"Show\non\"), remembered across restarts. Off: a right click does what it\ndid without it and remembered picks are set aside (kept, not used),\nso each widget's `monitor` key applies."; rust = false; };
  }; };
  d.Config4 = t.submodule { options = {
    confirm_s = o.opt { type = (t.ints.between 5 120); description = "Seconds a tried layout waits for Keep before it goes back."; rust = 15; };
    enable = o.opt { type = t.bool; description = "Changing displays from Spectra (the page, Super+P, `spectra\ndisplays`); off: Spectra only reads them."; rust = true; };
    profiles = o.opt { type = t.bool; description = "Apply a kept layout again whenever its set of monitors is\nconnected (hotplug, login)."; rust = true; };
    rescue = o.opt { type = d.RescueSetting; description = "Windows come back: what was on an unplugged monitor goes to the main\none and returns when it is plugged in again (any port). `auto`: each\nwindow into the same slot when workspaces are per monitor (hyprsplit),\nelse whole workspaces; `true` is `auto`, `false` is `off`."; rust = "auto"; };
  }; };
  d.Config5 = t.submodule { options = {
    fallback = o.opt { type = d.Fallback; description = "When Spectra's picker can't start: `\"hyprland\"` (default: xdph's own\nhyprland-share-picker) or `\"cancel\"`."; };
    refresh = o.opt { type = (t.ints.between 0 60); description = "Takes the thumbnails again every this many seconds while the picker is\nopen, 0-60; 0 (default) takes them once, when it opens."; rust = 0; };
    restore = o.opt { type = d.Restore; description = "Where \"Allow restore\" starts: `\"xdph\"` (default: on when xdph's\n`allow_token_by_default` is on), `\"on\"` or `\"off\"`."; };
    section = o.opt { type = d.Section; description = "The section it opens on: `\"screens\"` (default), `\"windows\"`,\n`\"workspaces\"` or `\"region\"`."; rust = "screens"; };
    timeout = o.opt { type = (t.ints.between 10 3600); description = "Seconds the picker waits for a choice before it cancels, 10-3600\n(default 120). xdg-desktop-portal-hyprland has no limit of its own and\nhandles no other request meanwhile."; rust = 120; };
  }; };
  d.Config6 = t.submodule { options = {
    default_timeout_ms = o.opt { type = t.ints.unsigned; description = "How long a popup stays, in ms, when the app sets no timeout (critical ones stay)."; rust = 5000; };
    enable = o.opt { type = t.bool; description = "Run the notification server (off by default; stop Caelestia first)."; rust = false; };
    focus = o.opt { type = d.FocusHow; description = "How a click brings the app's window.\n\n- `switch`: Focus the window; Hyprland goes to its workspace (default).\n- `bring`: Move it to the current workspace first, then focus it.\n- `none`: Focus nothing."; rust = "switch"; };
    history = o.opt { type = d.HistoryInfo; description = "`[notifications.history]`: the panel's look and place."; rust = { actions = "always"; keep_clicked = false; keep_dismissed = false; look = "stacks"; no_split = [ ]; place = "drawer"; split_by_image = [ ]; }; };
    reply = o.opt { type = t.bool; description = "Inline replies (`inline-reply`): a Reply button on cards that offer\none (KDE Connect's messages), turning into a text field."; rust = true; };
    rules = o.opt { type = (t.listOf d.Rule); description = "`[[notifications.rules]]`: per-app rules; the first whose keys all match decides."; };
  }; };
  d.Config7 = t.submodule { options = {
    commands = o.opt { type = (t.listOf d.CustomCommand); description = "Own rows in the commands mode."; };
    favourites = o.opt { type = (t.listOf t.str); description = "Desktop ids that get a heart."; rust = [ ]; };
    hidden = o.opt { type = (t.listOf t.str); description = "Exact desktop ids to hide from the launcher."; rust = [ ]; };
    look = o.opt { type = d.LauncherLook; description = "How the selection is drawn."; rust = "tint"; };
    position = o.opt { type = d.LauncherPosition; description = "Where the launcher opens."; rust = "bottom"; };
    power = o.opt { type = d.PowerConfig; description = "Power rows."; };
    prefix = o.opt { type = t.str; description = "What starts the commands mode; `<prefix>wall ` the wallpapers."; rust = ">"; };
    super_tap = o.opt { type = d.SuperTap; description = "SUPER pressed and released alone toggles the launcher."; rust = { hold_ms = 400; when = "not_fullscreen"; }; };
    terminal = o.opt { type = (t.listOf t.str); description = "Argv prefix for terminal apps."; rust = [ "kitty" ]; };
  }; };
  d.Config8 = t.submodule { options = {
    audio = o.opt { type = d.BarAudio; description = "`[bar.audio]`: the audio entry and its popout."; rust = { click = "next-output"; icons = { }; look = "ring"; max = 1.0; middle_click = "mute"; popout = { enable = true; open = "hover"; sections = [ "outputs" "volume" "inputs" "mic" ]; }; right_click = "popout"; scroll = "volume"; skip = [ ]; skip_inputs = [ ]; step = 0.05; }; };
    clock = o.opt { type = d.BarClock; description = "`[bar.clock]`: the clock entry."; rust = { format = "hh\nmm"; }; };
    corners = o.opt { type = d.BarCorners; description = "How a flush bar meets the screen edges it touches: `all` also rounds\nthe two screen corners away from it, `round` only its own two."; rust = "all"; };
    custom = o.opt { type = (t.listOf d.CustomModule); description = "`[[bar.custom]]`: small plugins defined here, a program each (like\nWaybar's `custom` modules), placed by a `plugin:<name>` or\n`custom:<name>` entry."; rust = [ ]; };
    enable = o.opt { type = t.bool; description = "Show the bar (on every monitor unless a `[[bar.monitors]]` entry says otherwise)."; rust = true; };
    entries = o.opt { type = (t.listOf d.Entry); description = "What the bar shows, in order: `workspaces`, `spacer`, `tray`, `tray:<group name>`,\n`clock`, `audio`, `modes`, `weather`, `home`, `sharing`, `privacy`, `nextcloud`, `battery`, `connect`, `plugin:<name>` (a `[plugins.<name>]` or a `[[bar.custom]]`; `custom:<name>` names a `[[bar.custom]]` too), `status` (Wi-Fi, Bluetooth and battery in one\npill), `wifi`, `bluetooth`, any indicator or view id a node ships, and groups (an array of\nids drawn as one pill). `[designs.minimal.layout] bar` replaces it when set."; rust = [ "workspaces" "spacer" "tray" "clock" "audio" "modes" ]; };
    monitors = o.opt { type = (t.listOf d.Override); description = "`[[bar.monitors]]`: per-monitor overrides; the first whose `match` fits a monitor applies."; };
    nextcloud = o.opt { type = d.BarNextcloud; description = "`[bar.nextcloud]`: the Nextcloud entry (folder sync, its popout)."; rust = { show = "active"; }; };
    position = o.opt { type = d.BarPosition; description = "Which screen edge the bar sits on."; rust = "left"; };
    privacy = o.opt { type = d.BarPrivacy; description = "`[bar.privacy]`: the privacy entry (share, microphone, camera)."; rust = { show = "used"; }; };
    status = o.opt { type = d.BarStatus; description = "`[bar.status]`: the status pill and the Wi-Fi and Bluetooth popouts."; rust = { discover = true; icons = [ "wifi" "bluetooth" "battery" ]; portal_url = "http://neverssl.com"; }; };
    tray = o.opt { type = d.BarTray; description = "`[bar.tray]`: the system tray, its groups and icon tint."; rust = { groups = [ ]; look = "pills"; menu_icons = "glyphs"; move_menu = false; recolour = true; rest_collapsed = false; spread_by = "hue"; submenu = "title"; tint = "spread"; tint_strength = 0.6; }; };
    workspaces = o.opt { type = d.BarWorkspaces; description = "`[bar.workspaces]`: the workspace indicator."; rust = { focused = true; look = "dots"; max_windows = 0; only = "all"; per_monitor = 10; scroll = true; shown = 5; special = { icons = { }; name = false; place = "pill"; show = "all"; when = "open"; windows = false; }; windows = true; }; };
  }; };
  d.Config9 = t.submodule { options = {
    default = o.opt { type = t.str; description = "The wallpaper until the first pick (relative to `dir`, or absolute).\nOptional: a pick in the picker is remembered."; rust = null; };
    dir = o.opt { type = t.str; description = "The wallpaper folder (picker, rotation, relative paths); `~/` is expanded."; rust = "~/Pictures/Wallpapers"; };
    enable = o.opt { type = t.bool; description = "Off: no wallpaper is drawn."; rust = true; };
    fit = o.opt { type = d.Fit; description = "How a wallpaper fills its monitor."; rust = "cover"; };
    modes = o.opt { type = (t.attrsOf t.str); description = "A wallpaper per mode (`sharing`, `gaming`, `locked` or one of\n`[modes.<name>]`), relative to\n`dir` or absolute; `sharing` goes on every monitor during a share.\nWith `picker_choices` on, \"Sharing\" in the picker is remembered and\nwins."; rust = { }; };
    monitors = o.opt { type = (t.listOf d.Override2); description = "Per-monitor overrides."; };
    picker_choices = o.opt { type = t.bool; description = "The picker's \"Sharing\" and \"Private · <folder>\" chips and the\nthumbnail badges, remembered in the state dir. Off: `modes` and\n`private` alone apply, and choices made in the picker before are set\naside (kept, not used)."; rust = false; };
    private = o.opt { type = (t.listOf t.str); description = "Subfolders of `dir` hidden in the picker during a share and never\nused by rotation; one that does not exist is warned about. With\n`picker_choices` on, folders marked private in the picker add to\nthese."; rust = [ ]; };
    rotation = o.opt { type = d.Rotation; description = "`[wallpaper.rotation]`: a random wallpaper every few minutes."; };
    sets = o.opt { type = (t.listOf d.SetConfig); description = "Wallpaper sets declared here; sets saved from the picker live in\nthe state dir. A declared set wins over a saved one of the same name."; };
    share_linger_s = o.opt { type = t.ints.unsigned; description = "How long every monitor stays safe after the last share ends. Bridges an\napp's preview stream and the real share (Vesktop: off, then on again)."; rust = 0; };
    thumbnails = o.opt { type = t.bool; description = "A thumbnail cache for the picker strip; off: the strip decodes the\npictures itself."; rust = true; };
  }; };
  d.CustomCommand = t.submodule { options = {
    command = o.req { type = (t.listOf t.str); description = "The argv to run (not empty); a leading `~` or `~/` in a word is the\nhome, as in a shell."; };
    dangerous = o.opt { type = t.bool; description = "Counts down first, like the guarded power rows."; rust = false; };
    description = o.opt { type = t.str; description = "The row's second line."; rust = ""; };
    icon = o.opt { type = t.str; description = "A Material Symbols glyph name for the row."; rust = "terminal"; };
    name = o.req { type = t.str; description = "The row's title (not empty)."; };
  }; };
  d.CustomMode = t.enum [ "interval" "stream" "running" ];
  d.CustomModule = t.submodule { options = {
    env = o.opt { type = (t.attrsOf t.str); description = "Added to its environment."; rust = { }; };
    exec = o.opt { type = t.str; description = "The command (`sh -c`; a plugin folder's runs in that folder). Each\nline it prints is one value: JSON `{\"text\", \"icon\", \"tooltip\",\n\"state\", \"data\"}` (`state`: on, off, busy, warn, error; `data`:\nanything, for the plugin's look; Waybar's `alt`, `class` and\n`percentage` are read too), or plain text. In `running` mode its\nlines are the protocol's messages instead."; rust = ""; };
    icon = o.opt { type = t.str; description = "The glyph (a Material Symbols name) when a line names none."; rust = "extension"; };
    interval = o.opt { type = (t.ints.between 1 86400); description = "Seconds between runs in `interval` mode (1-86400, default 5)."; rust = 5; };
    menu = o.opt { type = t.str; description = "A command printing the popout's rows, one JSON line each:\n`{\"label\", \"sub\", \"icon\", \"checked\", \"exec\"}`; a row's `exec` runs\nwhen it is picked."; rust = null; };
    mode = o.opt { type = d.CustomMode; description = "`interval` (default), `running` or `stream`.\n\n- `interval`: Run `exec` every `interval` seconds; its last line is the value.\n- `stream`: Run `exec` once and keep it running; every line is a new value (Waybar's continuous scripts); nothing is sent to it.\n- `running`: Run `exec` once and keep it running; it talks JSON lines with Spectra on its stdin and stdout (docs/plugins/protocol.md)."; rust = "interval"; };
    name = o.opt { type = t.str; description = "Its name (`[[bar.custom]]` only): the bar entry `plugin:<name>` (or\n`custom:<name>`) and its log `$XDG_STATE_HOME/spectra/plugins/<name>.log`.\nLetters, digits, `-` and `_`."; rust = ""; };
    on_click = o.opt { type = t.str; description = "A command run on a left click (without `menu`; with it a click opens\nthe popout)."; rust = null; };
    on_demand = o.opt { type = t.bool; description = "A plugin folder's `running` program: start it only while an entry\nplaces the plugin (default: while it is enabled, e.g. one that only\nnotifies). A `[[bar.custom]]` always waits for its entry."; rust = false; };
    on_middle_click = o.opt { type = t.str; description = "A command run on a middle click."; rust = null; };
    on_right_click = o.opt { type = t.str; description = "A command run on a right click."; rust = null; };
    on_scroll_down = o.opt { type = t.str; description = "A command run on scrolling down over the entry."; rust = null; };
    on_scroll_up = o.opt { type = t.str; description = "A command run on scrolling up over the entry."; rust = null; };
    private = o.opt { type = t.bool; description = "Hide the text, the tooltip and the menu's labels while sharing (the\nglyph stays)."; rust = false; };
  }; };
  d.Dashboards = t.submodule { options = {
    enable = o.opt { type = t.bool; description = "Load HA's dashboards into the overview's sidebar."; rust = true; };
    hide = o.opt { type = (t.listOf t.str); description = "Dashboards left out (url path or title, any case)."; rust = [ ]; };
    show = o.opt { type = (t.listOf t.str); description = "Dashboards HA hides from its sidebar, listed anyway (url path or\ntitle, any case)."; rust = [ ]; };
  }; };
  d.Decorations = t.enum [ "auto" "app" "system" "none" ];
  d.Decorations2 = t.enum [ "auto" "app" "system" "none" ];
  d.Decorations3 = t.enum [ "auto" "app" "system" "none" ];
  d.Decorations4 = t.enum [ "auto" "app" "system" "none" ];
  d.Design = t.submodule { options = {
    layout = o.opt { type = d.Layout; description = "`[designs.<name>.layout]`: what goes into the design's slots."; };
  }; };
  d.Designs = t.submodule { options = {
    minimal = o.opt { type = d.Design; description = "`[designs.minimal]`: the minimal design."; };
  }; };
  d.Discs = t.enum [ "headers" "compact" ];
  d.Dock = t.submodule { options = {
    open = o.opt { type = d.DockOpen; description = "An opened retracting dock: \"reserve\" (default) takes its column back,\nthe windows make room; \"overlay\" slides over the windows."; rust = "reserve"; };
    retract = o.opt { type = d.DockRetract; description = "Which docks retract: hidden and reserving nothing until the\n`spectra:dock` global opens them on the focused monitor. \"main\"\n(default): a dock that lands on the main monitor (also a widget whose\nmonitor falls back onto it); \"always\"; \"never\" (always shown)."; rust = "main"; };
    separate = o.opt { type = d.DockSeparate; description = "How the sections of one dock are set apart: even padding and gaps on\nthe dock's surface (default), a full-width line in each gap, or a\nlighter card per section."; rust = "spaced"; };
    stay_open = o.opt { type = t.bool; description = "An opened retracting dock stays until `spectra:dock` again (default\ntrue; it never takes the keyboard). false: it closes on Esc or a\nclick outside, like a popout."; rust = true; };
  }; };
  d.DockLook = t.enum [ "panel" "card" ];
  d.DockLook2 = t.enum [ "panel" "card" ];
  d.DockLook3 = t.enum [ "panel" "card" ];
  d.DockOpen = t.enum [ "reserve" "overlay" ];
  d.DockRetract = t.enum [ "main" "always" "never" ];
  d.DockSeparate = t.enum [ "spaced" "hairline" "cards" ];
  d.Docked = t.enum [ "panel_off" "nothing" ];
  d.Edge = t.enum [ "top" "bottom" ];
  d.Edit = t.enum [ "inplace" "sheet" ];
  d.Entities = t.submodule { options = {
    hide = o.opt { type = (t.listOf t.str); description = "Entity ids left out."; rust = [ ]; };
    order = o.opt { type = (t.listOf t.str); description = "Entity ids put first within their section, in this order."; rust = [ ]; };
    pin = o.opt { type = (t.listOf t.str); description = "Entity ids added to the room, also from outside the area."; rust = [ ]; };
    rename = o.opt { type = (t.attrsOf t.str); description = "Names by entity id, instead of HA's."; rust = { }; };
    show_unavailable = o.opt { type = t.bool; description = "Also show entities HA reports as `unavailable` or `unknown`."; rust = false; };
  }; };
  d.Entry = (t.oneOf [ t.str (t.listOf t.str) ]);
  d.Explicit = t.enum [ "hide" "show" ];
  d.Extra = t.submodule { options = {
    check = o.req { type = (t.listOf t.str); description = "The command, as an argv list (no shell): exit 0 is OK. Runs with a\n5 s timeout, no input; it should only read."; };
    fix = o.opt { type = t.str; description = "A line to copy that fixes it; shown, never run."; rust = null; };
    help = o.opt { type = t.str; description = "A help URL (https)."; rust = null; };
    name = o.req { type = t.str; description = "What the row says (`Tailscale is up`)."; };
  }; };
  d.Facts = t.submodule { options = {
    house_power = o.opt { type = t.str; description = "The whole house's power (the overview's summary; pinned like\n`power`). Without it the overview shows no house power."; rust = null; };
    power = o.opt { type = t.str; description = "The computer's plug: a power sensor's entity id (shown as the\nroom's power fact)."; rust = null; };
  }; };
  d.Fallback = t.enum [ "hyprland" "cancel" ];
  d.FingerprintMode = t.enum [ "auto" "off" ];
  d.Fit = t.enum [ "cover" "contain" "center" "tile" ];
  d.FocusHow = t.enum [ "switch" "bring" "none" ];
  d.Follow = t.enum [ "covered" "busy" "off" ];
  d.Follow2 = t.enum [ "covered" "busy" "off" ];
  d.Follow3 = t.enum [ "covered" "busy" "off" ];
  d.GamingDock = t.enum [ "replace" "stack" ];
  d.Handover = t.enum [ "link" "build" ];
  d.HistoryActions = t.enum [ "always" "hover" ];
  d.HistoryInfo = t.submodule { options = {
    actions = o.opt { type = d.HistoryActions; description = "The cards' actions and × (the stacks look): `\"always\"` or `\"hover\"`."; rust = "always"; };
    keep_clicked = o.opt { type = t.bool; description = "Keep a clicked (activated) notification in history (default: removed)."; rust = false; };
    keep_dismissed = o.opt { type = t.bool; description = "Keep a popup closed with × in history (default: removed)."; rust = false; };
    look = o.opt { type = d.HistoryLook; description = "How the notification history panel lays out its entries: one big card\nper app stacked, fanned out on a click (default), Caelestia's\npicture-led app groups in a dark well, one card per app that opens\non a click, a timeline with search, app filter chips with\ncritical entries pinned."; rust = "stacks"; };
    no_split = o.opt { type = (t.listOf t.str); description = "Desktop ids never split per image (wins over both)."; rust = [ ]; };
    place = o.opt { type = d.HistoryPlace; description = "Where the history panel sits: a drawer joined to the right screen\nedge (default), or a card floating off it."; rust = "drawer"; };
    split_by_image = o.opt { type = (t.listOf t.str); description = "Desktop ids whose notifications the history splits per image (one\ngroup per website), on top of the apps whose desktop file has\nCategory WebBrowser."; rust = [ ]; };
  }; };
  d.HistoryLook = t.enum [ "stacks" "caelestia" "cards" "timeline" "filters" ];
  d.HistoryPlace = t.enum [ "drawer" "float" ];
  d.HomeLook = t.enum [ "shelves" "grid" ];
  d.Hours = t.enum [ "curve" "columns" "toggle" ];
  d.IdleMode = t.enum [ "off" "timer" "context" ];
  d.IpLookupKind = t.enum [ "ip-api" false ];
  d.Keys = t.enum [ "focused" "all" "panel" ];
  d.Kind = t.enum [ "caldav" ];
  d.Kind2 = t.enum [ "subsonic" "audiobookshelf" "jellyfin" "local" ];
  d.LauncherLook = t.enum [ "tint" "filled" ];
  d.LauncherPosition = t.enum [ "bottom" "top" "center" "bar" "corner" ];
  d.Layout = t.submodule { options = {
    bar = o.opt { type = (t.listOf d.Entry); description = "The bar, top to bottom: indicator and view ids (`workspaces`, `clock`,\n`audio`, a user node's id …), `spacer` (takes the free space), and\ngroups: an array of ids drawn as one pill (`[\"wifi\", \"bluetooth\",\n\"battery\"]`). Unset: `[bar] entries`, which it replaces when both are set."; rust = null; };
    monitors = o.opt { type = (t.listOf d.MonitorLayout); description = "`[[designs.<name>.layout.monitors]]`: a monitor's own slots; the first\nwhose `match` fits applies (over `[[bar.monitors]] entries`)."; };
    osd = o.opt { type = (t.listOf t.str); description = "The OSD, in order: level ids (`volume`, `mic`, `brightness`,\n`keyboard`, a user node's id …). Unset: `[osd] entries`, which it\nreplaces when both are set."; rust = null; };
  }; };
  d.Layout2 = t.submodule { options = {
    discs = o.opt { type = d.Discs; description = "Albums with two or more discs: a header row per disc, or \"1-01\"\nnumbers with a divider."; rust = "headers"; };
    edit = o.opt { type = d.Edit; description = "Edit `inplace` or in a `sheet`."; rust = "inplace"; };
    home = o.opt { type = (t.listOf d.Section2); description = "Home's sections; empty: `[music] home` / `home_look`."; };
    library_switch = o.opt { type = d.LibrarySwitch; description = "How a spoken section with two or more libraries picks one: a menu on\nits `header` (default) or a `switch`."; rust = "header"; };
    nav = o.opt { type = d.Nav; description = "`sidebar` with playlists, `rail`, `tabs` or a `bottom` bar."; rust = "sidebar"; };
    now_playing = o.opt { type = d.NowPlaying; description = "A right `panel`, a `bar`, or both."; rust = "panel"; };
    pages = o.opt { type = (t.listOf d.Page); description = "The navigation's pages in order; `None`: the shell's default set."; rust = null; };
    panel_head = o.opt { type = d.PanelHead; description = "The right panel's top: `none` (default) or a `title` (\"Now playing\"\nand a close button; only with `now_playing = \"bar+panel\"`)."; rust = "none"; };
    spoken_panel = o.opt { type = d.SpokenPanel; description = "What now playing lists beside a book or an episode: its `chapters`\nonly (default; nothing for an episode without), or\n`chapters+queue` (Chapters | Up next, an episode Up next | Lyrics)."; rust = "chapters"; };
  }; };
  d.LibrarySwitch = t.enum [ "header" "switch" ];
  d.LidConfig = t.submodule { options = {
    alone = o.opt { type = d.Alone; description = "Closed with no other screen: `\"lock\"` locks before logind suspends\n(no frame of the desktop shows on wake); `\"nothing\"`."; };
    docked = o.opt { type = d.Docked; description = "Closed with another screen on: `\"panel_off\"` moves the panel's\nworkspaces to that screen and turns the panel off; `\"nothing\"`."; };
  }; };
  d.LockBattery = t.submodule { options = {
    look = o.opt { type = d.LockBatteryLook; description = "`devices` (a Devices card with a row per device, default) or `power`\n(a Power card with a ring per device).\n\n- `devices`: A \"Devices\" card like weather and media: the laptop as the hero, a row with a level bar per device, away ones dimmed with their last charge.\n- `power`: A \"Power\" card: the laptop as the hero, a ring per device."; rust = "devices"; };
  }; };
  d.LockBatteryLook = t.enum [ "devices" "power" ];
  d.LockConfig = t.submodule { options = {
    empty = o.opt { type = d.LockEmpty; description = "With nothing left today, the lock entry is left out or says\n\"Nothing more today\"."; rust = "hidden"; };
    look = o.opt { type = d.LockLook; description = "The lock screen entry: the next event and \"+N\", the next event\nalone, the next two or \"N more today\"."; rust = "line+count"; };
  }; };
  d.LockEmpty = t.enum [ "hidden" "text" ];
  d.LockFade = t.enum [ "black" "desktop" ];
  d.LockLayout = t.enum [ "split" ];
  d.LockLook = t.enum [ "line+count" "line" "two" "count" ];
  d.LockMotion = t.enum [ "blur" "push" ];
  d.LockPrivacy = t.enum [ "hidden" "glance" "full" ];
  d.LockWidgets = t.enum [ "cards" "chips" ];
  d.Look = t.enum [ "cover" "app" "lyrics" ];
  d.Look2 = t.enum [ "hero" "tiles" "minimal" ];
  d.Look3 = t.enum [ "quiet" "bold" "balanced" ];
  d.LookConfig = t.submodule { options = {
    compact_below = o.opt { type = t.str; description = "`density = \"auto\"`: compact while every screen is smaller than this\n(logical px, `\"<width>x<height>\"`; smaller in either side counts)."; rust = "1600x1000"; };
    density = o.opt { type = d.LookDensity; description = "`\"comfortable\"` (default), `\"compact\"` or `\"auto\"` (compact while\nevery screen is smaller than `compact_below`). An experiment\n(166 DS2): the shell only; the apps keep their sizes."; rust = "comfortable"; };
    font = o.opt { type = d.LookFont; description = "The shell's font; all ship with Spectra."; rust = "rubik"; };
    style = o.opt { type = d.LookStyle; description = "The minimal design's style.\n\n- `filled`: Filled surfaces, like Caelestia.\n- `outlined`: Outlined, floating surfaces.\n- `flat`: Quiet, flat surfaces."; rust = "filled"; };
  }; };
  d.LookDensity = t.enum [ "comfortable" "compact" "auto" ];
  d.LookFont = t.enum [ "rubik" "inter" "geist" ];
  d.LookStyle = t.enum [ "filled" "outlined" "flat" ];
  d.Lyrics = t.submodule { options = {
    enable = o.opt { type = t.bool; description = "Show lyrics (from the server; with `online` also LRCLIB)."; rust = true; };
    look = o.opt { type = d.LyricsLook; description = "How now playing shows lyrics: the cover turns into them, a full view\nor a strip under the cover."; rust = "cover"; };
    offset_ms = o.opt { type = (t.ints.between (-60000) 60000); description = "Shifts every line: positive shows lines earlier (as LRC's `[offset:]`)."; rust = 0; };
    online = o.opt { type = t.bool; description = "Also ask LRCLIB (sends artist, title, album and length there)."; rust = false; };
  }; };
  d.LyricsLook = t.enum [ "cover" "full" "strip" ];
  d.Menu = t.submodule { options = {
    away = o.opt { type = d.Away; description = "Paired devices out of reach: `show` (dimmed, at the end) or `hide`.\nThe window always lists them."; rust = "show"; };
    max_rows = o.opt { type = (t.ints.between 1 20); description = "Device rows at most; past it the last row is \"n more in Connect\"."; rust = 6; };
  }; };
  d.Mixer = t.submodule { options = {
    voice = o.opt { type = (t.listOf t.str); description = "Voice chat apps whose streams the Sound card controls, up to 32 names."; rust = [ "vesktop" "discord" "webcord" "teamspeak" "mumble" ]; };
  }; };
  d.Mode = t.str;
  d.ModeChoice = t.enum [ "auto" "dark" "light" ];
  d.ModeDef = t.submodule { options = {
    active_while = o.opt { type = d.Cond; description = "On while this holds; unset: only by hand or by rules."; rust = null; };
    hidden = o.opt { type = t.bool; description = "Not listed in `state.modes` (a helper mode such as the sharing\npreset's `privacy`); rules and `explain` still see it."; rust = false; };
    icon = o.opt { type = t.str; description = "A Material Symbols name."; rust = null; };
    label = o.opt { type = t.str; description = "Shown in the settings view and the log."; rust = null; };
    manual = o.opt { type = t.bool; description = "`spectra mode <name> on|off|auto` may switch it."; rust = true; };
    on_start = o.opt { type = (t.listOf d.Action); description = "Run in order when the mode starts."; rust = [ ]; };
    on_stop = o.opt { type = (t.listOf d.Action); description = "Run in order when the mode stops."; rust = [ ]; };
    priority = o.opt { type = t.ints.s32; description = "When modes set the same setting, the higher priority wins; equal:\nthe mode defined later. Presets: sharing 100, locked 90, gaming 10."; rust = 0; };
    set = o.opt { type = (t.attrsOf t.anything); description = "Settings held while on (`\"<feature>.<name>\" = value`)."; rust = { }; };
    start_after_ms = o.opt { type = (t.ints.between 0 3600000); description = "The condition must hold this long before the mode starts, in ms."; rust = 0; };
    stop_after_ms = o.opt { type = (t.ints.between 0 3600000); description = "The condition must be gone this long before the mode stops, in ms."; rust = 0; };
  }; };
  d.ModeView = t.enum [ "normal" "hidden" ];
  d.Modes = t.submodule { options = {
    sharing = o.opt { type = d.Privacy; description = "What a screen share shows."; rust = "busy"; };
  }; };
  d.Modes2 = t.submodule { options = {
    sharing = o.opt { type = d.Privacy2; description = "What a screen share shows of the own player."; rust = "hidden"; };
  }; };
  d.Modes3 = t.submodule { options = {
    gaming = o.opt { type = d.Privacy3; description = "While game mode is on."; rust = "shown"; };
    sharing = o.opt { type = d.Privacy3; description = "While a screen share is on."; rust = "shown"; };
  }; };
  d.MonitorLayout = t.submodule { options = {
    bar = o.req { type = (t.listOf d.Entry); description = "This monitor's bar (replaces the layout's `bar` whole)."; };
    match = o.req { type = t.str; description = "The monitor: a role (`main`, `comms`, `media`), a port name (`DP-3`) or\n`desc:<description prefix>`."; };
  }; };
  d.Month = t.enum [ "split" "bars" "heat" ];
  d.Nav = t.enum [ "sidebar" "rail" "tabs" "bottom" ];
  d.NextcloudShow = t.enum [ "active" "always" ];
  d.NoAccount = t.enum [ "hide" "connect" ];
  d.NowPlaying = t.enum [ "panel" "bar" "bar+panel" ];
  d.Open = t.enum [ "hover" "click" ];
  d.OsdLook = t.enum [ "drawer" "discs" "card" "bare" "sliders" ];
  d.OsdOrientation = t.enum [ "auto" "vertical" "horizontal" ];
  d.Overlay = t.submodule { options = {
    place = o.opt { type = d.Place; description = "Where the overlay lives: `panel` (side panel, default) or `strip` (a HUD\nstrip on the game's monitor); `card` (over the game) is not built yet."; rust = "panel"; };
    strip_edge = o.opt { type = d.Edge; description = "The strip's edge of the game's monitor."; rust = "top"; };
  }; };
  d.Override = t.submodule { options = {
    audio = o.opt { type = d.BarAudio; description = "This monitor's audio entry (replaces `[bar.audio]` whole)."; };
    clock = o.opt { type = d.BarClock; description = "This monitor's clock (replaces `[bar.clock]` whole)."; };
    corners = o.opt { type = d.BarCorners; description = "How a flush bar meets the screen edges it touches: `all` also rounds\nthe two screen corners away from it, `round` only its own two."; };
    enable = o.opt { type = t.bool; description = "Show the bar on this monitor (replaces `[bar] enable`)."; };
    entries = o.opt { type = (t.listOf d.Entry); description = "This monitor's entries (replaces `[bar] entries` whole)."; };
    match = o.req { type = t.str; description = "The monitor: a role (`main`, `comms`, `media`), a port name (`DP-3`) or\n`desc:<description prefix>`."; };
    nextcloud = o.opt { type = d.BarNextcloud; description = "This monitor's Nextcloud entry (replaces `[bar.nextcloud]` whole)."; };
    position = o.opt { type = d.BarPosition; description = "Which screen edge the bar sits on."; };
    privacy = o.opt { type = d.BarPrivacy; description = "This monitor's privacy entry (replaces `[bar.privacy]` whole)."; };
    status = o.opt { type = d.BarStatus; description = "This monitor's status pill (replaces `[bar.status]` whole)."; };
    tray = o.opt { type = d.BarTray; description = "This monitor's tray (replaces `[bar.tray]` whole)."; };
    workspaces = o.opt { type = d.BarWorkspaces; description = "This monitor's workspace indicator (replaces `[bar.workspaces]` whole)."; };
  }; };
  d.Override2 = t.submodule { options = {
    fit = o.opt { type = d.Fit; description = "How a wallpaper fills its monitor."; };
    match = o.req { type = t.str; description = "The monitor: a role, a port or `desc:<start of description>`."; };
  }; };
  d.Override3 = t.submodule { options = {
    background = o.opt { type = t.str; description = "This monitor's background (replaces `[lock] background`)."; };
    blur = o.opt { type = t.ints.u32; description = "This monitor's blur radius (replaces `[lock] blur`)."; };
    color = o.opt { type = t.str; description = "This monitor's background colour (replaces `[lock] color`)."; };
    entries = o.opt { type = (t.listOf t.str); description = "This monitor's entries (replaces `[lock] entries`)."; };
    match = o.req { type = t.str; description = "The monitor: a role (`main`, `comms`, `media`), a port name (`DP-3`) or\n`desc:<description prefix>`."; };
  }; };
  d.Overview = t.submodule { options = {
    place = o.opt { type = d.OverviewPlace; description = "Where the home overview opens: an app window, a big panel over the\ndesktop, or a drawer out of the right edge."; rust = "window"; };
    scrim = o.opt { type = t.bool; description = "The panel darkens the desktop behind it."; rust = false; };
    window = o.opt { type = d.WindowMode2; description = "How the overview's window is placed (like music's `window`): opened\nfloating and centred, tiled by Hyprland, or left to your rules."; rust = "float"; };
  }; };
  d.OverviewPlace = t.enum [ "panel" "window" "drawer" ];
  d.Page = t.enum [ "home" "albums" "artists" "songs" "playlists" "genres" "search" "queue" "now" "lyrics" ];
  d.PanelHead = t.enum [ "none" "title" ];
  d.Place = t.enum [ "panel" "strip" "card" ];
  d.Place2 = t.enum [ "float" "dock" ];
  d.Place3 = t.enum [ "float" "dock" ];
  d.Place4 = t.enum [ "window" "float" "drawer" "dock" "widget" ];
  d.Place5 = t.enum [ "float" "dock" ];
  d.Player = t.enum [ "follow" "prefer" ];
  d.PluginEntry = t.submodule { options = {
    args = o.opt { type = (t.listOf t.str); description = "Words added to `exec` (each quoted for the shell; a leading `~/` is\nstill the home)."; rust = [ ]; };
    enable = o.opt { type = t.bool; description = "Load it (default true)."; rust = true; };
    env = o.opt { type = (t.attrsOf t.str); description = "Added to its program's environment."; rust = { }; };
    exec = o.opt { type = t.str; description = "Its program's command (`sh -c`), over the folder's `[program] exec`;\nwithout a folder, a program in `running` mode."; rust = null; };
    on_demand = o.opt { type = t.bool; description = "Start a `running` program only while a `plugin:<name>` bar entry\nplaces it (default: it runs while enabled, placed or not, e.g. one\nthat only notifies)."; rust = false; };
    settings = o.opt { type = (t.attrsOf t.anything); description = "Its own settings: `plugin.settings` in its look; its program gets\nthem in `welcome` (running) and as JSON in `SPECTRA_SETTINGS`."; rust = { }; };
    src = o.opt { type = t.str; description = "Its folder (with `plugin.toml`); default\n`$XDG_CONFIG_HOME/spectra/plugins/<name>`."; rust = null; };
    unsafe_imports = o.opt { type = t.bool; description = "Let it import what the lint refuses (`Quickshell.Hyprland`,\n`Quickshell.Services.Mpris`, `Quickshell.Services.Notifications`,\n`Quickshell.Io`): a guardrail against accidents, not a sandbox."; rust = false; };
    widget = o.opt { type = d.PluginWidget; description = "Its desktop widget's place (a plugin with a `widget` slot shows one\nonly with this table)."; rust = null; };
    window = o.opt { type = d.PluginWindowPrefs; description = "Its window (a look's `window`): `mode`, `size`."; rust = null; };
  }; };
  d.PluginWidget = t.submodule { options = {
    follow = o.opt { type = d.Follow; description = "Moves away when windows cover its spot.\n\n- `covered`: A window overlaps the widget's area on that monitor's workspace.\n- `busy`: Any window on that monitor's workspace.\n- `off`: It stays put."; rust = "covered"; };
    monitor = o.opt { type = t.str; description = "The connector, e.g. `DP-1` (no role or `desc:` selector yet);\nempty: the first monitor."; rust = ""; };
    position = o.opt { type = d.Position; description = "Its corner (or `center`)."; rust = null; };
    size = o.opt { type = t.ints.u32; description = "The card's width in px (default 320)."; rust = null; };
  }; };
  d.PluginWindowPrefs = t.submodule { options = {
    mode = o.opt { type = d.WindowMode3; description = "`float` (default) or `tile`."; rust = "float"; };
    size = o.opt { type = (t.listOf t.ints.u32); description = "Its size, `[w, h]`, over the plugin's own (at least 480 × 360)."; rust = null; };
  }; };
  d.PodcastOrder = t.enum [ "oldest" "newest" ];
  d.Podcasts = t.submodule { options = {
    order = o.opt { type = d.PodcastOrder; description = "A show's episodes oldest first (from the first episode on, the\ndefault: how you listen) or newest first."; rust = "oldest"; };
    play_next = o.opt { type = t.bool; description = "While an episode plays and nothing comes after it, the show's next\none (in its order) is queued."; rust = true; };
  }; };
  d.Polkit = t.submodule { options = {
    details = o.opt { type = d.PolkitDetails; description = "Whether the dialog's Details start `collapsed` or `open`."; rust = "collapsed"; };
    enable = o.opt { type = t.bool; description = "Register the shell as the session's polkit agent (the dialog for\npkexec, systemctl, enrolling a finger). Off by default: a session\nhas one agent, so stop any other (polkit-gnome, hyprpolkitagent)\nfirst; while another one holds the session the shell shows nothing\nand logs it once."; rust = false; };
  }; };
  d.PolkitDetails = t.enum [ "collapsed" "open" ];
  d.Position = t.enum [ "top-left" "top-right" "bottom-left" "bottom-right" "center" ];
  d.Position2 = t.enum [ "top-left" "top-right" "bottom-left" "bottom-right" "center" ];
  d.Position3 = t.enum [ "left" "right" "top-left" "top-right" "bottom-left" "bottom-right" "center" ];
  d.Position4 = t.enum [ "top-left" "top-right" "bottom-left" "bottom-right" "center" ];
  d.PowerAction = t.enum [ "lock" "suspend" "hibernate" "logout" "reboot" "shutdown" "firmware" ];
  d.PowerConfig = t.submodule { options = {
    actions = o.opt { type = (t.listOf d.PowerAction); description = "Which rows, in this order. Hibernate and firmware also need logind's yes."; };
    commands = o.opt { type = (t.submodule { options = {
      firmware = o.opt { type = (t.listOf t.str); };
      hibernate = o.opt { type = (t.listOf t.str); };
      lock = o.opt { type = (t.listOf t.str); };
      logout = o.opt { type = (t.listOf t.str); };
      reboot = o.opt { type = (t.listOf t.str); };
      shutdown = o.opt { type = (t.listOf t.str); };
      suspend = o.opt { type = (t.listOf t.str); };
    }; }); description = "An argv per action instead of the default (a leading `~/` is the home)."; };
    confirm = o.opt { type = (t.listOf d.PowerAction); description = "Rows that count down first."; };
    countdown_s = o.opt { type = (t.ints.between 1 30); description = "The countdown, 1-30 s."; rust = 5; };
  }; };
  d.Privacy = t.enum [ "busy" "hidden" "shown" ];
  d.Privacy2 = t.enum [ "hidden" "shown" ];
  d.Privacy3 = t.enum [ "shown" "hidden" ];
  d.Privacy4 = t.submodule { options = {
    share = o.opt { type = d.SharePrivacy; description = "`[privacy.share]`: what a screen share hides."; rust = { hide = [ "notifications" "music" "calendar" "wallpaper" "lock" "passwords" ]; hide_for_window = [ "passwords" ]; live = [ "notifications" "music" "calendar" "wallpaper" ]; window_shares = "same"; }; };
  }; };
  d.PrivacyShow = t.enum [ "used" "always" ];
  d.ProviderKind = t.enum [ "open-meteo" ];
  d.ProxyAuth = t.enum [ "none" "basic" ];
  d.React = t.submodule { options = {
    gaming = o.opt { type = d.Reaction; description = "What a mode does when it starts (`on`) and ends (`off`); see `react`."; };
    lock = o.opt { type = d.Reaction; description = "What a mode does when it starts (`on`) and ends (`off`); see `react`."; };
    sharing = o.opt { type = d.Reaction; description = "What a mode does when it starts (`on`) and ends (`off`); see `react`."; };
  }; };
  d.Reaction = t.submodule { options = {
    off = o.opt { type = t.str; description = "When it ends: an action like `on`, or `\"restore\"` (the snapshot\ntaken before `on`)."; rust = null; };
    on = o.opt { type = t.str; description = "When the mode starts: `\"scene.x\"` / `\"script.x\"`, or\n`\"<domain>.<service> <entity>|area:<id> key=value … [option]\"`."; rust = null; };
  }; };
  d.Reactions = t.submodule { options = {
    location = o.opt { type = t.str; description = "`\"lat,lon\"` in degrees, for `sunrise`/`sunset` in time windows;\ncomputed on this machine, never looked up. Unset: sun times are\na config error."; };
    presets = o.opt { type = (t.listOf t.str); description = "The shipped modes in use: `gaming`, `sharing`, `locked`. A\n`[modes.<name>]` of the same name changes a preset key by key."; rust = [ "gaming" "sharing" "locked" ]; };
  }; };
  d.RecordConfig = t.submodule { options = {
    dir = o.opt { type = t.str; description = "Where recordings are saved; `~/` is expanded."; rust = "~/Videos/Recordings"; };
    enable = o.opt { type = t.bool; description = "Off: `spectra record` does nothing."; rust = true; };
    extra_args = o.opt { type = (t.listOf t.str); description = "More arguments for the recorder (after `-v no`, so not `-v`)."; rust = [ ]; };
    recorder = o.opt { type = t.str; description = "The recorder adapter; only `\"gpu-screen-recorder\"` so far."; rust = "gpu-screen-recorder"; };
  }; };
  d.Renderer = t.enum [ "gl" "vulkan" ];
  d.RescueMode = t.enum [ "auto" "workspaces" "windows" "off" ];
  d.RescueSetting = (t.oneOf [ d.RescueMode t.bool ]);
  d.Restore = t.enum [ "xdph" "on" "off" ];
  d.Rotation = t.submodule { options = {
    enable = o.opt { type = t.bool; description = "Rotate the wallpaper; a pick by hand restarts the timer."; rust = false; };
    folder = o.opt { type = t.str; description = "A subfolder of `dir` to pick from; empty: all of `dir`. Never the\ncurrent or a private one."; rust = ""; };
    minutes = o.opt { type = (t.ints.between 1 1440); description = "Minutes between changes, 1-1440."; rust = 30; };
  }; };
  d.Rule = t.submodule { options = {
    action = o.req { type = d.RuleAction; description = "What a matching rule does with a notification."; };
    app = o.opt { type = t.str; description = "The app name the notification carries (exact, case-sensitive)."; rust = null; };
    category = o.opt { type = t.str; description = "The `category` hint (exact, e.g. `email.arrived`)."; rust = null; };
    desktop_entry = o.opt { type = t.str; description = "The `desktop-entry` hint (exact desktop id)."; rust = null; };
    urgency = o.opt { type = d.Urgency; description = "The notification's urgency."; rust = null; };
  }; };
  d.Rule2 = t.submodule { options = {
    cooldown_ms = o.opt { type = (t.ints.between 0 86400000); description = "Fire at most once in this long, in ms."; rust = 0; };
    debounce_ms = o.opt { type = (t.ints.between 0 3600000); description = "Fire once the trigger has been quiet this long, in ms."; rust = 0; };
    enable = o.opt { type = t.bool; rust = true; };
    name = o.req { type = t.str; description = "Unique; the rule's id in the log and in `spectra rules explain`."; };
    on = o.req { type = d.Trigger; description = "The event it starts on: `\"daemon.start\"`, `{ \"mode.start\" = \"meeting\" }` …"; };
    "then" = o.req { type = (t.listOf d.Action); description = "What it does, in order."; };
    when = o.opt { type = (t.listOf d.Cond); description = "Conditions that must all hold when it fires."; rust = [ ]; };
  }; };
  d.RuleAction = t.enum [ "default" "ignore" "popup_only" "keep_all" ];
  d.ScreenshotConfig = t.submodule { options = {
    after = o.opt { type = (t.listOf d.After); description = "What happens after a shot, in order (one value or a list); without\n`editor`, a notification offers Edit and Save."; rust = [ "clipboard" ]; };
    dir = o.opt { type = t.str; description = "Where shots are saved (`file`, the notification's Save, swappy's\ndefault folder); `~/` is expanded."; rust = "~/Pictures/Screenshots"; };
    enable = o.opt { type = t.bool; description = "Off: screenshots do nothing."; rust = true; };
  }; };
  d.Search = t.submodule { options = {
    history = o.opt { type = t.bool; description = "Keep and show recent searches (in the shell, `music/search.json`)."; rust = true; };
  }; };
  d.Section = t.enum [ "screens" "windows" "workspaces" "region" ];
  d.Section2 = t.submodule { options = {
    all = o.opt { type = t.bool; description = "An \"All\" button on the section header (unset: true)."; rust = null; };
    count = o.opt { type = (t.ints.between 1 60); description = "1-60."; rust = null; };
    kind = o.req { type = d.SectionKind; description = "What the section lists (`playlist` and `genre` need `source`)."; };
    look = o.opt { type = d.SectionLook; description = "Shelf, grid, list or playlist hero; unset: the kind's default."; rust = null; };
    rows = o.opt { type = (t.ints.between 1 3); description = "1-3."; rust = null; };
    size = o.opt { type = d.Size2; description = "Item size, `s` | `m` | `l` (unset: `m`)."; rust = null; };
    source = o.opt { type = t.str; description = "A playlist id (`playlist`) or a genre name (`genre`)."; rust = null; };
    title = o.opt { type = t.str; description = "At most 80 characters."; rust = null; };
  }; };
  d.SectionKind = t.enum [ "recent" "newest" "frequent" "starred" "random" "playlist" "genre" "top_artists" "recent_songs" "top_songs" "continue_books" "continue_episodes" ];
  d.SectionLook = t.enum [ "shelf" "grid" "list" "playlist-hero" ];
  d.SetConfig = t.submodule { options = {
    name = o.req { type = t.str; description = "The set's name (`spectra wallpaper set --set <name>`)."; };
    pictures = o.req { type = (t.attrsOf t.str); description = "Monitor -> picture (relative to `dir`, or absolute). The monitor is a\nposition (`left-of-main`, `main`, `right-of-main`, `leftmost`,\n`rightmost`) or any monitor spec."; };
    seed = o.opt { type = t.str; description = "Which picture drives the colours: a monitor (`left-of-main`,\n`main`, `right-of-main`, …) or `all` (all of them merged); unset:\n`[theme] wallpapers` decides."; };
  }; };
  d.ShareFrameMonitors = t.enum [ "shared" "all" ];
  d.ShareIndicator = t.submodule { options = {
    frame = o.opt { type = t.bool; description = "A thin red line round what is shared."; rust = true; };
    frame_monitors = o.opt { type = d.ShareFrameMonitors; description = "`[sharing.indicator] frame_monitors`: where the frame goes."; rust = "shared"; };
    look = o.opt { type = d.ShareIndicatorLook; description = "How the shell shows a running share, `[sharing.indicator] look`:\na red chip in the bar (default), a tab from the top edge, the bar\nturns red, or nothing beyond the plain modes glyph."; rust = "chip"; };
    monitors = o.opt { type = d.ShareMonitors; description = "`[sharing.indicator] monitors`: a scope, or a list of monitors, each a\nrole (`comms`, `leftmost`, ...), `desc:`, `make:`, `model:`, `serial:` or a\nconnector name; the daemon resolves them to connected monitor names."; rust = "all"; };
    workspace_mark = o.opt { type = d.ShareWorkspaceMark; description = "How a shared workspace is marked in its monitor's bar."; rust = "encase"; };
  }; };
  d.ShareIndicatorLook = t.enum [ "chip" "tab" "bar" "none" ];
  d.ShareItem = t.enum [ "notifications" "music" "calendar" "wallpaper" "lock" "passwords" ];
  d.ShareMonitors = (t.oneOf [ d.ShareScope (t.listOf t.str) ]);
  d.SharePrivacy = t.submodule { options = {
    hide = o.opt { type = (t.listOf d.ShareItem); description = "Hidden from every share. Default: all."; rust = [ "notifications" "music" "calendar" "wallpaper" "lock" "passwords" ]; };
    hide_for_window = o.opt { type = (t.listOf d.ShareItem); description = "Hidden from a window-only share with `window_shares = \"relaxed\"`."; rust = [ "passwords" ]; };
    live = o.opt { type = (t.listOf d.ShareItem); description = "May be shown or hidden for one share (the share card, the\n`spectra:sharePrivacy` key, `spectra privacy`); the rest is locked\nto `hide`. Default: all but lock and passwords."; rust = [ "notifications" "music" "calendar" "wallpaper" ]; };
    window_shares = o.opt { type = d.WindowShares; description = "A window-only share hides the same (`same`), or only\n`hide_for_window` (`relaxed`).\n\n- `same`: The same as any share (`hide`).\n- `relaxed`: Only `hide_for_window`: Spectra's popups and widgets are not in a window capture (Hyprland 0.57.1; not a promise)."; rust = "same"; };
  }; };
  d.ShareScope = t.enum [ "all" "shared" "comms" ];
  d.ShareWorkspaceMark = t.enum [ "encase" "tint" "dot" "none" ];
  d.SharedMark = t.enum [ "end" "marker" "off" ];
  d.Sharing = t.submodule { options = {
    hide_delay_ms = o.opt { type = t.ints.unsigned; description = "How long all shares must be off before sharing mode ends, in ms (default\n2000); bridges the share picker's preview flicker."; rust = 2000; };
    indicator = o.opt { type = d.ShareIndicator; description = "`[sharing.indicator]`: how the shell shows a share."; rust = { frame = true; frame_monitors = "shared"; look = "chip"; monitors = "all"; workspace_mark = "encase"; }; };
    picker = o.opt { type = d.Config5; description = "`[sharing.picker]`: Spectra's own screen-share picker (when xdph runs\nspectra-share-picker); read by the picker, checked here."; };
    show_delay_ms = o.opt { type = t.ints.unsigned; description = "How long a share must be on before sharing mode starts, in ms (default 2000; 0 = at once)."; rust = 2000; };
  }; };
  d.Shelf = t.enum [ "recent" "newest" "starred" "random" "frequent" ];
  d.ShellConfig = t.submodule { options = {
    renderer = o.opt { type = d.Renderer; description = "The graphics API the shell draws with. Applies when the shell\nstarts. Under Vulkan check the lock screen, the screenshot area\npicker and the share picker's previews.\n\n- `gl`: OpenGL.\n- `vulkan`: Vulkan: about a quarter less memory, one thread per window instead of seven (measured on AMD; untested on NVIDIA)."; rust = "gl"; };
  }; };
  d.SingleMonitor = t.enum [ "show" "hide" ];
  d.Size = t.enum [ "s" "m" "l" ];
  d.Size2 = t.enum [ "s" "m" "l" ];
  d.Sms = t.submodule { options = {
    messages = o.opt { type = (t.ints.between 1 500); description = "How many messages of a conversation are asked of the phone at once\n(more come when you scroll back)."; rust = 30; };
  }; };
  d.Source = t.enum [ "scheme" "wallpaper" ];
  d.SpecialPlace = t.enum [ "pill" "inline" "swap" ];
  d.SpecialShow = t.enum [ "all" "open" ];
  d.SpecialWhen = t.enum [ "open" "always" ];
  d.Spoken = t.submodule { options = {
    progress_refresh_s = o.opt { type = (t.ints.between 0 3600); description = "Seconds between reads of the provider's progress (another device\nlistened) while nothing plays here; 0: only before playing\n(15-3600 otherwise)."; rust = 60; };
    rewind_max_s = o.opt { type = (t.ints.between 0 300); description = "The most smart rewind goes back, seconds (0-300)."; rust = 30; };
    smart_rewind = o.opt { type = t.bool; description = "Resuming after a pause starts a little earlier: about 1 s after\n10 s, 5 s after a minute, 10 s after 10 minutes, 20 s after an\nhour, up to `rewind_max_s`; never into the chapter before. Never\nfor music."; rust = true; };
  }; };
  d.SpokenBar = t.enum [ "chapter" "book" "plain" "auto" "marked" ];
  d.SpokenPanel = t.enum [ "chapters" "chapters+queue" ];
  d.SuperTap = t.submodule { options = {
    hold_ms = o.opt { type = (t.ints.between 50 2000); description = "The longest hold that still counts as a tap, 50-2000 ms."; rust = 400; };
    when = o.opt { type = d.SuperTapWhen; description = "When a tap toggles the launcher.\n\n- `off`\n- `always`\n- `not_fullscreen`: Not while the focused monitor shows a fullscreen window."; rust = "not_fullscreen"; };
  }; };
  d.SuperTapWhen = t.enum [ "off" "always" "not_fullscreen" ];
  d.Switcher = t.enum [ "header" "tabs" "bubbles" "chips" "dots" "below" "pill" ];
  d.ThemeConfig = t.submodule { options = {
    contrast = o.opt { type = (t.numbers.between (-1.0) 1.0); description = "Material's contrast level, -1 (less) to 1 (more)."; rust = 0.0; };
    follow_preview = o.opt { type = t.bool; description = "Follow the wallpaper picker's preview (on any monitor; with\n`wallpapers = \"main\"` only on that one)."; rust = true; };
    mode = o.opt { type = d.ModeChoice; description = "Dark or light; `Auto` follows the wallpaper's brightness (caelestia-cli)."; rust = "auto"; };
    monitor = o.opt { type = t.str; description = "The main wallpaper's monitor, a role or monitor spec: the only one\nwith `wallpapers = \"main\"`, the base with `\"nudge\"`, the tie-break with\n`\"pick\"`."; rust = "main"; };
    scheme = o.opt { type = t.str; description = "The scheme: a name (shipped, or `~/.config/spectra/schemes/<name>.json`)\nor an absolute or `~/` path to a base16 YAML (the file Stylix is\nseeded with; light or dark from its `variant`). With\n`source = \"wallpaper\"` the colours until the first wallpaper is read,\nand when it can't be. A bad file warns and falls back to the default."; rust = "catppuccin-macchiato"; };
    source = o.opt { type = d.Source; description = "Where the colours come from.\n\n- `scheme`: A scheme file (`scheme`).\n- `wallpaper`: Generated from the wallpaper of `monitor`."; rust = "scheme"; };
    transition = o.opt { type = t.bool; description = "Cross-fade the colours when they change."; rust = true; };
    variant = o.opt { type = d.VariantChoice; description = "The Material scheme variant; `Auto` picks by how colourful the wallpaper\nis, as caelestia-cli's smart mode does."; rust = "auto"; };
    wallpapers = o.opt { type = d.Wallpapers; description = "Which monitors' wallpapers make the colours.\n\n- `all`: Every monitor's: their quantized colours merged, then the seed scored from them (a colour of one picture, steered by what they share).\n- `main`: Only the `monitor` one's.\n- `nudge`: The `monitor` one's hue and tone, its chroma the mean of all seeds'.\n- `pick`: One monitor's seed: the one whose hue the most colourful pixels of all wallpapers share."; rust = "main"; };
    weight = o.opt { type = d.Weight; description = "How much each wallpaper counts (`wallpapers` other than `\"main\"`).\n\n- `equal`: The same for every monitor.\n- `area`: By the monitor's pixels."; rust = "equal"; };
  }; };
  d.TimeFormat = t.enum [ "24h" "12h" ];
  d.Toggles = t.enum [ "sheet" "chips" ];
  d.TrayGroup = t.submodule { options = {
    categories = o.opt { type = (t.listOf t.str); description = "freedesktop desktop-file Categories (\"InstantMessaging\",\n\"Network\", \"AudioVideo\", …; case matters). After `items`, a tray\nitem whose desktop file lists one of them joins this group. The\ndesktop file is found by the item's id or title (same\nnormalisation as `items`) against the file's name,\n`StartupWMClass`, `Exec` program or `Name`. Items no group takes\nstay in the rest, as without it. One category in one group only."; rust = [ ]; };
    collapsed = o.opt { type = t.bool; description = "Folded behind a chevron that opens it in place."; rust = false; };
    items = o.opt { type = (t.listOf t.str); description = "Tray items, in this order. Each entry is an app name or desktop\nfile id (\"signal-desktop\", \"vesktop\", \"com.rtosta.zapzap\"; compared\nwithout case, \".desktop\", \"-desktop\" or Electron's\n\"_status_icon_<n>\"), a glob over the tray id and title (\"chrome*\"),\nor an exact tray id (right-click a tray icon to see it). An item\ngoes to the first group naming it; \"Move to group\" in its menu\noverrides this while `move_menu` is on (kept in the state dir, not here)."; rust = [ ]; };
    name = o.opt { type = t.str; description = "The group's name (optional)."; rust = null; };
  }; };
  d.TrayLook = t.enum [ "pills" "divider" ];
  d.TrayMenuIcons = t.enum [ "glyphs" "tint" "app" ];
  d.TraySpreadBy = t.enum [ "hue" "app" ];
  d.TraySubmenu = t.enum [ "title" "inline" ];
  d.TrayTint = t.enum [ "none" "accent" "shade" "primary" "spread" ];
  d.Trigger = t.anything;
  d.Units = t.enum [ "metric" "imperial" ];
  d.Urgency = t.enum [ "low" "normal" "critical" ];
  d.VariantChoice = t.enum [ "auto" "tonalspot" "vibrant" "expressive" "fidelity" "content" "neutral" "monochrome" "rainbow" "fruitsalad" ];
  d.View = t.enum [ "auto" "month" "week" "agenda" "days" ];
  d.Wallpapers = t.enum [ "all" "main" "nudge" "pick" ];
  d.WeekStart = t.enum [ "monday" "sunday" ];
  d.Weight = t.enum [ "equal" "area" ];
  d.Widget = t.submodule { options = {
    dock = o.opt { type = d.DockLook3; description = "The docked shape (with `place = \"dock\"`)."; rust = "panel"; };
    enable = o.opt { type = t.bool; description = "Show the home widget (the room's lights and facts)."; rust = false; };
    follow = o.opt { type = d.Follow3; description = "Whether the widget moves away when its spot is covered."; rust = "covered"; };
    follow_monitors = o.opt { type = (t.listOf t.str); description = "Monitors to follow to, in order (roles, ports or `desc:` specs);\nempty: home, then every monitor left to right."; rust = [ ]; };
    look = o.opt { type = d.WidgetLook; description = "Compact (chips per light) or full (every light with its slider)."; rust = "compact"; };
    monitor = o.opt { type = t.str; description = "The widget's monitor: a role like `main`, a port or `desc:<description>`."; rust = "main"; };
    place = o.opt { type = d.Place5; description = "A desktop widget or a section of the dock column."; rust = "float"; };
    position = o.opt { type = d.Position4; description = "The widget's corner on its monitor (docked: the edge of that corner)."; rust = "bottom-left"; };
    size = o.opt { type = (t.ints.between 200 800); description = "The card's width in logical px, 200-800."; rust = 360; };
  }; };
  d.WidgetConfig = t.submodule { options = {
    dock = o.opt { type = d.DockLook; description = "The docked shape."; rust = "panel"; };
    enable = o.opt { type = t.bool; description = "Off: no media widget."; rust = true; };
    follow = o.opt { type = d.Follow; description = "Whether a desktop widget moves away when its spot is covered.\n\n- `covered`: A window overlaps the widget's area on that monitor's workspace.\n- `busy`: Any window on that monitor's workspace.\n- `off`: It stays put."; rust = "covered"; };
    follow_monitors = o.opt { type = (t.listOf t.str); description = "Monitors (roles, ports or `desc:`) it may move to, in order; empty:\nhome, then every monitor left to right."; rust = [ ]; };
    look = o.opt { type = d.Look; description = "The look.\n\n- `cover`: The cover blurred behind the top, a big cover and title.\n- `app`: Like the music app's now playing (default).\n- `lyrics`: The synced lyric lines first."; rust = "app"; };
    lyrics = o.opt { type = t.bool; description = "Show Spectra's own player's current synced lyric line."; rust = true; };
    monitor = o.opt { type = t.str; description = "Its home monitor: a role (`main`, `secondary`, `left-of-main` ...), a\n`model:`/`serial:`/`make:`/`desc:` spec or a connector; falls back to\nthe main monitor. A default: \"Show on\" (right-click) is remembered."; rust = "media"; };
    place = o.opt { type = d.Place2; description = "On the desktop or docked to the edge of `position`."; rust = "float"; };
    position = o.opt { type = d.Position; description = "Widget corner on a monitor (media, weather)."; rust = "bottom-right"; };
    show_idle = o.opt { type = t.bool; description = "Also shown while no player exists (otherwise hidden)."; rust = false; };
    shuffle = o.opt { type = t.bool; description = "A shuffle button for Spectra's own player (off by default)."; rust = false; };
    single_monitor = o.opt { type = d.SingleMonitor; description = "While only one monitor is connected (a laptop alone): `show` (default)\nor `hide` (a crowded small screen); back with a second monitor."; rust = "show"; };
    size = o.opt { type = (t.ints.between 160 1200); description = "Card width in px, 160-1200."; rust = 360; };
    spoken_bar = o.opt { type = d.SpokenBar; description = "The seek bar for a book with chapters.\n\n- `chapter`: Over the current chapter (its elapsed and left), a thin book line beside it (default).\n- `book`: Over the whole book with a tick per chapter.\n- `plain`: Over the whole book, no ticks.\n- `auto`: `book` up to 20 chapters, else `chapter`.\n- `marked`: Over the whole book, the current chapter's span marked."; rust = "chapter"; };
    switcher = o.opt { type = d.Switcher; description = "The player switcher.\n\n- `header`: The player as the section header, a menu of players.\n- `tabs`: Slim tabs, the shown one labelled.\n- `bubbles`: Overlapping app bubbles on the cover (default).\n- `chips`: A chip per player on top.\n- `dots`: A dot per player under the card, arrows and the wheel.\n- `below`: The other players as mini rows below.\n- `pill`: The player line as a pill opening a list."; rust = "bubbles"; };
  }; };
  d.WidgetConfig2 = t.submodule { options = {
    dock = o.opt { type = d.DockLook; description = "The docked shape."; rust = "panel"; };
    enable = o.opt { type = t.bool; description = "Off: no weather widget."; rust = true; };
    follow = o.opt { type = d.Follow; description = "Whether a desktop widget moves away when its spot is covered.\n\n- `covered`: A window overlaps the widget's area on that monitor's workspace.\n- `busy`: Any window on that monitor's workspace.\n- `off`: It stays put."; rust = "covered"; };
    follow_monitors = o.opt { type = (t.listOf t.str); description = "Monitors (roles, ports or `desc:`) it may move to, in order; empty:\nhome, then every monitor left to right."; rust = [ ]; };
    hours = o.opt { type = d.Hours; description = "How the hours and days show.\n\n- `curve`: A temperature curve and three days with range bars (default).\n- `columns`: Hour columns and day rows.\n- `toggle`: One strip with an Hours | Days switch."; rust = "curve"; };
    look = o.opt { type = d.Look2; description = "The look.\n\n- `hero`: Condition-tinted hero.\n- `tiles`: Tiles like the home and lock cards (default).\n- `minimal`: One line and the temperature curve."; rust = "tiles"; };
    monitor = o.opt { type = t.str; description = "Its home monitor: a role (`main`, `secondary`, `left-of-main` ...), a\n`model:`/`serial:`/`make:`/`desc:` spec or a connector. A default:\n\"Show on\" (right-click) is remembered."; rust = "main"; };
    place = o.opt { type = d.Place2; description = "On the desktop or docked to the edge of `position`."; rust = "float"; };
    position = o.opt { type = d.Position; description = "Widget corner on a monitor (media, weather)."; rust = "top-right"; };
    single_monitor = o.opt { type = d.SingleMonitor; description = "While only one monitor is connected (a laptop alone): `show` (default)\nor `hide` (a crowded small screen); back with a second monitor."; rust = "show"; };
    size = o.opt { type = (t.ints.between 160 1200); description = "Card width in px, 160-1200."; rust = 360; };
  }; };
  d.WidgetConfig3 = t.submodule { options = {
    drift = o.opt { type = t.bool; description = "It moves a few pixels each minute along a slow figure-eight around\nits place (against burn-in); off (default): it stays exactly where\nthe lock draws its clock."; rust = false; };
    enable = o.opt { type = t.bool; description = "On: the big clock shows. Off by default."; rust = false; };
    follow = o.opt { type = d.Follow; description = "When it moves to another monitor and back: `busy` (default: any\nwindow on its monitor's workspace), `covered` (a window over it) or\n`off` (it stays).\n\n- `covered`: A window overlaps the widget's area on that monitor's workspace.\n- `busy`: Any window on that monitor's workspace.\n- `off`: It stays put."; rust = "busy"; };
    follow_monitors = o.opt { type = (t.listOf t.str); description = "Monitors (roles, ports or `desc:`) it may move to, in order; empty:\nhome, then every monitor left to right."; rust = [ ]; };
    monitor = o.opt { type = t.str; description = "Its home monitor: a role (`main`, `right-of-main` ...), a\n`model:`/`serial:`/`make:`/`desc:` spec or a connector; one that\nmatches nothing: the main monitor."; rust = "main"; };
    single_monitor = o.opt { type = d.SingleMonitor; description = "While only one monitor is connected (a laptop alone): `show` (default)\nor `hide` (a crowded small screen); back with a second monitor."; rust = "show"; };
  }; };
  d.WidgetConfig4 = t.submodule { options = {
    dock = o.opt { type = d.DockLook2; description = "The docked shape."; rust = "panel"; };
    enable = o.opt { type = t.bool; description = "Show the calendar widget on the desktop."; rust = true; };
    expand = o.opt { type = t.bool; description = "A click on the card's empty area grows S/M into the L layout."; rust = true; };
    follow = o.opt { type = d.Follow2; description = "Whether the widget moves away when its spot is covered."; rust = "covered"; };
    follow_monitors = o.opt { type = (t.listOf t.str); description = "Monitors to follow to, in order (roles, ports or `desc:` specs);\nempty: home, then every monitor left to right."; rust = [ ]; };
    height = o.opt { type = (t.ints.between 240 2000); description = "The card height in logical px (default: by size)."; rust = null; };
    look = o.opt { type = d.Look3; description = "The widget's detail look: quiet (dots, stripe rows), bold (filled\nbars) or balanced."; rust = "quiet"; };
    monitor = o.opt { type = t.str; description = "The widget's monitor: a role (`main`, `secondary`, `left-of-main`\n...), a `model:`/`serial:`/`make:`/`desc:` spec or a connector. A\ndefault: \"Show on\" (right-click) is remembered."; rust = "main"; };
    month = o.opt { type = d.Month; description = "The month view: `split` (a compact month over the selected day's\nlist), `bars` (title bars) or `heat` (days tinted by load)."; rust = "split"; };
    place = o.opt { type = d.Place3; description = "On the desktop or docked to the edge of `position`."; rust = "float"; };
    position = o.opt { type = d.Position2; description = "Widget corner on a monitor."; rust = "top-left"; };
    shared_mark = o.opt { type = d.SharedMark; description = "Where the share mark of shared calendars and their events sits."; rust = "end"; };
    size = o.opt { type = d.Size; description = "The widget's size: S 340x520, M 540x540, L 960x600 (month and\nday list; never expands)."; rust = "m"; };
    toggles = o.opt { type = d.Toggles; description = "How calendars are shown and hidden in the widget: a sheet behind a\nheader button or legend chips."; rust = "sheet"; };
    view = o.opt { type = d.View; description = "The widget's starting view (`auto` is agenda too);\n`days` is a week strip with today's list, only reachable here."; rust = "agenda"; };
  }; };
  d.WidgetLook = t.enum [ "compact" "full" ];
  d.Window = t.submodule { options = {
    decorations = o.opt { type = d.Decorations3; description = "The window's title bar and buttons (`auto`: its own buttons on a\nfloating desktop, none on a tiling one).\n\n- `auto`: The window's own minimize, maximize and close in its header on a floating desktop (KDE, GNOME) and nothing on a tiling one (Hyprland, sway, niri, river).\n- `app`: Always the window's own buttons (no desktop title bar).\n- `system`: The desktop's title bar.\n- `none`: Neither (the header still moves the window, the edges resize)."; rust = "auto"; };
  }; };
  d.WindowConfig = t.submodule { options = {
    close = o.opt { type = d.Close; description = "Closing hides the window (the process stays) or ends the app."; rust = "hide"; };
    decorations = o.opt { type = d.Decorations; description = "The window's title bar and buttons: `auto` is its own minimize,\nmaximize and close in the header on a floating desktop (KDE, GNOME)\nand nothing on a tiling one (Hyprland, sway, niri, river); `app`\nalways its own buttons (no desktop title bar); `system` the\ndesktop's title bar; `none` neither (the header still moves the\nwindow, the edges resize)."; rust = "auto"; };
    sidebar = o.opt { type = t.bool; description = "Whether the window opens with its sidebar the first time (then it\nremembers)."; rust = true; };
    view = o.opt { type = d.WindowView; description = "The view the window opens with the first time (then it remembers).\n\n- `day`\n- `month`\n- `agenda`\n- `week`: The Year view was dropped (161); a config that still names it opens Week."; rust = "week"; };
    window = o.opt { type = d.WindowPlace; description = "How the window is placed: opened about 1760x1040 so Hyprland floats\nand centres it, left to Hyprland (tiled), or to the user's rules."; rust = "float"; };
  }; };
  d.WindowConfig2 = t.submodule { options = {
    decorations = o.opt { type = d.Decorations4; description = "The title bar and buttons: `auto` is the windows' own minimize,\nmaximize and close on a floating desktop (KDE, GNOME) and none on\na tiling one.\n\n- `auto`: The window's own minimize, maximize and close in its header on a floating desktop (KDE, GNOME) and nothing on a tiling one (Hyprland, sway, niri, river).\n- `app`: Always the window's own buttons (no desktop title bar).\n- `system`: The desktop's title bar.\n- `none`: Neither (the header still moves the window, the edges resize)."; rust = "auto"; };
  }; };
  d.WindowMode = t.enum [ "float" "tile" "rules" ];
  d.WindowMode2 = t.enum [ "float" "tile" "rules" ];
  d.WindowMode3 = t.enum [ "float" "tile" ];
  d.WindowPlace = t.enum [ "float" "tile" "rules" ];
  d.WindowShares = t.enum [ "same" "relaxed" ];
  d.WindowView = t.enum [ "day" "month" "agenda" "week" ];
  d.WorkspacesLook = t.enum [ "dots" "numbers" "numbers-merged" "dots-merged" ];
  d.WorkspacesOnly = t.enum [ "all" "active" ];
in
{
  apps = o.opt { type = d.AppsInfo; description = "`[apps]`: how the shell shows music, calendar and home without an\naccount."; rust = { calendar = { no_account = "hide"; }; home = { no_account = "hide"; }; music = { no_account = "hide"; }; nextcloud = { no_account = "hide"; }; }; };
  bar = o.opt { type = d.Config8; description = "`[bar]`: the bar."; };
  brightness = o.opt { type = d.Config17; description = "`[brightness]`: monitor brightness via ddcutil/brightnessctl."; };
  calendar = o.opt { type = d.Config21; description = "`[calendar]`: the calendar app; calendar.toml wins when it exists."; };
  clock = o.opt { type = d.Config19; description = "`[clock]`: the big clock, the lock's clock on the desktop."; };
  compat = o.opt { type = d.Compat; description = "`[compat]`: switches for working with other shells' setups."; };
  connect = o.opt { type = d.Config24; description = "`[connect]`: the connect app (170); validated here, the connect service\nand the daemon's connect client read it (or connect.toml)."; rust = { bar = { look = "devices"; }; devices = [ "*" ]; enable = false; menu = { away = "show"; max_rows = 6; }; sms = { messages = 30; }; window = { decorations = "auto"; }; }; };
  designs = o.opt { type = d.Designs; description = "`[designs.<name>]`: each design's own settings: its layout, the ids\nin its slots (198)."; };
  displays = o.opt { type = d.Config4; description = "`[displays]`: the Displays page, profiles per set of monitors and the\nwindow rescue (182)."; };
  dock = o.opt { type = d.Dock; description = "`[dock]`: settings for every dock."; };
  fingerprint = o.opt { type = d.Config11; description = "`[fingerprint]`: the window to add and remove fingers (fprintd)."; };
  gaming = o.opt { type = d.Config; description = "`[gaming]`: game detection, game mode and the game overlay."; };
  home = o.opt { type = d.Config23; description = "`[home]`: the Home Assistant app; validated here, the home\nservice reads it (or home.toml)."; };
  idle = o.opt { type = d.Config12; description = "`[idle]`: what happens when the session is idle."; };
  launcher = o.opt { type = d.Config7; description = "`[launcher]`: the app launcher and its modes."; };
  lid = o.opt { type = d.LidConfig; description = "`[lid]`: what closing the laptop lid does."; };
  lock = o.opt { type = d.Config10; description = "`[lock]`: the lockscreen."; };
  look = o.opt { type = d.LookConfig; description = "`[look]`: style and font of the minimal design."; };
  media = o.opt { type = d.Config16; description = "`[media]`: the MPRIS player and the media widget."; };
  modes = o.opt { type = (t.attrsOf d.ModeDef); description = "`[modes.<name>]`: your own modes, and changes to a preset's keys (127)."; rust = { }; };
  monitors = o.opt { type = d.Config3; description = "`[monitors]`: which monitor is main, comms and media."; };
  music = o.opt { type = d.Config22; description = "`[music]`: the music app; music.toml wins when it exists."; };
  notifications = o.opt { type = d.Config6; description = "`[notifications]`: the notification server, popups and history."; };
  osd = o.opt { type = d.Config15; description = "`[osd]`: the volume, brightness and mic OSD."; };
  plugins = o.opt { type = (t.attrsOf d.PluginEntry); description = "`[plugins.<name>]`: plugins (a program, a look or both) and their\nsettings; small ones defined in config.toml are `[[bar.custom]]`."; };
  polkit = o.opt { type = d.Polkit; description = "`[polkit]`: the shell as the session's polkit agent."; };
  power = o.opt { type = d.Config13; description = "`[power]`: the laptop battery and the power profile."; };
  privacy = o.opt { type = d.Privacy4; description = "`[privacy]`: what a screen share hides (130)."; rust = { share = { hide = [ "notifications" "music" "calendar" "wallpaper" "lock" "passwords" ]; hide_for_window = [ "passwords" ]; live = [ "notifications" "music" "calendar" "wallpaper" ]; window_shares = "same"; }; }; };
  radios = o.opt { type = d.Config14; description = "`[radios]`: airplane mode and Bluetooth pairing."; };
  reactions = o.opt { type = d.Reactions; description = "`[reactions]`: which shipped modes are in use (127)."; rust = { presets = [ "gaming" "sharing" "locked" ]; }; };
  record = o.opt { type = d.RecordConfig; description = "`[record]`: screen recording."; };
  router = o.opt { type = d.Config25; description = "`[router]`: the node router (196): which node provides each `single`\ncontract."; };
  rules = o.opt { type = (t.listOf d.Rule2); description = "`[[rules]]`: when a trigger fires and every condition holds, run\nthe actions in order (127)."; rust = [ ]; };
  screenshot = o.opt { type = d.ScreenshotConfig; description = "`[screenshot]`: screenshots."; };
  sharing = o.opt { type = d.Sharing; description = "`[sharing]`: screen-share detection and its indicator."; };
  shell = o.opt { type = d.ShellConfig; description = "`[shell]`: how the shell's Quickshell process renders."; rust = { renderer = "gl"; }; };
  stats = o.opt { type = d.Config2; description = "`[stats]`: the system stats panel of game mode."; };
  theme = o.opt { type = d.ThemeConfig; description = "`[theme]`: the colour scheme."; };
  wallpaper = o.opt { type = d.Config9; description = "`[wallpaper]`: wallpapers per monitor, picker, modes, rotation."; };
  weather = o.opt { type = d.Config18; description = "`[weather]`: weather from Open-Meteo, its widget and entries."; };
  welcome = o.opt { type = d.Config20; description = "`[welcome]`: the welcome on the first login."; };
  window = o.opt { type = d.WindowConfig2; description = "`[window]`: the shell's own app windows (home, settings, welcome, plugins)."; };
}
