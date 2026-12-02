import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/music"

// The music library wide (`place = "float"`): rail, the Albums
// grid (newest), now playing and up next in the right column; under
// it an album page with the track menu open, at a smaller wide size.
Page {
    Component.onCompleted: FakeMusic.use({})

    Column {
        spacing: Look.space.xl

        Label {
            role: "label"
            text: "MU2 · Albums (1408 × 832: 80 % of 1760 × 1040)"
        }
        Surface {
            id: big
            width: 1408
            height: 832
            radius: Look.radiusLarge
            floating: true
            MusicApp {
                anchors.fill: parent
                backdrop: big.color
                router.stack: [
                    {
                        view: "albums",
                        sort: "newest"
                    }
                ]
            }
        }

        Label {
            role: "label"
            text: "MU2 · album page, track menu (1000 × 700)"
        }
        Surface {
            id: small
            width: 1000
            height: 700
            radius: Look.radiusLarge
            floating: true
            MusicApp {
                id: detail
                anchors.fill: parent
                backdrop: small.color
                router.stack: [
                    {
                        view: "albums",
                        sort: "newest"
                    },
                    {
                        view: "album",
                        id: "al-1",
                        name: "Glass Harbour",
                        crumb: "Albums · Newest"
                    }
                ]
                menuTrack: FakeMusic.glassTracks[4]
                menuAt: Qt.point(560, 520)
            }
        }
    }
}
