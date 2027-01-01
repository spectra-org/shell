pragma Singleton

import QtQuick

// The contracts' fake scenarios by contract id, what `fake: "<name>"` on a
// ContractClient shows. Empty in the shell: only the gallery and probes fill
// it (from the generated fakes' all.js), so production loads no fakes.
QtObject {
    property var scenarios: ({})
}
