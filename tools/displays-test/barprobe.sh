# shellcheck shell=bash
# The bar probes' qs (bar-windows.qml, bar-active.qml): the probe as
# shell.qml beside links to the shell's core, contracts and modules and to
# the nodes, so it runs the workspaces node (workspaces@1) and its slots.js
# as the bar does, without a router. Log: $rt/bar.log.
#   barprobe <probe qml>   (needs $repo and $rt)
barprobe() {
    local p=$rt/barprobe d
    mkdir -p "$p"
    for d in core contracts modules; do ln -sfn "$repo/shell/$d" "$p/$d"; done
    ln -sfn "$repo/nodes" "$p/nodes"
    cp "$1" "$p/shell.qml"
    QML_IMPORT_PATH="$repo/shell/contracts/import" qs -p "$p/shell.qml" >"$rt/bar.log" 2>&1 &
}
