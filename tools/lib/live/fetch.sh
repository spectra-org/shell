# shellcheck shell=bash
# Outside the sandbox: the tools the sandbox's PATH may lack, built from the
# flake's nixpkgs, and the Hyprland of the host's PATH.

#   live_fetch <the Hyprland variable's name>
live_fetch() {
    local h=${!1:-$(command -v Hyprland || true)} t p
    local -a missing=()
    [ -z "$h" ] || h=$(readlink -f "$h")
    export "$1=$h"
    for t in labwc wlr-randr wtype grim ${LIVE_TOOLS[@]+"${LIVE_TOOLS[@]}"}; do
        command -v "${t%%:*}" >/dev/null || missing+=("nixpkgs#${t#*:}")
    done
    [ -n "${DEMO_VPTR_XML:-}" ] || missing+=("nixpkgs#wlr-protocols")
    if [ ${#missing[@]} -gt 0 ]; then
        for p in $(nix build --no-link --print-out-paths --inputs-from "$repo" "${missing[@]}"); do
            [ -d "$p/bin" ] && PATH=$p/bin:$PATH
            [ -f "$p/share/wlr-protocols/unstable/wlr-virtual-pointer-unstable-v1.xml" ] &&
                export DEMO_VPTR_XML=$p/share/wlr-protocols/unstable/wlr-virtual-pointer-unstable-v1.xml
        done
        export PATH
    fi
    if declare -F live_outside >/dev/null; then live_outside; fi
}
