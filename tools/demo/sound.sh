# shellcheck shell=bash
# The demo's sound, sourced by tools/demo/record: a private PipeWire and
# WirePlumber on the sandbox's runtime dir (never the session's), with null
# nodes only: two outputs ("Speakers", "Headphones") and a "Microphone".
# Nothing reaches a sound card (the jail has no /dev/snd, WirePlumber runs
# without its hardware monitors); the player's stream is silence.
# The bar's audio entry, the OSD, its popout and the media card's volume
# work on these as on real devices.

sound_config() {
    printf '%s\n' '' '[bar.audio]' 'step = 0.05' >>"$1"
}

#   sound_up <runtime dir>
sound_up() {
    local rt=$1 c=$XDG_CONFIG_HOME _
    unset PIPEWIRE_REMOTE PIPEWIRE_RUNTIME_DIR PULSE_SERVER
    mkdir -p "$c/pipewire/pipewire.conf.d" "$c/wireplumber/wireplumber.conf.d"
    # The stock config without its realtime, portal, X11 and JACK modules;
    # the null nodes as objects of the daemon.
    cat >"$c/pipewire/pipewire.conf.d/demo.conf" <<'EOF'
context.properties = {
    module.rt = false
    module.portal = false
    module.x11.bell = false
    module.jackdbus-detect = false
    support.dbus = false
}
context.objects = [
    { factory = adapter
      args = { factory.name = support.null-audio-sink node.name = "demo-speakers"
               node.description = "Speakers" media.class = "Audio/Sink" priority.session = 2000
               audio.position = [ FL FR ] monitor.channel-volumes = true object.linger = true } }
    { factory = adapter
      args = { factory.name = support.null-audio-sink node.name = "demo-headphones"
               node.description = "Headphones" media.class = "Audio/Sink" priority.session = 1000
               audio.position = [ FL FR ] monitor.channel-volumes = true object.linger = true } }
    { factory = adapter
      args = { factory.name = support.null-audio-sink node.name = "demo-microphone"
               node.description = "Microphone" media.class = "Audio/Source"
               audio.position = [ MONO ] monitor.channel-volumes = true object.linger = true } }
]
EOF
    # The standard policy without its default-node hooks (they find no
    # candidate among null nodes and clear the defaults; record writes
    # them below) and without hardware: no ALSA, Bluetooth, V4L2 or
    # libcamera monitor, no logind, no device reservation, no portal.
    cat >"$c/wireplumber/wireplumber.conf.d/demo.conf" <<'EOF'
wireplumber.profiles = {
    demo = {
        inherits = [ base, mixin.systemwide-session ]
        metadata.sm-settings = required
        metadata.sm-objects = required
        metadata.default = required
        api.default-nodes = required
        api.mixer = required
        policy.client.access = required
        policy.linking.standard = required
        policy.node = required
        support.standard-event-source = required
    }
}
wireplumber.settings = {
    device.restore-routes = false
}
EOF
    pipewire >"$rt/pipewire.log" 2>&1 &
    for _ in $(seq 50); do
        [ -S "$XDG_RUNTIME_DIR/pipewire-0" ] && break
        sleep 0.1
    done
    wireplumber -p demo >"$rt/wireplumber.log" 2>&1 &
    # The defaults, by name (as WirePlumber writes them).
    local key node
    for _ in $(seq 50); do
        pw-metadata -n default 0 >/dev/null 2>&1 && break
        sleep 0.1
    done
    for key in audio.sink:demo-speakers audio.source:demo-microphone; do
        node=${key#*:} key=${key%%:*}
        pw-metadata -n default 0 "default.configured.$key" "{ \"name\": \"$node\" }" Spa:String:JSON >/dev/null 2>&1
        pw-metadata -n default 0 "default.$key" "{ \"name\": \"$node\" }" Spa:String:JSON >/dev/null 2>&1
    done
    wpctl set-volume @DEFAULT_AUDIO_SINK@ 0.45 2>/dev/null || true
    wpctl set-volume @DEFAULT_AUDIO_SOURCE@ 0.7 2>/dev/null || true
    wpctl status >"$rt/wpctl.log" 2>&1 || true
}

# The fake player's audio: a silent stream named like its app, so the media
# card's volume finds it (shell/modules/media/streams.js).
sound_windows() {
    local rt=$1
    pw-cat --playback --raw --rate 8000 --channels 2 --target demo-speakers \
        -P '{ application.name = "Music" application.process.binary = "music" media.name = "Music" }' \
        - </dev/zero >"$rt/stream.log" 2>&1 &
}
