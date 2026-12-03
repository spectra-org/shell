import QtQuick
import "../shell/designs/minimal"

// Close-ups of the workspaces while one is shared (the docs site, 147): one
// state per [sharing.indicator] workspace_mark, workspace 1 (the browser)
// shared (the active one's own fill would hide the tint), the top of the
// bar with the desktop beside it (no window, so nothing is cut at the
// edge), 16:9 (SceneCase crop).
//   (states) mark encase, mark tint, mark dot, mark none
Page {
    readonly property var galleryStates: {
        const out = {};
        for (const m of ["encase", "tint", "dot", "none"])
            out["mark " + m] = FakeModes.sharing({
                workspace_mark: m
            }, {
                workspaces: ["1"]
            });
        return out;
    }

    SceneCase {
        label: Cells.variant
        crop: ({
                x: 0,
                y: 0,
                w: 576,
                h: 324
            })

        SceneSharing {
            passwords: false
        }
    }
}
