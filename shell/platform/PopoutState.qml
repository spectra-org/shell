import QtQuick

// Which popout of a host is open (shared surface helper, 198: a design may
// use it): the host's entries call hover(), unhover() and pin(); the design's
// popout window (AnchoredPopout) shows `data` beside the host, centred on
// `anchorY`. Hover logic after Caelestia's Bar.checkPopout, with a close
// delay: the popout closes `closeDelay` ms after the pointer has left both
// the entry and the popout, unless pinned. A click on an entry pins (TP1,
// 166: every hover has a click and tap form): a left click where the entry
// has no other left-click action, a right click on all.
//   kind:    what the popout shows ("view", "indicator" …); "" before the first open
//   key:     the open entry's key (e.g. "tray:<id>"); kept after closing,
//            so the popout can shrink with its last content
//   data:    the entry's object ({view, arg, cfg}); kept after closing
//   anchorY: centre of the entry, in the host window's coordinates
//   shown:   open now
//   pinned:  opened by a click: stays when the pointer leaves, takes
//            the keyboard (Esc closes), the header shows the tray id
//   serial:  bumped on every open or switch, so content resets (submenus)
QtObject {
    id: root

    property string kind: ""
    property string key: ""
    property var data: null
    property real anchorY: 0
    property bool shown: false
    property bool pinned: false
    property int serial: 0

    // A key asks the entry `kind` to pin its popout (the entry knows where
    // it sits): the share card from the sharePrivacy key.
    signal keyOpen(string kind)

    // The pointer is over the entry / over the popout.
    property bool entryHovered: false
    property bool popoutHovered: false

    readonly property int closeDelay: 300

    function _show(k: string, newKey: string, d: var, y: real): void {
        if (!shown || key !== newKey)
            serial++;
        kind = k;
        key = newKey;
        data = d;
        anchorY = y;
        shown = true;
    }

    // The pointer entered an entry: open it, or switch to it (a pinned
    // popout of another entry gives way).
    function hover(k: string, newKey: string, d: var, y: real): void {
        entryHovered = true;
        _timer.stop();
        if (shown && key === newKey)
            return;
        pinned = false;
        _show(k, newKey, d, y);
    }

    // The pointer left the entry `oldKey`.
    function unhover(oldKey: string): void {
        if (oldKey !== key)
            return;
        entryHovered = false;
        _later();
    }

    // A click: open pinned at once (also pins a hover-opened one); again on
    // the same pinned entry closes.
    function pin(k: string, newKey: string, d: var, y: real): void {
        if (shown && pinned && key === newKey) {
            close();
            return;
        }
        _timer.stop();
        _show(k, newKey, d, y);
        pinned = true;
    }

    // The open popout turned out to need the keyboard or to stay: pinned,
    // never closed (pin() again would toggle it shut).
    function keep(): void {
        if (!shown)
            return;
        _timer.stop();
        pinned = true;
    }

    function setPopoutHovered(on: bool): void {
        popoutHovered = on;
        if (on)
            _timer.stop();
        else
            _later();
    }

    function close(): void {
        _timer.stop();
        shown = false;
        pinned = false;
    }

    function _later(): void {
        if (shown && !pinned && !entryHovered && !popoutHovered)
            _timer.restart();
    }

    readonly property Timer _timer: Timer {
        interval: root.closeDelay
        onTriggered: {
            if (!root.pinned && !root.entryHovered && !root.popoutHovered)
                root.close();
        }
    }
}
