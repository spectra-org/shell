import QtQuick
import "../../../core"
import "../../../modules/welcome"
import ".."
import "../blocks"
import "../panels"

// The stepper (WV1): a scrim over the monitor (Hyprland blurs behind it)
// and one fixed card centred on it, the step rail on its left (PanelFrame).
// The Wi-Fi and fingerprint steps are the shared panels; their main button
// is theirs while they have one. Esc closes it for this session; Enter is
// the main button.
Item {
    id: root

    readonly property string step: Welcome.current
    readonly property var words: Welcome.words(step)
    readonly property bool done: Welcome.stepDone(step)
    // The step's own panel (Wi-Fi, fingerprint), for its buttons.
    readonly property var panel: step === "wifi" || step === "fingerprint" ? frame.pageItem : null
    readonly property bool panelMain: panel?.hasMain === true
    // The step's button opens an app's own sign-in.
    readonly property bool acts: words.action !== "" && !done
    // The loaded page (the gallery opens a Wi-Fi row on it) and the card
    // (the probe measures it).
    readonly property alias page: frame.pageItem
    readonly property alias card: frame

    function main(): void {
        if (panelMain)
            panel.main();
        else if (step === "done")
            Welcome.finish();
        else if (acts)
            Welcome.act();
        else if (step === "wifi" && !done)
            Welcome.skip();
        else
            Welcome.next();
    }

    Keys.onEscapePressed: Welcome.close()
    Keys.onReturnPressed: if (frame.mainEnabled)
        root.main()
    Keys.onEnterPressed: if (frame.mainEnabled)
        root.main()

    Rectangle {
        anchors.fill: parent
        color: Theme.scrim
        opacity: 0.5

        MouseArea {
            anchors.fill: parent
        }
    }

    PanelFrame {
        id: frame
        anchors.centerIn: parent
        icon: root.words.icon
        title: root.words.title
        text: root.words.sub
        rail: Component {
            WelcomeRail {}
        }
        page: {
            switch (root.step) {
            case "hello":
                return hello;
            case "wifi":
                return wifi;
            case "fingerprint":
                return fingerprint;
            case "checks":
                return checks;
            case "done":
                return summary;
            }
            return status;
        }

        backEnabled: Welcome.index > 0
        skipShown: !["hello", "checks", "done"].includes(root.step) && !root.done && (root.step !== "wifi" || root.panelMain)
        extraText: root.panel?.extraText ?? (root.step === "checks" ? (Welcome.info.checking ? "Checking…" : "Check again") : "")
        extraIcon: root.panel?.extraIcon ?? "refresh"
        mainText: {
            if (root.panelMain)
                return root.panel.mainText;
            if (root.step === "done")
                return "Done";
            if (root.acts)
                return root.words.action;
            if (root.step === "wifi" && !root.done)
                return "Skip for now";
            return root.step === "hello" ? "Start" : "Continue";
        }
        mainIcon: root.panelMain ? root.panel.mainIcon : root.acts ? "open_in_new" : ""
        mainEnabled: root.panelMain ? root.panel.mainEnabled : true

        onBack: {
            if (!(root.panel?.back() ?? false))
                Welcome.back();
        }
        onExtra: {
            if (root.panel)
                root.panel.extra();
            else
                Welcome.recheck();
        }
        onSkip: Welcome.skip()
        onMain: root.main()
    }

    Component {
        id: hello
        WelcomeHello {}
    }
    Component {
        id: status
        WelcomeStatus {}
    }
    Component {
        id: wifi
        WifiPanel {
            active: Welcome.open && !Welcome.appOpen
        }
    }
    Component {
        id: fingerprint
        FingerprintPanel {
            active: Welcome.open
        }
    }
    Component {
        id: checks
        WelcomeChecks {}
    }
    Component {
        id: summary
        WelcomeDone {}
    }
}
