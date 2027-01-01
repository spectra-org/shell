# shellcheck shell=bash
# A private PipeWire and WirePlumber with null nodes only (tools/demo/sound.sh),
# for a test that needs sound.

# Never the session's PipeWire: the runtime dir must be tools/sandbox's own
# tmpfs over /run/user/$UID (the last mount there wins), with no PipeWire
# socket in it yet.
live_pipewire() {
    local rtfs
    rtfs=$(awk -v m="$rt" '$5 == m { for (i = 7; i <= NF; i++) if ($i == "-") { f = $(i + 1) " " $(i + 2) } } END { print f }' /proc/self/mountinfo)
    if [ "$rtfs" != "tmpfs sandbox" ] || [ -e "$rt/pipewire-0" ]; then
        echo "$LIVE_NAME: $rt is not the sandbox's private runtime dir ($rtfs); refusing to start PipeWire" >&2
        exit 1
    fi
    . "$repo/tools/demo/sound.sh"
    # WirePlumber's own logs stay here, not in the session's journal.
    export PIPEWIRE_LOG_SYSTEMD=false
    sound_up "$rt"
}
# Every wpctl and pw-* of a scenario goes through this.
pw() {
    [ "$XDG_RUNTIME_DIR" = "$rt" ] && [ -z "${PIPEWIRE_REMOTE:-}" ] && [ -S "$rt/pipewire-0" ] || {
        echo "$LIVE_NAME: refusing $1: not the private PipeWire" >&2
        return 1
    }
    "$@"
}
