# shellcheck shell=bash
# workspaces@1 reaches the QML node (the fake Hyprland has no monitors).

commands_workspaces() {
    cat <<'J'
{"type":"subscribe","node":"probe","contract":"workspaces@1"}
{"type":"command","node":"probe","contract":"workspaces@1","id":16,"name":"focus","args":{"monitor":"nope","id":0}}
{"type":"command","node":"probe","contract":"workspaces@1","id":17,"name":"scroll","args":{"monitor":"nope","steps":1}}
{"type":"command","node":"probe","contract":"workspaces@1","id":18,"name":"toggle_special","args":{"monitor":"nope","name":""}}
J
}

check_workspaces() {
    running workspaces
    live workspaces@1
    probe '"id":16,"ok":false,"error":"not a regular workspace: 0"'
    probe '"id":17,"ok":false,"error":"no monitor nope"'
    probe '"id":18,"ok":false,"error":"no special workspace open on nope"'
    probe '"monitors":\[\],"workspaces":\[\]'
}
