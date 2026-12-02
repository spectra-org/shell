import QtQuick
import "../shell/core"
import "../shell/modules/music"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/music"

// The library store: the quiet "Syncing library…" chip while a sync
// runs (narrow), and keyboard selection on a shelf tile at the top edge of
// a clipping row (it stays inside the cover: a tint, an inner ring and the
// play button; nothing is cut off).
Page {
    Component.onCompleted: {
        FakeMusic.use({
            library: {
                status: "syncing",
                synced_at: FakeMusic.clock - 3600000,
                albums: 412,
                artists: 120,
                tracks: 5230
            }
        });
        Music.keyNav = true;
    }

    Row {
        spacing: Look.space.xl

        Column {
            spacing: Look.space.sm
            Label {
                role: "label"
                text: "Home · syncing"
            }
            Surface {
                id: d
                width: MusicLook.drawer.w
                height: MusicLook.drawer.h
                radius: Look.radiusLarge
                level: Look.barLevel
                floating: true
                MusicApp {
                    anchors.fill: parent
                    backdrop: d.color
                }
            }
        }
        Column {
            spacing: Look.space.sm
            Label {
                role: "label"
                text: "Keyboard selection · first tile, clipped row"
            }
            Surface {
                width: 560
                height: MusicLook.shelfCover.m + 2 * Look.space.lg + 60
                radius: Look.radiusLarge
                floating: true
                Item {
                    x: Look.space.lg
                    y: Look.space.lg
                    width: parent.width - 2 * Look.space.lg
                    height: parent.height - 2 * Look.space.lg
                    clip: true
                    Row {
                        spacing: Look.space.md
                        Repeater {
                            model: FakeMusic.albums.slice(0, 4)
                            MusicTile {
                                required property var modelData
                                required property int index
                                item: modelData
                                selected: index === 0
                            }
                        }
                    }
                }
            }
            Label {
                role: "label"
                text: "Keyboard selection · not keyboard (after a mouse move)"
            }
            Surface {
                width: 560
                height: MusicLook.shelfCover.m + 2 * Look.space.lg + 60
                radius: Look.radiusLarge
                floating: true
                Row {
                    x: Look.space.lg
                    y: Look.space.lg
                    spacing: Look.space.md
                    Repeater {
                        model: FakeMusic.albums.slice(0, 4)
                        MusicTile {
                            required property var modelData
                            required property int index
                            item: modelData
                            // keyNav is page-wide here: shown as not selected.
                            selected: false
                        }
                    }
                }
            }
        }
    }
}
