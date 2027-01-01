import Quickshell.Hyprland
import QtQuick
import Spectra.Contracts
import qs.core
import qs.modules.privacy
import qs.modules.sharing
import "changes.js" as Changes
import "derive.js" as Derive

// privacy@1, bridged from the shell's own sources: the sharing mode, what
// the share hides (state.share_privacy) and the marks (Sharing), the
// microphone and its block (Privacy, over PipeWire; the block survives a
// reload there) and the camera (state.camera). App names only (009).
PrivacyProvider {
    id: root

    node: "privacy"

    readonly property var share: Daemon.state?.share_privacy ?? ({})

    state: ({
            sharing: Sharing.active,
            shown: root.share.shown ?? false,
            hidden: Derive.hidden(root.share),
            micApps: Privacy.micApps,
            micBlocked: Privacy.micBlocked,
            cameraApps: Privacy.cameraApps,
            marks: Derive.marks(Sharing.active, Hyprland.monitors.values.map(m => m.name), Sharing.workspaceMark, m => Object.assign({
                    look: Sharing.lookOn(m)
                }, Sharing.marksOn(m)))
        })

    onSetMicBlockedRequested: (blocked, reply) => {
        if (blocked !== Privacy.micBlocked)
            Privacy.toggleMic();
    }

    property var last: null
    onStateChanged: {
        for (const c of Changes.diff(last, state)) {
            if (c.on)
                started(c.what, c.apps);
            else
                stopped(c.what, c.apps);
        }
        last = state;
    }
}
