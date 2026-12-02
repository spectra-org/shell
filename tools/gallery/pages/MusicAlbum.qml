import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/music"

// Album pages with discs: a two-disc album with subtitles as headers (a
// header per disc, numbers restart) and compact ("1-01" numbers, a
// divider), then a single-disc album, unchanged.
Page {
    Component.onCompleted: FakeMusic.use({})

    Row {
        spacing: Look.space.xl

        Repeater {
            model: [
                {
                    label: "DS1 · disc headers (default)",
                    id: "al-2d",
                    discs: "headers"
                },
                {
                    label: "DS2 · compact numbers",
                    id: "al-2d",
                    discs: "compact"
                },
                {
                    label: "One disc · unchanged",
                    id: "al-1",
                    discs: "headers"
                }
            ]

            Column {
                id: col

                required property var modelData

                spacing: Look.space.sm

                Label {
                    role: "label"
                    text: col.modelData.label
                }
                Rectangle {
                    width: 620
                    height: 860
                    radius: Look.radiusLarge
                    color: Look.surfaceColor("normal")

                    MusicDetailPage {
                        anchors.fill: parent
                        anchors.margins: Look.padding
                        kind: "album"
                        itemId: col.modelData.id
                        crumb: "Albums · Newest"
                        app: QtObject {
                            property var layout: FakeMusic.layout({
                                discs: col.modelData.discs
                            })
                        }
                    }
                }
            }
        }
    }
}
