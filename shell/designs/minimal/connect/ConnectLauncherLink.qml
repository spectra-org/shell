import QtQuick
import "../../../modules/launcher"
import "../../../modules/connect"

// The devices' launcher rows (170 PF3, 175): hands Connect.commands to the launcher
// and carries out the chosen one (modules never import each other).
QtObject {
    readonly property Binding rows: Binding {
        target: Launcher
        property: "extra"
        value: Connect.commands
    }
    readonly property Connections run: Connections {
        target: Launcher
        function onExtraActivated(cmd: var): void {
            if (cmd.section === "connect")
                Connect.run(Object.assign({
                    monitor: Launcher.screenName
                }, cmd.extra));
        }
    }
}
