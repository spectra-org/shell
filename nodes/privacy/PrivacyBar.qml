import QtQuick
import Spectra.Contracts
import Spectra.Design
import Spectra.Design.Minimal

// The bar's `privacy` entry (049 PC2), from privacy@1: one quiet pill like
// the workspaces with a glyph each for the share, the microphone and the
// camera. A dot means an app has it open (peach; the share's red, yellow
// while something is shown, 130 PB1); a red mic_off means blocked. `show`
// "used": a glyph only while in use (the mic also while blocked); "always":
// dim glyphs when idle. Empty (no layout space) when nothing shows.
// Hover: the share glyph opens the share card, the others the privacy card.
// A left click on the mic flips the block, on the share pins the share
// card; any other click pins the privacy card.
//   cfg:     [bar.privacy] (show)
//   popouts: the bar's popout state (null: no cards)
//   host:    the bar: the share glyph shows here when shareAt is "privacy"
//   fakes:   {contract: scenario} instead of the live state (gallery)
Item {
    id: root

    required property var cfg
    property var popouts: null
    property var host: null
    property var fakes: null

    readonly property var st: privacy.state
    readonly property bool share: host?.shareAt === "privacy"
    readonly property bool always: (cfg?.show ?? "used") === "always"
    readonly property bool micBlocked: st.micBlocked
    readonly property bool micUsed: st.micApps.length > 0
    readonly property bool cameraUsed: st.cameraApps.length > 0
    // From the statuses, not the glyphs' `visible`: that reads false while
    // the bar hides this (empty) entry, so a glyph would never come back.
    readonly property bool micShown: always || micBlocked || micUsed
    readonly property bool cameraShown: always || cameraUsed
    readonly property bool empty: !share && !micShown && !cameraShown
    readonly property alias micGlyph: mic
    readonly property alias cameraGlyph: camera

    // Which card the pointer asks for: "sharing", "privacy" or "".
    readonly property string target: shareGlyph.hovered ? "sharing" : (mic.hovered || camera.hovered) ? "privacy" : ""
    property string _last: ""

    implicitWidth: pill.implicitWidth
    implicitHeight: pill.implicitHeight

    Privacy {
        id: privacy
        fake: root.fakes?.["privacy@1"] ?? ""
    }

    function centre(item: Item): real {
        return item.mapToItem(null, 0, item.height / 2).y;
    }
    function pinShare(d: var): void {
        if (root.popouts !== null)
            root.popouts.pin("sharing", "sharing", d, root.centre(shareGlyph));
    }
    function pinCard(): void {
        if (root.popouts !== null)
            root.popouts.pin("privacy", "privacy", {
                share: root.share
            }, root.centre(root));
    }

    onTargetChanged: {
        if (popouts === null)
            return;
        if (_last !== "")
            popouts.unhover(_last);
        _last = target;
        if (target === "sharing")
            popouts.hover("sharing", "sharing", null, centre(shareGlyph));
        else if (target === "privacy")
            popouts.hover("privacy", "privacy", {
                share: root.share
            }, centre(root));
    }

    Connections {
        target: root.popouts
        function onKeyOpen(kind: string) {
            if (kind === "sharing" && root.share && root.visible)
                root.pinShare({
                    keys: true
                });
        }
    }

    Pill {
        id: pill
        anchors.horizontalCenter: parent.horizontalCenter
        padding: Look.barWsGap
        spacing: Look.barWsGap

        PrivacyGlyph {
            id: shareGlyph
            visible: root.share
            glyph: "screen_share"
            color: Theme.error
            dot: root.st.shown ? Theme.yellow : Theme.error
            ring: pill.color
            pulse: root.fakes === null
            Accessible.name: root.st.shown ? "Sharing the screen, something is shown" : "Sharing the screen"
            onClicked: root.pinShare(null)
        }
        PrivacyGlyph {
            id: mic
            visible: root.micShown
            glyph: root.micBlocked ? "mic_off" : "mic"
            color: root.micBlocked ? Theme.error : root.micUsed ? Theme.onSurface : Theme.outline
            dot: root.micUsed ? Theme.peach : "transparent"
            ring: pill.color
            Accessible.name: "Microphone" + (root.micBlocked ? ", blocked" : "") + (root.micUsed ? ", in use" : "")
            onClicked: button => {
                if (button === Qt.LeftButton)
                    privacy.setMicBlocked(!root.micBlocked);
                else
                    root.pinCard();
            }
        }
        PrivacyGlyph {
            id: camera
            visible: root.cameraShown
            glyph: "videocam"
            color: root.cameraUsed ? Theme.onSurface : Theme.outline
            dot: root.cameraUsed ? Theme.peach : "transparent"
            ring: pill.color
            Accessible.name: "Camera" + (root.cameraUsed ? ", in use" : "")
            onClicked: root.pinCard()
        }
    }
}
