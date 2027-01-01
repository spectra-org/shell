# shellcheck shell=bash
# The live tests' harness (decision 199), sourced by every tools/*-live-test
# and tools/app-entries-test: a run.sh keeps its own setup and scenario only.
#
#   . "$here/../lib/live.sh"
#   live_init <name> <PREFIX> "$0" "$@"   # sandbox, device jail, private system bus
#   ...the test's own fakes...
#   live_hypr [extra hyprland.lua lines]  # nested Hyprland; then hc
#   live_bar '"status", "spacer"'         # then more config, if needed
#   live_shell [more node dirs]
#   live_pointer; live_keyboard
#   . "$here/scenario.sh"; scenario
#   live_finish
#
# Before live_init a test may set LIVE_TOOLS (extra commands to fetch, as
# `command` or `command:nixpkgs-package`) and define live_outside (setup that
# needs the host's nix, run before the sandbox). <PREFIX>_HYPRLAND picks the
# Hyprland, <PREFIX>_SHELL_DIR another shell tree.
#
# It leaves: repo, rt (the sandbox's runtime dir), out, bin (spectra), fail.

set -Eeuo pipefail
LIVE_LIB=$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/live
for f in "$LIVE_LIB"/*.sh; do
    # shellcheck source=/dev/null
    . "$f"
done
unset f

#   live_init <name> <PREFIX> <script> <the script's args...>
live_init() {
    LIVE_NAME=$1
    local hypr_var=$2_HYPRLAND shell_var=$2_SHELL_DIR self=$3 node= n b
    shift 3
    repo=$(cd "$LIVE_LIB/../../.." && pwd)
    if [ "${SPECTRA_SANDBOX:-}" != 1 ]; then live_fetch "$hypr_var"; fi
    . "$repo/tools/lib/sandbox.sh"
    sandbox_reexec "$self" "$@"
    . "$repo/tools/demo/stage.sh"
    # The nested Hyprland's Wayland backend needs a render node (dmabuf).
    for n in /dev/dri/renderD*; do
        [ -e "$n" ] && node=$n && break
    done
    jail_reexec "$node" "$(readlink -f "$self")" "$@"
    render_node=$node
    out=${1:-$(mktemp -d)}
    mkdir -p "$out"
    rt=$XDG_RUNTIME_DIR
    target=${CARGO_TARGET_DIR:-$repo/target}
    bin=${SPECTRA_BIN:-$target/debug/spectra}
    hypr=${!hypr_var:-}
    shell_dir=${!shell_var:-$repo/shell}
    for b in "$bin" "$hypr"; do
        [ -x "$b" ] || {
            echo "$LIVE_NAME: missing ${b:-Hyprland} (cargo build)" >&2
            exit 2
        }
    done
    PATH=$(dirname "$bin"):$PATH
    export PATH LANG=C.UTF-8 LC_ALL=C.UTF-8 SPECTRA_FONT_DIR=$repo/shell/assets/fonts
    fail=0
    trap 'echo "$LIVE_NAME: failed: $BASH_COMMAND" >&2; logs' ERR
    # Every test, fakes or not: the daemon never reaches the real system bus.
    live_system_bus "$rt"
}

# The path of a built example binary.
#   live_example <ENV_VAR override> <example> <package>
live_example() {
    local p=${!1:-$target/debug/examples/$2}
    [ -x "$p" ] || {
        echo "$LIVE_NAME: missing $p (cargo build -p $3 --example $2)" >&2
        exit 2
    }
    echo "$p"
}

live_finish() {
    logs
    if [ "$fail" = 0 ]; then echo "$LIVE_NAME: ok ($out)"; else echo "$LIVE_NAME: logs and shots in $out" >&2; fi
    exit "$fail"
}
