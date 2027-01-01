# home node

The home app's bar entry and popout as views (198).

## How it works now
- **View `home` (`HomeEntry.qml`, fits `bar`):** the home package's `HomeBarEntry` (empty unless the home service shows a room), or with no account and `[apps.home] no_account = "connect"` minimal's connect pill.
- **View `home-popout` (`HomePopout.qml`, fits `popout`):** the package's `HomePopoutContent`. The package's entry asks for a popout by kind, so the entry view passes it a stand-in that asks for this view.
- **No contract:** nothing of Home Assistant passes the router or the daemon; both views read the shell's `Home` (the home service over its own socket).
- Both use minimal's extras, so they are minimal's only.
