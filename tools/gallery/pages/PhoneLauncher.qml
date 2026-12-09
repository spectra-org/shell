import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/modules/launcher"

// The phone in the launcher (PF3): "phone" in the apps mode (one row per
// action, then the phone itself; no app matches here), the phone's commands
// in the commands mode (">run"). The rows come from state.phone (FakePhone)
// as in the shell.
Page {
    id: page

    readonly property var galleryState: ({
            phone: FakePhone.info("ok")
        })

    Row {
        spacing: Look.space.xl

        LauncherScreen {
            label: "PF3: \"phone\" (apps mode)"
            bar: false
            screenHeight: 560
            mode: "apps"
            results: Launcher.phoneRows("phone")
        }
        LauncherScreen {
            label: "PF3: \">run\" (the phone's commands)"
            bar: false
            screenHeight: 560
            mode: "commands"
            results: Launcher.commandRows("run").filter(r => r.cmd.section === "phone")
        }
    }
}
