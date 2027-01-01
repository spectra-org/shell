# nextcloud node

The Nextcloud app's bar entry and popout as views (198).

## How it works now
- **View `nextcloud` (`NextcloudBar.qml`, fits `bar`):** minimal's `NextcloudEntry` with `[bar.nextcloud] show`; grouped in the status pill it is plain (`grouped`).
- **View `nextcloud-popout` (`NextcloudPopout.qml`, fits `popout`):** minimal's `NextcloudCard`.
- **No contract, by privacy:** folder names, the user and the server come from the sync service over its own socket into this qs (the shell's `Nextcloud`) and never pass the router or the daemon.
- Both use minimal's extras, so they are minimal's only.
