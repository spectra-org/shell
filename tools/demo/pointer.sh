# shellcheck shell=bash
# The demo's pointer, sourced by tools/demo/record: one virtual pointer on the
# nested Hyprland for the whole run (pointer.py), driven through a FIFO.
# Commands queue: a glide runs to its end before the next one starts, while
# the caller goes on at once.

# The protocol XML: DEMO_VPTR_XML, else wlr-protocols on XDG_DATA_DIRS.
#   pointer_up <runtime dir>
pointer_up() {
    local rt=$1 _ d xml=${DEMO_VPTR_XML:-}
    if [ -z "$xml" ]; then
        local IFS=:
        for d in $XDG_DATA_DIRS; do
            [ -f "$d/wlr-protocols/unstable/wlr-virtual-pointer-unstable-v1.xml" ] &&
                xml=$d/wlr-protocols/unstable/wlr-virtual-pointer-unstable-v1.xml && break
        done
        unset IFS
    fi
    DEMO_PTR=$rt/pointer
    mkfifo "$DEMO_PTR"
    python3 "$DEMO_HERE_PTR/pointer.py" "$DEMO_PTR" "$xml" 1920 1080 2>"$rt/pointer.log" &
    for _ in $(seq 100); do
        grep -q ready "$rt/pointer.log" && break
        sleep 0.1
    done
    grep -q ready "$rt/pointer.log" || echo "record: no virtual pointer: $(tail -3 "$rt/pointer.log")" >&2
    ptr_to 960 1070
}
DEMO_HERE_PTR=$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")

# Jump, glide (ms), click, double click; Hyprland clamps it to the output.
#   ptr_to <x> <y>; ptr_glide <x> <y> [ms]; ptr_click [left|right|middle]; ptr_dblclick;
ptr_to() { echo "move $1 $2" >"$DEMO_PTR"; }
ptr_glide() { echo "glide $1 $2 ${3:-600}" >"$DEMO_PTR"; }
ptr_click() { echo "click ${1:-left}" >"$DEMO_PTR"; }
ptr_dblclick() { echo dblclick >"$DEMO_PTR"; }
#   ptr_scroll <notches> (positive down)
ptr_scroll() { echo "scroll $1" >"$DEMO_PTR"; }
# Off every surface that reacts to hover (the bottom middle of the desk).
ptr_away() { ptr_glide 960 1070 500; }
