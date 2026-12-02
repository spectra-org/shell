pragma ComponentBehavior: Bound

import QtQuick
import "../../core"
import "../../modules/media"
import "../../modules/music"
import "blocks"
import "media"
import "music" as MusicUi

// The inside of the media widget (and the lock and history cards), built
// from the pieces in media/: the player switcher, the look's top ("cover"
// big cover, "app" like the music app's now playing, "lyrics" the lyric
// lines first; "classic" cover beside title, artist and player, for the
// notification stacks), the seek bar, controls with the player's volume at
// the row's end, up next.
// Track title and art are shown only, never sent anywhere.
//   player:    MprisPlayer or null ("Nothing playing")
//   players:   all players, for the switcher (default: live)
//   streams:   the player's PipeWire stream nodes, for the volume
//              (default: Media.streamsOf(player))
//   look:      "cover" | "app" | "lyrics" | "classic" (default classic; the
//              widget passes [media.widget] look)
//   switcher:  "header" (the player as the header, a list) | "tabs" |
//              "bubbles" (on the cover; with "classic" none) | "chips" |
//              "dots" (dots under the card, the wheel over it) | "below"
//              (the others as mini rows) | "pill" (the player line a pill
//              opening the list) | "none" (default: [media.widget] switcher)
//   steady:    every part keeps its place whether the shown player has it
//              or not: the height is always the own player's with
//              its extras (when the music module is on) and the switcher's,
//              so nothing moves when the shown player changes (the widget)
//   listKey:   where the player list opens (Media.listOn: a screen)
//   listOpen:  the list is open (default: Media.listOn is listKey)
//   coverSize: the classic cover's edge
//   dpr:       device pixel ratio, for the cover's decode size
//   showAlbum: album after the artist (classic)
//   coverRadius: the classic cover's corners
//   dragSeek:  press/drag shows the target, the release seeks;
//              false: a click seeks (widget)
//   cancelDrag(): drop a drag in progress without seeking
//   ownExtras: when the player is Spectra's own: the star, library
//              (and shuffle with [media.widget] shuffle), up next
// A book or a podcast episode in the own player: no star; a book's seek
// covers the current chapter, the book's progress in the strip band
// ([media.widget] spoken_bar: or the whole book, with ticks, plain or the
// chapter marked); skip back and forward (the kind's seconds) take previous
// and next; a book's line under the controls names the chapter.
Item {
    id: root

    property var player: null
    property var players: Media.players
    property var streams: Media.streamsOf(player)
    property string look: "classic"
    property string switcher: Media.switcher
    property bool steady: false
    property string listKey: ""
    property bool listOpen: listKey !== "" && Media.listOn === listKey
    property int coverSize: Look.mediaCoverWidget
    property real dpr: 1
    property bool showAlbum: false
    property bool dragSeek: false
    property real coverRadius: Look.radiusInside(Look.radiusLarge)
    property bool ownExtras: true

    readonly property bool classic: !["cover", "app", "lyrics"].includes(look)
    // Spectra's own player: its extras come from the Music module.
    readonly property bool own: ownExtras && Music.enabled && Music.player !== null && Media.isOwn(player)
    readonly property bool ownStarred: Music.isStarred(Music.track)
    readonly property var ownNext: Music.upNext[0] ?? null
    readonly property bool ownSpoken: own && Music.spoken.active
    // [media.widget] spoken_bar: a book's seek bar; `chapterSeek`: it
    // covers the current chapter (the book's line goes in the strip band).
    property string spokenBar: Media.info.widget?.spoken_bar ?? "chapter"
    readonly property bool chapterSeek: ownSpoken && Music.spoken.book && Music.spoken.chapter !== null && (spokenBar === "chapter" || spokenBar === "auto" && Music.spoken.chapters.length > 20)
    // The current synced lyric line of the own player (`[media.widget]
    // lyrics`); "" otherwise (also while hidden).
    readonly property string lyricLine: own && !Music.spoken.active && Media.info.widget?.lyrics !== false && MusicLyrics.synced && !Music.hidden && Media.info.hidden !== true ? MusicLyrics.line : ""
    // Steady: room for the own player's extras whenever it can exist.
    readonly property bool keepExtras: steady && ownExtras && Music.enabled
    // Another player while steady: one skeleton for every player, so
    // nothing shifts; the kept extras' places show the player's own facts
    // instead (the strip: the album, else a quiet line; the up-next place:
    // where it plays, a click raises it).
    readonly property bool otherExtras: keepExtras && !own && player !== null
    // [media.widget] shuffle (off by default): the own player's shuffle
    // button before previous.
    readonly property bool shuffleButton: Media.info.widget?.shuffle === true
    readonly property string playerName: Media.labelOf(player, players)
    // "Firefox · youtube.com": the name, and the site unless the name has it.
    readonly property string sourceLine: Media.siteOf(player) !== "" && !playerName.includes(Media.siteOf(player)) ? playerName + " · " + Media.siteOf(player) : playerName
    readonly property string subtitle: [player?.trackArtist ?? "", showAlbum ? (player?.trackAlbum ?? "") : ""].filter(p => p !== "").join(" · ")
    // The list of players (the pill's, the header's; bubbles have their own).
    readonly property bool listSwitch: switcher === "pill" || switcher === "header"

    function openLibrary() {
        Music.openPanel(Music.focusedScreen());
    }
    function cancelDrag() {
        seek.cancelDrag();
    }
    function toggleList() {
        if (listOpen)
            Media.closeList();
        else if (listKey !== "")
            Media.openList(listKey);
    }

    implicitHeight: content.implicitHeight

    // "dots": the wheel over the card steps through the players.
    WheelHandler {
        enabled: root.switcher === "dots" && root.players.length > 1
        property real acc: 0
        onWheel: e => {
            acc += e.angleDelta.y;
            while (Math.abs(acc) >= 120) {
                const dir = acc > 0 ? -1 : 1;
                acc -= -dir * 120;
                Media.step(dir, root.players, root.player);
            }
        }
    }

    // A click on the card outside the open list closes it.
    MouseArea {
        anchors.fill: parent
        z: 1
        visible: root.listOpen
        onClicked: Media.closeList()
    }

    Column {
        id: content
        width: parent.width
        spacing: Look.spacing

        MediaChips {
            width: parent.width
            visible: root.switcher === "chips"
            players: root.players
            player: root.player
        }
        MediaTabs {
            width: parent.width
            visible: root.switcher === "tabs" && players.length > 0
            players: root.players
            player: root.player
        }
        MediaHeaderLine {
            id: headerLine
            width: parent.width
            visible: root.switcher === "header" && (root.player !== null || root.steady)
            players: root.players
            player: root.player
            open: root.listOpen
            onToggled: root.toggleList()
        }

        // The classic top: cover beside title, artist, player line.
        Item {
            id: header
            width: parent.width
            visible: root.classic && (root.player !== null || root.steady)
            height: root.coverSize

            Row {
                anchors.fill: parent
                visible: root.player !== null
                spacing: Look.spacing

                MediaArt {
                    width: root.coverSize
                    height: root.coverSize
                    radius: root.coverRadius
                    player: root.player
                    ownSpoken: root.ownSpoken
                    dpr: root.dpr
                }
                MediaTitles {
                    id: texts
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - root.coverSize - parent.spacing
                    card: root
                    titleRole: "title"
                    album: root.showAlbum
                }
            }
        }

        // The other looks' top.
        Loader {
            id: top
            width: parent.width
            visible: !root.classic && (root.player !== null || root.steady)
            opacity: root.player !== null ? 1 : 0
            sourceComponent: root.look === "app" ? appTop : root.look === "lyrics" ? lyricsTop : root.classic ? null : coverTop
        }

        Label {
            id: nothing
            width: parent.width
            visible: root.player === null && !root.steady
            role: "body"
            color: Theme.onSurfaceVariant
            text: "Nothing playing"
        }

        MediaSeekBar {
            id: seek
            objectName: "mediaSeek"
            width: parent.width
            visible: root.steady || root.player !== null
            opacity: root.player !== null ? 1 : 0
            player: root.player
            ownSpoken: root.ownSpoken
            spokenBar: root.spokenBar
            chapterSeek: root.chapterSeek
            dragSeek: root.dragSeek
            inline: !root.classic
        }

        // Media controls, then at the row's end the player's volume. Steady:
        // shuffle (when configured) and library keep their slots for every
        // player, so previous/play/next never move.
        Item {
            width: parent.width
            height: root.classic ? Look.control.md : Look.mediaPlayHeight
            visible: root.player !== null || root.steady

            Row {
                id: controls
                objectName: "mediaControls"
                anchors.verticalCenter: parent.verticalCenter
                visible: root.player !== null
                spacing: Look.space.xs

                IconButton {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.shuffleButton && (root.own || root.keepExtras)
                    opacity: root.own ? 1 : 0
                    enabled: root.own
                    size: "sm"
                    kind: "plain"
                    icon: "shuffle"
                    iconFilled: Music.shuffle
                    contentColor: Music.shuffle ? Theme.primary : Theme.onSurfaceVariant
                    accessibleName: Music.shuffle ? "Shuffle off" : "Shuffle"
                    onClicked: Music.setShuffle(!Music.shuffle)
                }
                MusicUi.MusicSkipButton {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.ownSpoken
                    seconds: Music.spoken.skips[0]
                    onClicked: Music.skipBack()
                }
                IconButton {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !root.ownSpoken
                    kind: root.classic ? "tonal" : "plain"
                    icon: "skip_previous"
                    accessibleName: "Previous"
                    enabled: root.player?.canGoPrevious ?? false
                    onClicked: Media.previous()
                }
                IconButton {
                    anchors.verticalCenter: parent.verticalCenter
                    wide: true
                    kind: "filled"
                    width: root.classic ? implicitWidth : Look.mediaPlayWidth
                    height: root.classic ? implicitHeight : Look.mediaPlayHeight
                    radius: root.classic ? Look.radiusFull : Look.radiusNormal
                    iconSize: root.classic ? Look.icon.lg : Look.icon.xl
                    icon: root.player?.isPlaying ? "pause" : "play_arrow"
                    accessibleName: root.player?.isPlaying ? "Pause" : "Play"
                    enabled: root.player?.canTogglePlaying ?? false
                    onClicked: Media.toggle()
                }
                MusicUi.MusicSkipButton {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.ownSpoken
                    seconds: Music.spoken.skips[1]
                    forward: true
                    onClicked: Music.skipForward()
                }
                IconButton {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !root.ownSpoken
                    kind: root.classic ? "tonal" : "plain"
                    icon: "skip_next"
                    accessibleName: "Next"
                    enabled: root.player?.canGoNext ?? false
                    onClicked: Media.next()
                }
                IconButton {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.own || root.keepExtras
                    opacity: root.own ? 1 : 0
                    enabled: root.own
                    size: "sm"
                    kind: "plain"
                    icon: "library_music"
                    accessibleName: "Open the music library"
                    onClicked: root.openLibrary()
                }
            }

            MediaVolume {
                objectName: "mediaVolume"
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                visible: root.player !== null
                width: Math.max(Look.mediaVolumeMin, Math.min(Look.mediaVolumeMax, parent.width - controls.width - Look.spacing))
                player: root.player
                streams: root.streams
            }
        }

        // Up next (own player) or a book's chapter: a row, or with "header" one
        // line. Steady: its place is kept for every player.
        MediaUpNext {
            id: upNext
            objectName: "mediaUpNext"
            width: parent.width
            visible: root.switcher !== "header" && (keep || (own && (next !== null || chapter)))
            own: root.own
            keep: root.keepExtras
            other: root.otherExtras ? root.player : null
            source: root.sourceLine
            next: root.ownNext
            chapterSeek: root.chapterSeek
            bookInLine: root.look !== "app"
            onOpened: root.openLibrary()
        }
        MediaNextLine {
            id: nextLine
            objectName: "mediaNextLine"
            width: parent.width
            visible: root.switcher === "header" && (keep || (own && (next !== null || chapter)))
            own: root.own
            keep: root.keepExtras
            other: root.otherExtras ? root.player : null
            source: root.sourceLine
            next: root.ownNext
            onOpened: root.openLibrary()
        }

        MediaDots {
            width: parent.width
            visible: root.switcher === "dots"
            players: root.players
            player: root.player
        }
        MediaOthers {
            width: parent.width
            visible: root.switcher === "below"
            players: root.players
            player: root.player
            rows: root.steady ? Look.mediaOtherRows : 0
        }
    }

    Component {
        id: coverTop
        MediaTopCover {
            card: root
        }
    }
    Component {
        id: appTop
        MediaTopApp {
            card: root
        }
    }
    Component {
        id: lyricsTop
        MediaTopLyrics {
            card: root
        }
    }

    // Nothing playing while steady: over the kept places, at the top.
    Label {
        y: root.switcher === "header" ? headerLine.y + headerLine.height + Look.spacing : 0
        width: parent.width
        visible: root.player === null && root.steady
        role: "body"
        color: Theme.onSurfaceVariant
        text: "Nothing playing"
    }

    // The list of players (under the pill, or under the header).
    MediaPlayerList {
        z: 2
        visible: root.listSwitch && root.listOpen && root.player !== null
        x: root.switcher === "header" ? 0 : root.classic ? root.coverSize + Look.spacing : 0
        y: root.switcher === "header" ? headerLine.y + headerLine.height + Look.space.xs : (root.classic ? header.y + texts.y + texts.height : top.y + top.height) + Look.space.xs
        width: root.switcher === "header" ? Math.min(root.width, Look.barPopoutMaxWidth + Look.space.xl) : root.width - x
        maxHeight: Math.max(Look.mediaListRow, root.height - y)
        players: root.players
        player: root.player
    }
}
