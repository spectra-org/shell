import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/music"

// The music library's states: no account (the login hint), off,
// connecting, offline, an error (the proxy refused), an empty list, and a
// whole library while sharing hides titles and covers (narrow and wide).
Page {
    Component.onCompleted: FakeMusic.use({
        hidden: true
    })

    component StateCard: Surface {
        property alias status: st.status
        property alias error: st.error
        width: 360
        height: 300
        radius: Look.radiusLarge
        floating: true
        MusicStatus {
            id: st
            anchors.fill: parent
        }
    }

    Column {
        spacing: Look.space.xl

        Row {
            spacing: Look.space.xl
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "no_account"
                }
                StateCard {
                    status: "no_account"
                }
            }
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "off"
                }
                StateCard {
                    status: "off"
                }
            }
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "connecting"
                }
                StateCard {
                    status: "connecting"
                }
            }
        }
        Row {
            spacing: Look.space.xl
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "offline · network"
                }
                StateCard {
                    status: "offline"
                    error: "network"
                }
            }
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "error · proxy_auth"
                }
                StateCard {
                    status: "error"
                    error: "proxy_auth"
                }
            }
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "empty list"
                }
                StateCard {
                    status: "empty"
                }
            }
        }
        Row {
            spacing: Look.space.xl
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "hidden while sharing · narrow"
                }
                Surface {
                    id: n
                    width: MusicLook.drawer.w
                    height: 640
                    radius: Look.radiusLarge
                    level: Look.barLevel
                    floating: true
                    MusicApp {
                        anchors.fill: parent
                        backdrop: n.color
                    }
                }
            }
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "hidden while sharing · wide"
                }
                Surface {
                    id: w
                    width: 900
                    height: 640
                    radius: Look.radiusLarge
                    floating: true
                    MusicApp {
                        anchors.fill: parent
                        backdrop: w.color
                    }
                }
            }
        }
    }
}
