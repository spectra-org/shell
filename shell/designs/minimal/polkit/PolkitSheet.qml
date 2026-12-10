import QtQuick
import "../../../core"
import "../../../modules/polkit/flow.js" as Flow
import "../../../modules/sharing"
import "../blocks"
import ".."

// PA1 (172): the sheet of one polkit request. The question and the action
// id, who authenticates (radio rows when several), the field, PAM's line
// under it (FO1: the finger first, the password after), Details, Cancel
// and Authenticate. Esc cancels; Enter submits.
//   flow:            Quickshell's AuthFlow (or a fake with its properties)
//   hidden:          the message and Details hidden (privacy.polkit: a share)
//   detailsOpen:     Details start open
//   fingerLeftS, fingerTriesLeft: the wait until the password opens
//   submitted(text), cancelled(), chose(identity)
Surface {
    id: root

    property var flow: null
    property bool hidden: Daemon.setting("privacy.polkit", Sharing.active) === true
    property bool detailsOpen: false
    property real fingerLeftS: Flow.fingerTimeoutS
    property int fingerTriesLeft: Flow.fingerTries

    signal submitted(string text)
    signal cancelled
    signal chose(var identity)

    // A failed attempt shows until typed in.
    property bool typedSinceFail: false
    readonly property string phase: Flow.phase(flow, typedSinceFail)
    readonly property bool canSubmit: flow?.isResponseRequired === true

    function submit(): void {
        if (root.canSubmit)
            field.take();
    }
    function shake(): void {
        shaker.restart();
    }

    width: PolkitLook.sheetWidth
    height: col.height + 2 * Look.space.xl
    level: "normal"
    radius: Look.radiusLarge
    floating: true
    focus: true

    Keys.onEscapePressed: root.cancelled()

    Connections {
        target: root.flow
        ignoreUnknownSignals: true
        function onAuthenticationFailed() {
            root.typedSinceFail = false;
            field.clear();
            root.shake();
        }
        function onIsResponseRequiredChanged() {
            if (root.flow?.isResponseRequired)
                field.forceActiveFocus();
        }
    }

    transform: Translate {
        id: offset
    }
    SequentialAnimation {
        id: shaker
        NumberAnimation {
            target: offset
            property: "x"
            to: -Look.space.sm
            duration: 50
        }
        NumberAnimation {
            target: offset
            property: "x"
            to: Look.space.sm
            duration: 80
        }
        NumberAnimation {
            target: offset
            property: "x"
            to: -Look.space.xs
            duration: 70
        }
        NumberAnimation {
            target: offset
            property: "x"
            to: 0
            duration: 60
        }
    }

    Column {
        id: col
        x: Look.space.xl
        y: Look.space.xl
        width: root.width - 2 * Look.space.xl
        spacing: Look.space.md

        PolkitHead {
            message: root.flow?.message ?? ""
            actionId: root.flow?.actionId ?? ""
            hidden: root.hidden
        }
        PolkitWho {
            identities: root.flow?.identities ?? []
            selected: root.flow?.selectedIdentity ?? null
            onChose: identity => root.chose(identity)
        }
        PolkitField {
            id: field
            focus: true
            placeholder: Flow.placeholder(root.flow)
            finger: root.phase === "finger"
            error: root.phase === "wrong"
            enabled: root.canSubmit
            visibleText: root.flow?.responseVisible === true
            onAccepted: text => root.submitted(text)
            onTyped: root.typedSinceFail = true
        }
        PolkitSlot {
            readonly property string msg: root.flow?.supplementaryMessage ?? ""
            readonly property bool err: root.flow?.supplementaryIsError === true
            icon: root.phase === "wrong" || err ? "error" : root.phase === "finger" ? "fingerprint" : "info"
            tone: root.phase === "wrong" || err ? "error" : root.phase === "finger" ? "primary" : "info"
            text: root.phase === "wrong" ? "Wrong password. Try again." : msg
            sub: root.phase === "finger" ? Flow.fingerHint(root.fingerLeftS, root.fingerTriesLeft) : ""
        }
        PolkitFacts {
            visible: root.detailsOpen && !root.hidden
            rows: {
                const f = root.flow;
                const id = f?.selectedIdentity;
                const r = [["Action", f?.actionId ?? "", true]];
                if (id)
                    r.push(["As", Flow.displayName(id) + " (" + (id.isGroup ? "gid " : "uid ") + id.id + ")", false]);
                if (f?.isResponseRequired && f.inputPrompt)
                    r.push(["Prompt", f.inputPrompt.trim(), false]);
                if (f?.iconName)
                    r.push(["Icon", f.iconName, true]);
                return r;
            }
        }
        Item {
            width: col.width
            height: Look.control.md

            ButtonBase {
                id: more
                anchors.verticalCenter: parent.verticalCenter
                width: moreRow.width + 2 * Look.space.sm
                height: Look.control.sm
                x: -Look.space.sm
                fill: "transparent"
                contentColor: Theme.primary
                enabled: !root.hidden
                Accessible.name: "Details"
                onClicked: root.detailsOpen = !root.detailsOpen

                Row {
                    id: moreRow
                    anchors.centerIn: parent
                    spacing: Look.space.xs / 2
                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        role: "bodyStrong"
                        color: Theme.primary
                        text: "Details"
                    }
                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: root.detailsOpen && !root.hidden ? "expand_less" : "expand_more"
                        size: Look.icon.md
                        color: Theme.primary
                    }
                }
            }
            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: Look.space.sm

                Button {
                    kind: "tonal"
                    text: "Cancel"
                    activeFocusOnTab: true
                    onClicked: root.cancelled()
                }
                Button {
                    kind: "filled"
                    text: "Authenticate"
                    enabled: root.canSubmit
                    onClicked: root.submit()
                }
            }
        }
    }
}
