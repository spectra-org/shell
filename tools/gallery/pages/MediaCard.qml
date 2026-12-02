import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"

// The media card alone (widget size).
Page {
    FakePlayer {
        id: spotify
    }

    Column {
        spacing: Look.space.xl
        MediaCard {
            width: 360
            player: spotify
            coverSize: Look.mediaCoverWidget
        }
    }
}
