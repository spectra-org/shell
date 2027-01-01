import QtQuick
import "shell/modules/osd"
import "shell/modules/media"

// What the checked pieces read: the daemon's state and the pinned contracts.
QtObject {
    id: state

    required property string screenName

    // One monitor's brightness, so the OSD has a row.
    readonly property var pinned: ({
            "level@1": {
                brightness: {
                    levels: [
                        {
                            id: "brightness:" + state.screenName,
                            icon: "light_mode",
                            value: 0.4,
                            off: false,
                            toggles: false,
                            label: "",
                            monitor: state.screenName,
                            steps: null,
                            tone: "secondary"
                        }
                    ]
                }
            }
        })

    // The state each piece reads, as the daemon would send it.
    function stateWith(mediaHidden, dock) {
        const widget = Object.assign({}, Media.defaultInfo.widget, {
            place: "dock",
            position: "bottom-right",
            show_idle: true,
            monitors: [state.screenName]
        });
        return {
            osd: Object.assign({}, Osd.defaultInfo, {
                entries: ["brightness"],
                monitor: "all",
                hover: false,
                look: "drawer",
                hide_delay_ms: 600000
            }),
            media: Object.assign({}, Media.defaultInfo, {
                widget: widget,
                hidden: mediaHidden
            }),
            dock: Object.assign({
                separate: "spaced",
                retract: "never",
                stay_open: true,
                open: "reserve"
            }, dock ?? {}),
            roles: {
                main: state.screenName
            }
        };
    }
}
