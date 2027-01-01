pragma Singleton

import Quickshell
import QtQuick
import "../shell/core"
import "../shell/modules/sharing"
import "../nodes/privacy/derive.js" as Derive

// privacy@1 for the gallery, as the privacy node would publish it from the
// page's daemon state (galleryState) and the pinned workspaces@1; pinned
// (Router.pinned) while a page shows it (PinPrivacy). Nothing records here.
Singleton {
    id: root

    readonly property var ws: Router.pinned["workspaces@1"] ?? ({
            monitors: [],
            workspaces: []
        })
    readonly property var share: Daemon.state?.share_privacy ?? ({})
    readonly property var live: ({
            sharing: Sharing.active,
            shown: root.share.shown ?? false,
            hidden: Derive.hidden(root.share),
            micApps: [],
            micBlocked: false,
            cameraApps: [],
            marks: Derive.marks(Sharing.active, root.ws.monitors.map(m => m.name), Sharing.workspaceMark, m => Sharing.marksIn(m, root.ws.workspaces))
        })

    function pin(state: var): void {
        if (JSON.stringify(Router.pinned["privacy@1"] ?? null) === JSON.stringify(state))
            return;
        Router.pinned = Object.assign({}, Router.pinned, {
            "privacy@1": state
        });
    }
    function unpin(): void {
        const next = Object.assign({}, Router.pinned);
        delete next["privacy@1"];
        Router.pinned = next;
    }
}
