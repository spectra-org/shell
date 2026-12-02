import QtQuick
import "../../modules/media"
import "blocks"
import "media"

// Media widget, the card: the media card on a floating
// surface, steady (always the own player's height with its extras and
// the switcher; with another player the rest stays empty), with the
// player switcher ([media.widget] switcher). Set `width`; the height
// follows. MediaWidget is the window around it (WidgetDockBody docks it).
//   player:     the active MprisPlayer or null (default: live)
//   players:    all players (default: live)
//   streams:    the player's PipeWire streams, for the volume (default:
//               Media.streamsOf(player); the gallery passes fakes)
//   switcher:   the switcher look (default: [media.widget] switcher)
//   look:       the card's look (default: [media.widget] look)
//   spokenBar:  a book's seek bar (default: [media.widget] spoken_bar)
//   screenName: where the pill switcher's list opens (Media.listOn)
//   listOpen:   that list is open (default: Media.listOn is screenName)
//   dpr:        device pixel ratio, for the cover's decode size
Surface {
    id: box

    property var player: Media.active
    property var players: Media.players
    property var streams: Media.streamsOf(player)
    property string switcher: Media.switcher
    property string look: Media.look
    property string spokenBar: Media.info.widget?.spoken_bar ?? "chapter"
    property string screenName: ""
    property bool listOpen: screenName !== "" && Media.listOn === screenName
    property real dpr: 1

    height: card.implicitHeight + 2 * Look.padding
    radius: Look.radiusLarge
    floating: true

    // "cover": the art blurred behind the top.
    MediaBleed {
        anchors.fill: parent
        active: box.look === "cover"
        radius: box.radius
        source: box.player?.trackArtUrl ?? ""
    }

    // Only with show_idle when nothing plays (otherwise the widget is hidden).
    MediaCard {
        id: card
        x: Look.padding
        y: Look.padding
        width: parent.width - 2 * Look.padding
        player: box.player
        players: box.players
        streams: box.streams
        switcher: box.switcher
        look: box.look
        spokenBar: box.spokenBar
        steady: true
        listKey: box.screenName
        listOpen: box.listOpen
        coverSize: Look.mediaCoverWidget
        dpr: box.dpr
    }
}
