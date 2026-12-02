import QtQuick
import "../../../core"
import "../../../modules/media"
import "../../../modules/music"
import ".."
import "../blocks"

// The media card's seek bar: drag or click to seek when the player allows it;
// without a length (a browser page that sets no media session position) the
// track stays empty, without times (the elapsed time when the position is
// known). A book: the current chapter (`chapterSeek`: its elapsed and what
// is left of it), else the whole book with its chapters as ticks
// (`spokenBar` "book", "auto"), plain ("plain") or the current chapter's
// span marked ("marked"). Times under the bar, or beside it (`inline`: one
// row less). Set `width`.
//   player, ownSpoken, spokenBar, chapterSeek
//   dragSeek: press/drag shows the target, the release seeks if the same
//             player is still active; false: a click seeks
//   inline:   times beside the bar
//   cancelDrag()
Item {
    id: root

    property var player: null
    property bool ownSpoken: false
    property string spokenBar: "chapter"
    property bool chapterSeek: false
    property bool dragSeek: false
    property bool inline: false

    // Position and length from Media (kept and re-read for players that lose them,
    // PlayerClock).
    readonly property real pos: Media.positionOf(player)
    readonly property real len: Media.lengthOf(player)
    readonly property bool progress: !!player && pos >= 0 && len > 0
    readonly property bool elapsedOnly: !progress && !!player && pos > 0
    // The span the bar covers: the chapter, else everything.
    readonly property real base: chapterSeek ? Music.spoken.chapterStart : 0
    readonly property real span: chapterSeek ? Music.spoken.chapterLength : len
    readonly property bool book: ownSpoken && progress && Music.spoken.book && !chapterSeek
    property real dragFrac: -1
    readonly property real frac: dragFrac >= 0 ? dragFrac : progress && span > 0 ? Math.max(0, Math.min(1, (pos - base) / span)) : 0
    readonly property string leftText: progress && ownSpoken ? Music.fmt(frac * span) : progress ? fmt(frac * len) : elapsedOnly ? fmt(pos) : ""
    readonly property string rightText: progress && ownSpoken ? "−" + Music.fmt(span * (1 - frac)) : progress ? fmt(len) : ""
    readonly property real timeWidth: inline ? Math.max(left.implicitWidth, right.implicitWidth, Look.control.sm) : 0

    function fmt(sec) {
        const s = Math.floor(isFinite(sec) && sec > 0 ? sec : 0);
        const m = Math.floor(s / 60);
        const r = s % 60;
        return m + ":" + (r < 10 ? "0" : "") + r;
    }
    function cancelDrag() {
        dragFrac = -1;
        seek.dragPlayer = null;
    }
    // A fraction of the bar as one of the whole length (Media.seekTo's).
    function seekTo(f) {
        Media.seekTo(root.len > 0 ? (root.base + f * root.span) / root.len : f);
    }

    implicitHeight: inline ? Look.mediaSeekHeight : Look.mediaSeekHeight + Look.space.xs + left.implicitHeight

    Item {
        id: bar
        x: root.inline ? root.timeWidth + Look.space.sm : 0
        width: parent.width - 2 * x
        height: Look.mediaSeekHeight

        // "marked": the current chapter's span behind the track.
        Rectangle {
            readonly property var ch: Music.spoken.chapter
            visible: root.book && root.spokenBar === "marked" && ch !== null
            x: ch ? Math.round(parent.width * ch.start / root.len) : 0
            width: ch ? Math.max(Look.space.sm, Math.round(parent.width * (ch.end - ch.start) / root.len)) : 0
            anchors.verticalCenter: parent.verticalCenter
            height: Look.mediaTrack + 2 * Look.space.xs
            radius: height / 2
            color: Theme.primaryContainer
        }
        Slider {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            orientation: Qt.Horizontal
            thickness: Look.mediaTrack
            accent: root.player?.canSeek && root.progress ? Theme.primary : Theme.outline
            value: root.frac
        }
        MediaChapterTicks {
            anchors.fill: parent
            length: root.book && (root.spokenBar === "book" || root.spokenBar === "auto") ? root.len : 0
        }
        MouseArea {
            id: seek
            anchors.fill: parent
            enabled: (root.player?.canSeek ?? false) && root.progress
            cursorShape: Qt.PointingHandCursor

            property var dragPlayer: null

            function fracAt(x) {
                return Math.max(0, Math.min(1, x / width));
            }

            onPressed: mouse => {
                if (!root.dragSeek)
                    return;
                dragPlayer = root.player;
                root.dragFrac = fracAt(mouse.x);
            }
            onPositionChanged: mouse => {
                if (root.dragSeek && pressed)
                    root.dragFrac = fracAt(mouse.x);
            }
            onReleased: {
                if (!root.dragSeek)
                    return;
                if (root.dragFrac >= 0 && dragPlayer !== null && dragPlayer === Media.active)
                    root.seekTo(root.dragFrac);
                root.cancelDrag();
            }
            onCanceled: root.cancelDrag()
            onClicked: mouse => {
                if (!root.dragSeek)
                    root.seekTo(fracAt(mouse.x));
            }
        }
    }

    Label {
        id: left
        x: 0
        y: root.inline ? (Look.mediaSeekHeight - height) / 2 : Look.mediaSeekHeight + Look.space.xs
        role: "caption"
        tabular: true
        color: Theme.onSurfaceVariant
        text: root.leftText
    }
    Label {
        id: right
        anchors.right: parent.right
        y: left.y
        role: "caption"
        tabular: true
        color: Theme.onSurfaceVariant
        text: root.rightText
    }
}
