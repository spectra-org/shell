pragma Singleton

import QtQuick

// The contracts' fake scenarios by contract id, what `fake: "<name>"` on a
// ContractClient shows. Empty in the shell: only the gallery and probes fill
// it (from the generated fakes' all.js), so production loads no fakes.
QtObject {
    property var scenarios: ({})
    // {contract: state}: a client created while its contract is listed here
    // keeps that state for good (the gallery's Case: different cases side by
    // side). Filled and emptied in place, so nothing re-reads it later.
    readonly property var creating: ({})
}
