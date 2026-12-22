import QtQuick
import "../../../modules/launcher"
import "../../../modules/plugins"

// Plugins' commands in the launcher (185 PX3): hands the commands and a
// pick list's rows to the launcher and carries the choices out; a
// keybind's or `spectra plugin run`'s pick list opens the launcher on it.
QtObject {
    readonly property Binding commands: Binding {
        target: LauncherPlugins
        property: "commands"
        value: PluginPlaces.commands
    }
    readonly property Binding rows: Binding {
        target: LauncherPlugins
        property: "pickRows"
        value: LauncherPlugins.pick ? Plugins.module(LauncherPlugins.pick.plugin)?.rows ?? [] : []
    }
    readonly property Connections launcher: Connections {
        target: LauncherPlugins
        function onRun(cmd: var): void {
            PluginPlaces.run(cmd);
        }
        function onPicked(pick: var, row: int): void {
            Plugins.act("pick", pick.plugin, row);
        }
    }
    readonly property Connections asks: Connections {
        target: PluginPlaces
        function onRowsAskChanged(): void {
            const a = PluginPlaces.rowsAsk;
            if (!a || LauncherPlugins.pick)
                return;
            if (!Launcher.open)
                Launcher.show();
            LauncherPlugins.enter(a.name, a.id, Launcher.query);
            Launcher.query = "";
        }
    }
}
