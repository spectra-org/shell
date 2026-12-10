import QtQuick
import "../../../core"
import "../../../modules/welcome"
import ".."
import "../blocks"

// The last step: what was set and what was skipped (each can be reopened).
Column {
    id: root

    readonly property var set: Welcome.steps.filter(s => Welcome.stepDone(s))

    spacing: Look.space.md

    Repeater {
        model: root.set

        WelcomeRow {
            required property string modelData
            icon: Welcome.words(modelData).icon
            tone: "ok"
            title: Welcome.words(modelData).title
            sub: "Set"
        }
    }
    Repeater {
        model: Welcome.skipped

        WelcomeRow {
            required property string modelData
            icon: Welcome.words(modelData).icon
            title: Welcome.words(modelData).title
            sub: "Skipped: open the welcome again for it"
        }
    }
    WelcomeRow {
        icon: "rocket_launch"
        title: "Apps that wait for your sign-in start now"
        sub: "spectra-signed-in.target; for exec lines: spectra after-unlock -- <command>"
    }
}
