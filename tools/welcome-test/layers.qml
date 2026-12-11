import Quickshell
import Quickshell.Wayland
import QtQuick

// Two Overlay layers with exclusive keyboard, as the welcome and the polkit
// sheet: the welcome maps first, the "polkit" one 2 s later (centred); at
// 6 s the polkit one goes and the welcome is unmapped and mapped again
// (visible false, then true). Prints which one has the keys.
ShellRoot {
    PanelWindow {
        id: welcome
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        color: "#0000ff"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "spectra-welcome"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        Item {
            focus: true
            onActiveFocusChanged: console.log("LAYERS " + (Date.now() % 100000) + " welcome keys " + activeFocus)
            Keys.onPressed: e => console.log("LAYERS " + (Date.now() % 100000) + " welcome got key " + e.key)
        }
    }
    PanelWindow {
        id: polkit
        visible: false
        implicitWidth: 400
        implicitHeight: 300
        color: "#ff0000"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "spectra-polkit"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        Item {
            focus: true
            onActiveFocusChanged: console.log("LAYERS " + (Date.now() % 100000) + " polkit keys " + activeFocus)
            Keys.onPressed: e => console.log("LAYERS " + (Date.now() % 100000) + " polkit got key " + e.key)
        }
    }
    Timer {
        interval: 2000
        running: true
        onTriggered: {
            console.log("LAYERS " + (Date.now() % 100000) + " polkit maps");
            polkit.visible = true;
        }
    }
    Timer {
        interval: 6000
        running: true
        onTriggered: {
            console.log("LAYERS " + (Date.now() % 100000) + " welcome unmaps");
            welcome.visible = false;
        }
    }
    Timer {
        interval: 7000
        running: true
        onTriggered: {
            console.log("LAYERS " + (Date.now() % 100000) + " welcome maps again (polkit still up)");
            welcome.visible = true;
        }
    }
}
