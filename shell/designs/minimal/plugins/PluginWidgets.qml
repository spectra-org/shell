import QtQuick
import Quickshell
import "../../../modules/plugins"

// Every QML plugin's desktop widget (184): one window per screen, shown
// on its `monitor` (empty: the first screen).
Scope {
    Variants {
        model: Quickshell.screens

        Scope {
            id: screenScope
            required property var modelData

            Instantiator {
                model: Plugins.widgets

                PluginWidget {
                    required property string modelData
                    readonly property var widgetConf: Plugins.qml(modelData)?.widget ?? ({})
                    readonly property string home: widgetConf.monitor || (Quickshell.screens[0]?.name ?? "")
                    name: modelData
                    conf: widgetConf
                    screen: screenScope.modelData
                    available: screenScope.modelData.name === home
                }
            }
        }
    }
}
