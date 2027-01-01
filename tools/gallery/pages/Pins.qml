pragma Singleton

import Quickshell
import "../shell/core"

// Router.pinned for the pages: one state per contract, dropped when its last
// pin goes (the next page is built before the old one is destroyed, so a
// plain delete would take the new page's pin with it).
Singleton {
    property var count: ({})

    function pin(contract: string, state: var): void {
        count[contract] = (count[contract] ?? 0) + 1;
        set(contract, state);
    }
    function set(contract: string, state: var): void {
        if (!count[contract] || JSON.stringify(Router.pinned[contract] ?? null) === JSON.stringify(state))
            return;
        Router.pinned = Object.assign({}, Router.pinned, {
            [contract]: state
        });
    }
    function unpin(contract: string): void {
        count[contract]--;
        if (count[contract] > 0)
            return;
        const next = Object.assign({}, Router.pinned);
        delete next[contract];
        Router.pinned = next;
    }
}
