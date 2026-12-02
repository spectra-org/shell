pragma Singleton

import Quickshell
import QtQuick
import ".."

// The history looks' sizes, on Look's scale.
Singleton {
    // History looks: the corners of a card or row inside the panel (one step inside
    // its radiusLarge), a compact row's picture (timeline: radiusSmall square;
    // filters: round), the app or site icon (HistoryAppIcon's default), a count pill.
    readonly property int itemRadius: Look.radiusInside(Look.radiusLarge)
    readonly property int avatar: Look.control.sm
    readonly property int groupIcon: Look.icon.md
    readonly property int countHeight: Look.icon.md
    // "cards" look: one card per app (radiusNormal on a raised surface), its app
    // icon, a one-line entry, an opened entry's picture, the empty state's glyph disc.
    readonly property int cardRadius: Look.radiusNormal
    readonly property int cardIcon: Look.control.sm
    readonly property int lineHeight: Look.control.sm
    readonly property int openAvatar: Look.control.sm
    readonly property int emptyDisc: 72
    // "stacks" look: every card of a stack, closed or fanned out (radiusLarge), the
    // app glyph in its header, the sender picture, a large picture (screenshot,
    // photo), the slivers of the cards behind (heights and side insets), the media
    // card's cover.
    readonly property int stackRadius: Look.radiusLarge
    readonly property int stackIcon: Look.icon.md
    readonly property int picture: Look.control.md
    readonly property int imageHeight: 200
    readonly property int sliver: 10
    readonly property int sliverBack: 8
    readonly property int sliverInset: Look.space.md
    readonly property int sliverInsetBack: Look.space.xl
    readonly property int mediaCover: 64
    // "caelestia" look: the dark well (radiusLarge) and its inset, one group per app
    // (radiusNormal), its 40 px picture with the app badge, a line per notification,
    // the floating clear-all button, the empty state's big glyph.
    readonly property int wellInset: Look.space.sm
    readonly property int groupRadius: Look.radiusNormal
    readonly property int badge: Look.icon.md
    readonly property int groupLine: 22
    readonly property int fab: Look.control.lg + Look.space.xs
    readonly property int bigGlyph: 120
}
