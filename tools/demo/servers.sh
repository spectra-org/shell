# shellcheck shell=bash
# shellcheck disable=SC2154 # fake: set by tools/demo/record
# The demo's apps, sourced by tools/demo/record: throwaway local servers with
# invented data (127.0.0.1 only; the sandbox has no other network), the app
# services pointed at them, live theming for kitty and Hyprland, and the
# windows on their workspaces.

# Local servers and the services' configs.
#   servers_up <runtime dir> <epoch of the first frame>
servers_up() {
    local rt=$1
    mkdir -p "$XDG_CONFIG_HOME/spectra" "$XDG_CONFIG_HOME/kitty"
    # Live theming: kitty, the nested Hyprland's borders and Spectra's app
    # icons follow the wallpaper (the icons target as in an installed session);
    # GTK (the sign-in page) at its start.
    printf '%s\n' 'enable = true' \
        '[targets.kitty]' 'enable = true' '[targets.hyprland]' 'enable = true' '[targets.icons]' 'enable = true' \
        '[targets.gtk]' 'enable = true' \
        >"$rt/theming.toml"
    SPECTRA_THEMING_CONFIG=$rt/theming.toml "${fake[@]}" spectra-theming serve >"$rt/theming.log" 2>&1 &
}

# The terminal on workspace 1: kitty (recoloured live) with an interactive
# bash at an invented user's prompt; the scenario types Spectra's CLI into it.
#   windows_up <runtime dir>
windows_up() {
    local rt=$1
    cat >"$XDG_CONFIG_HOME/kitty/kitty.conf" <<EOF
font_size 15
window_padding_width 22
confirm_os_window_close 0
enable_audio_bell no
cursor_shape beam
cursor_blink_interval 0
include $XDG_STATE_HOME/spectra/theming/kitty.conf
EOF
    # The prompt: user and host invented (never the real ones), colours from
    # the terminal's palette, so they follow the theme.
    cat >"$rt/bashrc" <<'EOF'
PS1='\e[1;35mmira\e[0;2m@\e[0;36mstudio \e[1;34m\w\e[0m \e[35m❯\e[0m '
HISTFILE=/dev/null
unset PROMPT_COMMAND
clear
EOF
    hyprctl -i "$HYPR_SIG" dispatch 'hl.dsp.focus({ workspace = 1 })' >/dev/null
    kitty --class kitty -d "$HOME" bash --noprofile --rcfile "$rt/bashrc" -i >"$rt/kitty.log" 2>&1 &
    sleep 1.5
}
