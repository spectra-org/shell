.pragma library
.import "../nodes/audio/level.js" as Audio

// level@1 states for the OSD pages: volume and mic as the audio node makes
// them, brightness and keyboard as the brightness node does.

function audio(volume, muted, mic, micMuted) {
    const device = (v, m) => v === undefined ? {
            ready: false
        } : {
            ready: true,
            volume: v,
            muted: m
        };
    return {
        levels: Audio.levels({
            output: device(volume, muted),
            input: device(mic, micMuted)
        })
    };
}

// `label`: the screen's name (live it comes from the compositor).
function screen(port, percent, label) {
    return {
        id: "brightness:" + port,
        icon: "light_mode",
        value: percent / 100,
        off: false,
        toggles: false,
        label: label ?? "",
        monitor: port,
        steps: null,
        tone: "secondary"
    };
}

function keyboard(level, max) {
    return {
        id: "keyboard",
        icon: "keyboard",
        value: level / max,
        off: level === 0,
        toggles: false,
        label: "Keyboard",
        monitor: null,
        steps: max,
        tone: "tertiary"
    };
}

// The consumer's state: {<node>: {levels}}.
function state(sound, lights) {
    return {
        audio: sound ?? {
            levels: []
        },
        brightness: {
            levels: lights ?? []
        }
    };
}
