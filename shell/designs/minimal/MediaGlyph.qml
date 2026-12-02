import QtQuick
import "../../modules/media"
import "blocks"

// The glyph of a player's app: Spectra's own headphones, a browser's
// globe, a video player's film, else a note.
//   player: MprisPlayer or null
Icon {
    property var player: null

    readonly property string kind: Media.kindOf(player)

    name: kind === "own" ? "headphones" : kind === "browser" ? "language" : kind === "video" ? "movie" : "music_note"
}
