# connect node

The connect app's bar entry and menu as views (198).

## How it works now
- **View `connect` (`ConnectBar.qml`, fits `bar`):** minimal's `ConnectBarEntry`; grouped in the status pill it takes the pill's ground and slot size (`grouped`). The launcher's device row pins its menu on the asked monitor.
- **View `connect-popout` (`ConnectPopout.qml`, fits `popout`):** minimal's `ConnectPopoutContent`.
- **No contract:** both read the shell's `Connect` (`state.connect` and its actions, as before).
- Both use minimal's extras, so they are minimal's only.
