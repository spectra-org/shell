import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/platform"
import "../shell/designs/minimal/cloudsync"

// The bar's Nextcloud entry (174 NB1) and its popout, one picture per
// state of the sync (state.nextcloud; the fake service answers with
// folders to match, FakeServices): the entry with show "active" (empty
// when idle), with "always" (NB2's quiet cloud), and the popout open beside
// a bar. "sharing": syncing during a share (no names: "4 folders").
//   (states) syncing, syncing held (the desktop client holds the journal:
//   a warning), conflict, error (a file the server can't deliver,
//   with conflicts), error client (the desktop client holds the journal), signin, paused, idle, sharing, no account
Page {
    id: page

    readonly property var galleryStates: ({
            "syncing": {
                nextcloud: FakeServices.nextcloudPart("syncing")
            },
            "syncing held": {
                nextcloud: Object.assign(FakeServices.nextcloudPart("syncing"), {
                    held: true
                })
            },
            "conflict": {
                nextcloud: FakeServices.nextcloudPart("conflict")
            },
            "error": {
                nextcloud: FakeServices.nextcloudPart("error")
            },
            "error client": {
                nextcloud: Object.assign(FakeServices.nextcloudPart("error"), {
                    error_kind: "other_client"
                })
            },
            "signin": {
                nextcloud: FakeServices.nextcloudPart("signin")
            },
            "paused": {
                nextcloud: FakeServices.nextcloudPart("paused")
            },
            "idle": {
                nextcloud: FakeServices.nextcloudPart("idle")
            },
            "sharing": Object.assign(FakeModes.sharing({}, {}), {
                nextcloud: FakeServices.nextcloudPart("syncing")
            }),
            "no account": {
                nextcloud: FakeServices.nextcloudPart("none")
            }
        })

    component BarStrip: Rectangle {
        id: strip
        property string show: "active"
        property alias entry: e
        width: Look.barWidth + 2 * Look.barMargin
        height: 480
        radius: Look.radiusSmall
        color: Look.barFloating ? Theme.surface : Theme.secondaryContainer
        clip: true

        Surface {
            id: bar
            x: Look.barMargin
            y: Look.barMargin
            width: Look.barWidth
            height: parent.height - 2 * Look.barMargin
            level: Look.barLevel
            radius: Look.barFloating ? Look.radiusFull : 0

            Column {
                y: 140
                width: parent.width
                spacing: Look.barGap

                NextcloudEntry {
                    id: e
                    width: parent.width
                    show: strip.show
                    visible: !empty
                }
                ViewSlot {
                    view: "clock"
                    slot: "bar"
                    width: parent.width
                    cfg: ({
                            format: "hh\nmm"
                        })
                }
            }
        }
    }

    Column {
        spacing: Look.space.sm

        Label {
            role: "caption"
            text: Cells.variant + " · active · always · popout"
        }
        Row {
            id: cell
            spacing: Look.space.lg
            Component.onCompleted: Cells.add(Cells.variant, this)

            BarStrip {
                show: "active"
            }
            BarStrip {
                id: always
                show: "always"
            }
            Rectangle {
                width: Look.barPopoutMaxWidth + Look.space.lg
                height: 480
                radius: Look.radiusSmall
                color: Look.barFloating ? Theme.surface : Theme.secondaryContainer
                clip: true

                BarPopoutBody {
                    anchors.fill: parent
                    shown: true
                    anchorY: 160
                    content: Component {
                        NextcloudCard {}
                    }
                }
            }
        }
    }
}
