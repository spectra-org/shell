import QtQuick
import "../../../core"
import "../../../modules/welcome"
import ".."
import "../blocks"
import "../panels"

// The welcome's rail (WV1): every step from the start with its mark
// (Welcome.mark: done, skipped, passed by itself and why), a click goes to
// it; Skip all and the Esc hint at its foot.
PanelRail {
    icon: "waving_hand"
    title: "Welcome"
    rows: Welcome.steps.map(id => ({
                id: id,
                icon: Welcome.words(id).icon,
                title: Welcome.words(id).name,
                mark: Welcome.mark(id),
                note: Welcome.note(id)
            }))
    onPicked: id => Welcome.goTo(id)

    Button {
        width: parent.width
        opacity: Welcome.current !== "done" ? 1 : 0
        enabled: Welcome.current !== "done"
        kind: "tonal"
        size: "sm"
        text: "Skip all"
        onClicked: Welcome.skipAll()
    }
    Label {
        width: parent.width
        role: "caption"
        color: Theme.outline
        wrapMode: Text.Wrap
        text: "Esc closes; the launcher's \"Welcome\" brings it back."
    }
}
