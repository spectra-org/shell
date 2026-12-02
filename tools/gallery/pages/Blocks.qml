import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"

// Every block, in every size and kind, on a panel surface and on a card.
Page {
    component Heading: Label {
        role: "label"
        color: Theme.onSurfaceVariant
    }

    Row {
        spacing: Look.space.xl

        Surface {
            width: 720
            height: left.implicitHeight + 2 * Look.padding
            radius: Look.radiusLarge
            floating: true

            Column {
                id: left
                x: Look.padding
                y: Look.padding
                width: parent.width - 2 * Look.padding
                spacing: Look.spacing

                Heading {
                    text: "Button sm / md / lg, filled and tonal"
                }
                Row {
                    spacing: Look.space.sm
                    Button {
                        size: "sm"
                        text: "Reply"
                    }
                    Button {
                        size: "md"
                        text: "Reply"
                    }
                    Button {
                        size: "lg"
                        text: "Reply"
                    }
                    Button {
                        size: "sm"
                        kind: "tonal"
                        text: "Mark read"
                    }
                    Button {
                        size: "md"
                        kind: "tonal"
                        text: "Mark read"
                    }
                    Button {
                        size: "lg"
                        kind: "tonal"
                        text: "Mark read"
                    }
                }
                Row {
                    spacing: Look.space.sm
                    Button {
                        size: "md"
                        icon: "send"
                        text: "Send"
                    }
                    Button {
                        size: "md"
                        kind: "tonal"
                        icon: "delete"
                        text: "Clear all"
                    }
                    Button {
                        size: "md"
                        enabled: false
                        text: "Disabled"
                    }
                }

                Heading {
                    text: "IconButton sm / md / lg: filled, tonal, plain, wide"
                }
                Row {
                    spacing: Look.space.sm
                    IconButton {
                        size: "sm"
                        kind: "filled"
                        icon: "arrow_forward"
                    }
                    IconButton {
                        size: "md"
                        kind: "filled"
                        icon: "arrow_forward"
                    }
                    IconButton {
                        size: "lg"
                        kind: "filled"
                        icon: "arrow_forward"
                    }
                    IconButton {
                        size: "sm"
                        icon: "skip_previous"
                    }
                    IconButton {
                        size: "md"
                        icon: "skip_previous"
                    }
                    IconButton {
                        size: "lg"
                        icon: "skip_previous"
                    }
                    IconButton {
                        size: "sm"
                        kind: "plain"
                        icon: "close"
                    }
                    IconButton {
                        size: "md"
                        kind: "plain"
                        icon: "close"
                    }
                    IconButton {
                        size: "lg"
                        kind: "plain"
                        icon: "close"
                    }
                }
                Row {
                    spacing: Look.space.sm
                    IconButton {
                        icon: "skip_previous"
                    }
                    IconButton {
                        kind: "filled"
                        wide: true
                        icon: "pause"
                        iconFilled: true
                    }
                    IconButton {
                        icon: "skip_next"
                    }
                    Item {
                        width: Look.space.xl
                        height: 1
                    }
                    Button {
                        size: "md"
                        text: "Same height"
                    }
                    IconButton {
                        size: "md"
                        icon: "more_horiz"
                    }
                }

                Heading {
                    text: "Field (control.lg): idle, typed, focused, error"
                }
                Field {
                    width: parent.width
                    icon: "search"
                    placeholder: "Search apps"
                }
                Field {
                    width: parent.width
                    icon: "search"
                    text: "firefox"
                    submitIcon: "arrow_forward"
                }
                FieldFrame {
                    width: parent.width
                    icon: "search"
                    focused: true
                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        role: "input"
                        text: "focused ring"
                    }
                }
                Field {
                    width: parent.width
                    icon: "lock"
                    password: true
                    text: "hunter22"
                    error: true
                }

                Heading {
                    text: "Chip (control.sm): tonal, outline, accent, icon, icon only"
                }
                Row {
                    spacing: Look.space.sm
                    Chip {
                        text: "DP-1"
                    }
                    Chip {
                        text: "All monitors"
                        kind: "outline"
                    }
                    Chip {
                        text: "Accent"
                        kind: "accent"
                    }
                    Chip {
                        icon: "partly_cloudy_day"
                        text: "12°"
                    }
                    Chip {
                        icon: "screen_share"
                    }
                    Chip {
                        icon: "bolt"
                        kind: "accent"
                    }
                }

                Heading {
                    text: "ListRow (control.lg): plain, selected"
                }
                Column {
                    width: parent.width
                    ListRow {
                        width: parent.width
                        Label {
                            x: Look.space.md
                            anchors.verticalCenter: parent.verticalCenter
                            role: "bodyStrong"
                            text: "Firefox"
                            color: parent.fg
                        }
                    }
                    ListRow {
                        width: parent.width
                        selected: true
                        Label {
                            x: Look.space.md
                            anchors.verticalCenter: parent.verticalCenter
                            role: "bodyStrong"
                            text: "Files (selected)"
                            color: parent.fg
                        }
                    }
                }
            }
        }

        Column {
            spacing: Look.space.xl

            Card {
                width: 420
                radius: Look.radiusLarge
                floating: true

                Heading {
                    text: "Label roles"
                }
                Label {
                    role: "caption"
                    text: "caption 11/400"
                }
                Label {
                    role: "label"
                    text: "label 12/500"
                }
                Label {
                    role: "body"
                    text: "body 13/400"
                }
                Label {
                    role: "bodyStrong"
                    text: "bodyStrong 13/500"
                }
                Label {
                    role: "input"
                    text: "input 15/400"
                }
                Label {
                    role: "title"
                    text: "title 15/500"
                }
                Label {
                    role: "headline"
                    text: "headline 17/500"
                }
                Label {
                    role: "display"
                    tabular: true
                    text: "12:34"
                }
            }

            Card {
                width: 420
                radius: Look.radiusLarge
                floating: true

                Heading {
                    text: "Slider, Ring, Pill, Icon sizes"
                }
                Row {
                    spacing: Look.space.lg
                    Slider {
                        height: 180
                        thickness: Look.osdTrack
                        value: 0.55
                        icon: "volume_up"
                    }
                    Slider {
                        height: 180
                        thickness: Look.osdTrack
                        value: 0.3
                        icon: "mic"
                        accent: Theme.tertiary
                    }
                    Ring {
                        anchors.verticalCenter: parent.verticalCenter
                        value: 0.42
                        size: 96
                        Label {
                            anchors.centerIn: parent
                            role: "title"
                            tabular: true
                            text: "42%"
                        }
                    }
                    Pill {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Look.space.sm
                        Icon {
                            name: "home"
                            size: Look.icon.sm
                        }
                        Icon {
                            name: "terminal"
                            size: Look.icon.sm
                        }
                        Icon {
                            name: "public"
                            size: Look.icon.sm
                        }
                    }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Look.space.sm
                        Icon {
                            name: "star"
                            size: Look.icon.sm
                        }
                        Icon {
                            name: "star"
                            size: Look.icon.md
                        }
                        Icon {
                            name: "star"
                            size: Look.icon.lg
                        }
                        Icon {
                            name: "star"
                            size: Look.icon.xl
                            filled: true
                        }
                    }
                }
                Slider {
                    width: 380
                    orientation: Qt.Horizontal
                    thickness: Look.mediaTrack
                    value: 0.35
                }
            }
        }
    }
}
