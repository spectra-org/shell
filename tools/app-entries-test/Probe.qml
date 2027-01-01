import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import qs.modules.cloudsync
import qs.modules.home
import qs.modules.phone

// A test-only node (run.sh copies it as a node's Node.qml, beside the
// gallery's FakeHome and FakeConnect): feeds the three app entries made-up
// data in the shell's own qs, so no app service and no server is needed.
Scope {
    id: root

    FakeHome {
        id: fakeHome
    }
    FakeConnect {
        id: fakeConnect
    }

    // The daemon's patches and the service link's retries overwrite it: put back
    // at once, so no entry leaves its place under the pointer.
    function fill(): void {
        if (Home.fake === null)
            Home.fake = fakeHome.info(true);
        if (!Connect.enabled && Daemon.state !== null)
            Daemon.state = Object.assign({}, Daemon.state, {
                connect: fakeConnect.info("one")
            });
        if (Nextcloud.info === null)
            Nextcloud.info = {
                state: "error",
                account: {
                    login: "ok",
                    user: "probe",
                    host: "cloud.example.org",
                    url: "https://cloud.example.org"
                },
                folders: [
                    {
                        id: "/tmp/probe",
                        name: "Probe folder",
                        local: "~/probe",
                        remote: "/probe",
                        state: "error",
                        error: "server_file_broken",
                        reason: "A made-up failure",
                        paused: false,
                        last_sync: 0,
                        pending: 0,
                        conflicts: [],
                        errors: []
                    }
                ]
            };
    }
    Component.onCompleted: fill()
    Connections {
        target: Daemon
        function onStateChanged(): void {
            root.fill();
        }
    }
    Connections {
        target: Nextcloud
        function onInfoChanged(): void {
            root.fill();
        }
    }

    // What the launcher's device row does.
    IpcHandler {
        target: "probe"

        function devices(): void {
            Connect.popoutRequested("");
        }
    }
}
