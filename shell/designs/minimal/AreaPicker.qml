// Ported from the Caelestia shell (modules/areapicker/Picker.qml and
// AreaPicker.qml), (c) Caelestia contributors, licensed GPL-3.0 like this
// project (see LICENSE). Changed: one window per screen driven by the Capture
// module, window rectangles from Capture.windowsOn, the selection is cropped
// with a ShaderEffectSource and saved by grabToImage (no C++ saveItem).
// Colours come from Theme, animations from motion/.
pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import QtQuick.Effects
import Quickshell.Wayland
import "../../core"
import "../../modules/capture"

// Screenshot area picker: drag a rectangle or click a window. Overlay
// on every screen with exclusive keyboard; Esc cancels. The pick is saved
// into the daemon's temp directory and only its file name is reported.
PanelWindow {
    id: win

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "spectra-area-picker"
    // Exclusive on the cursor's screen only (all of them until it is known).
    WlrLayershell.keyboardFocus: Capture.closing ? WlrKeyboardFocus.None : (Capture.activeScreen === "" || Capture.activeScreen === (screen?.name ?? "")) ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    mask: Capture.closing ? empty : null
    color: "transparent"

    Region {
        id: empty
    }

    MouseArea {
        id: root

        readonly property real borderWidth: Capture.borderWidth
        readonly property real rounding: Capture.rounding

        readonly property color borderColour: Theme.primary
        readonly property color overlayColour: Theme.secondaryContainer

        readonly property bool overWindow: Capture.selOverWindow

        property real realBorderWidth: overWindow ? borderWidth : 2
        property real realRounding: overWindow ? rounding : 0

        property real ssx
        property real ssy

        // This screen's offset; the selection is global (Capture.sel*).
        readonly property real ox: win.screen?.x ?? 0
        readonly property real oy: win.screen?.y ?? 0

        readonly property real sx: Capture.selSx - ox
        readonly property real sy: Capture.selSy - oy
        readonly property real ex: Capture.selEx - ox
        readonly property real ey: Capture.selEy - oy

        property real rsx: Math.min(sx, ex)
        property real rsy: Math.min(sy, ey)
        property real sw: Math.abs(sx - ex)
        property real sh: Math.abs(sy - ey)

        // Set when a pick is released: the selection no longer changes, and
        // a second release does nothing.
        property bool saving: false

        // Window rectangles, relative to this screen, in snapping order.
        property var clients: Capture.windowsOn(win.screen?.name ?? "")

        function snap(c): void {
            Capture.select(c.x + ox, c.y + oy, c.x + c.width + ox, c.y + c.height + oy, true);
        }

        // Snaps to the window at (x, y); false if there is none.
        function checkClientRects(x: real, y: real): bool {
            if (saving)
                return false;
            for (const c of clients) {
                if (c.x <= x && c.y <= y && c.x + c.width >= x && c.y + c.height >= y) {
                    snap(c);
                    return true;
                }
            }
            return false;
        }

        function close(): void {
            watchdog.stop();
            closeAnim.start();
        }

        // Crops the selection out of the screen copy and saves it. Reads the
        // selection's edges: rsx, rsy, sw and sh are still animating after a
        // snap.
        function save(): void {
            const left = Math.min(sx, ex);
            const top = Math.min(sy, ey);
            const x = Math.max(0, Math.ceil(left));
            const y = Math.max(0, Math.ceil(top));
            const w = Math.min(win.width, Math.floor(left + Math.abs(sx - ex))) - x;
            const h = Math.min(win.height, Math.floor(top + Math.abs(sy - ey))) - y;
            if (w < 1 || h < 1) {
                close();
                return;
            }
            const path = Capture.newTempPath();
            if (path === "") {
                console.warn("spectra: screenshot: no temp directory");
                close();
                return;
            }
            const scale = win.devicePixelRatio;
            const pw = Math.max(1, Math.round(w * scale));
            const ph = Math.max(1, Math.round(h * scale));
            cropper.width = w;
            cropper.height = h;
            cropper.sourceRect = Qt.rect(x, y, w, h);
            cropper.textureSize = Qt.size(pw, ph);
            cropper.scheduleUpdate();
            const started = cropper.grabToImage(result => {
                if (result.saveToFile(path)) {
                    Capture.taken(path.substring(path.lastIndexOf("/") + 1));
                } else {
                    console.warn("spectra: screenshot: could not save the picked area");
                }
                root.close();
            }, Qt.size(pw, ph));
            if (!started) {
                console.warn("spectra: screenshot: could not grab the picked area");
                close();
            }
        }

        // Like Caelestia's `hyprctl cursorpos` at open: snap to the window
        // under the cursor if the cursor is on this screen. With no window
        // there and no selection yet, a 200 px box in the screen's middle.
        function snapToCursor(): void {
            const c = Capture.cursor;
            const s = win.screen;
            if (!c || !s || pressed || saving)
                return;
            const x = c.x - s.x;
            const y = c.y - s.y;
            if (x < 0 || y < 0 || x >= s.width || y >= s.height)
                return;
            if (!checkClientRects(x, y) && !Capture.hasSelection && Capture.windowRects.length > 0) {
                const w = s.width;
                const h = s.height;
                Capture.select(ox + w / 2 - 100, oy + h / 2 - 100, ox + w / 2 + 100, oy + h / 2 + 100, false);
            }
        }

        // The window list arrives from hyprctl a moment after open.
        onClientsChanged: {
            if (pressed || saving)
                return;
            if (containsMouse)
                checkClientRects(mouseX, mouseY);
            else
                snapToCursor();
        }

        Connections {
            target: Capture
            function onCursorChanged(): void {
                if (!root.containsMouse)
                    root.snapToCursor();
            }
        }

        // Hover-enter moves mouseX without a positionChanged.
        onContainsMouseChanged: {
            if (containsMouse && !pressed)
                checkClientRects(mouseX, mouseY);
        }

        anchors.fill: parent
        opacity: 0
        hoverEnabled: true
        cursorShape: Qt.CrossCursor

        Component.onCompleted: {
            opacity = 1;
            forceActiveFocus();
        }

        // Frozen: stop following window changes once Hyprland's refreshed
        // window data has arrived.
        Timer {
            running: Capture.freeze
            interval: 250
            onTriggered: root.clients = root.clients
        }

        // A pick that never finishes (no frame from the screen copy, no grab
        // result) must not leave a surface holding pointer and keyboard.
        Timer {
            id: watchdog

            interval: 3000
            onTriggered: {
                console.warn("spectra: screenshot: the pick did not finish within 3 s, closing the picker");
                root.close();
            }
        }

        onPressedChanged: Capture.holding = pressed || saving
        onSavingChanged: Capture.holding = pressed || saving

        onPressed: event => {
            if (saving)
                return;
            ssx = event.x;
            ssy = event.y;
            checkClientRects(event.x, event.y);
        }

        onReleased: {
            if (closeAnim.running || saving)
                return;
            // Frozen, but no frame yet: saving now would give a blank image.
            if (Capture.freeze && !screencopy.item?.hasContent) {
                console.warn("spectra: screenshot: no frozen frame yet, ignoring the click");
                return;
            }

            saving = true;
            watchdog.start();
            if (Capture.freeze) {
                save();
            } else {
                overlay.visible = border.visible = false;
                screencopy.visible = false;
                // Not a share: tell the daemon before copying the screen.
                Capture.claim([win.screen?.name ?? ""], () => {
                    // The picker may be gone (Esc) by the time the ack comes.
                    if (closeAnim && screencopy && !closeAnim.running)
                        screencopy.active = true;
                });
            }
        }

        onPositionChanged: event => {
            if (saving)
                return;
            const x = event.x;
            const y = event.y;

            if (pressed) {
                // A drag stays on its screen, like Caelestia.
                const cx = Math.max(0, Math.min(win.width, x));
                const cy = Math.max(0, Math.min(win.height, y));
                Capture.select(ssx + ox, ssy + oy, cx + ox, cy + oy, false);
            } else {
                checkClientRects(x, y);
            }
        }

        focus: true
        Keys.onEscapePressed: close()

        SequentialAnimation {
            id: closeAnim

            PropertyAction {
                target: Capture
                property: "closing"
                value: true
            }
            ParallelAnimation {
                LargeAnim {
                    target: root
                    property: "opacity"
                    to: 0
                }
                SpatialAnim {
                    target: root
                    properties: "rsx,rsy"
                    to: 0
                }
                SpatialAnim {
                    target: root
                    property: "sw"
                    to: win.width
                }
                SpatialAnim {
                    target: root
                    property: "sh"
                    to: win.height
                }
            }
            ScriptAction {
                script: Capture.cancel()
            }
        }

        Loader {
            id: screencopy

            anchors.fill: parent

            active: Capture.freeze
            asynchronous: true

            sourceComponent: ScreencopyView {
                captureSource: win.screen

                onHasContentChanged: {
                    if (hasContent && !Capture.freeze && !closeAnim.running) {
                        overlay.visible = border.visible = true;
                        root.save();
                    }
                }
            }
        }

        // Invisible: only used to crop and save.
        ShaderEffectSource {
            id: cropper

            sourceItem: screencopy
            live: false
            opacity: 0
        }

        Rectangle {
            id: overlay

            anchors.fill: parent
            color: root.overlayColour
            opacity: 0.3

            layer.enabled: true
            layer.effect: MultiEffect {
                maskSource: selectionWrapper
                maskEnabled: true
                maskInverted: true
                maskSpreadAtMin: 1
                maskThresholdMin: 0.5
            }
        }

        Item {
            id: selectionWrapper

            anchors.fill: parent
            layer.enabled: true
            visible: false

            Rectangle {
                id: selectionRect

                radius: root.realRounding
                x: root.rsx
                y: root.rsy
                implicitWidth: root.sw
                implicitHeight: root.sh
            }
        }

        Rectangle {
            id: border

            color: "transparent"
            radius: root.realRounding > 0 ? root.realRounding + root.realBorderWidth : 0
            border.width: root.realBorderWidth
            border.color: root.borderColour

            x: selectionRect.x - root.realBorderWidth
            y: selectionRect.y - root.realBorderWidth
            implicitWidth: selectionRect.implicitWidth + root.realBorderWidth * 2
            implicitHeight: selectionRect.implicitHeight + root.realBorderWidth * 2
        }

        Behavior on opacity {
            LargeAnim {}
        }

        Behavior on rsx {
            enabled: !root.pressed
            SpatialAnim {}
        }

        Behavior on rsy {
            enabled: !root.pressed
            SpatialAnim {}
        }

        Behavior on sw {
            enabled: !root.pressed
            SpatialAnim {}
        }

        Behavior on sh {
            enabled: !root.pressed
            SpatialAnim {}
        }
    }
}
