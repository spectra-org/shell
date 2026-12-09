import QtQuick
import "../../../modules/launcher"
import "../../../modules/phone"

// The phone's launcher rows (170 PF3): hands Phone.commands to the launcher
// and carries out the chosen one (modules never import each other).
QtObject {
    readonly property Binding rows: Binding {
        target: Launcher
        property: "extra"
        value: Phone.commands
    }
    readonly property Connections run: Connections {
        target: Launcher
        function onExtraActivated(cmd: var): void {
            if (cmd.section === "phone")
                Phone.run(Object.assign({
                    monitor: Launcher.screenName
                }, cmd.extra));
        }
    }
}
