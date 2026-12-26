#!/usr/bin/env bash
# Render the gallery pages to PNGs, off-screen (consistency pass; not shipped).
#   tools/gallery/render.sh <outdir> [style] [page,page,...]
# style: filled | outlined | flat | all (default all). Pages: see shell.qml.
# Isolated: a private Xvfb display (OpenGL on Mesa llvmpipe, so shader
# effects such as the tray icon tint render as on the desktop), a temporary
# XDG_RUNTIME_DIR and XDG_CACHE_HOME (no Wayland, Hyprland, PipeWire
# sockets), no D-Bus session, no daemon (SPECTRA_SOCKET points nowhere),
# SPECTRA_LOCK_PREVIEW=1 (no PAM). Nothing shows on the desktop and nothing on
# the system is changed. Without Xvfb on PATH it falls back to
# QT_QPA_PLATFORM=offscreen (software renderer: shader effects draw nothing).
# GALLERY_CELLS=1 also writes each labelled cell as its own PNG (shell.qml).
# GALLERY_SCALE=2 renders at that device pixel ratio (QT_SCALE_FACTOR).
# GALLERY_PLUGINS: the example plugins' state (plugin-examples.sh's <out>), for
# the pages that show them (PluginExamplesClose).
# GALLERY_TIMEOUT: seconds one style's qs run may take (default 120; a slow
# machine or many pages need more).
# Needs qs (Quickshell) on PATH or $QS, e.g. nix develop -c tools/gallery/render.sh out
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/../.." && pwd)
out=${1:?usage: render.sh <outdir> [style|all] [pages]}
style=${2:-all}
pages=${3:-}
qs=${QS:-$(command -v qs || true)}
[ -n "$qs" ] || {
    echo "render.sh: qs not found (run in nix develop or set QS)" >&2
    exit 1
}
fonts=${SPECTRA_FONT_DIR:-$repo/shell/assets/fonts}
[ -e "$fonts/Rubik.ttf" ] || echo "render.sh: no fonts in $fonts (set SPECTRA_FONT_DIR or enter nix develop once)" >&2
xvfb=$(command -v Xvfb || true)
[ -n "$xvfb" ] || echo "render.sh: no Xvfb; software renderer, shader effects won't show" >&2

mkdir -p "$out"
out=$(cd "$out" && pwd)
[ "$style" = all ] && styles="filled outlined flat" || styles=$style

status=0
for s in $styles; do
    rt=$(mktemp -d "${TMPDIR:-/tmp}/spectra-gallery.XXXXXX")
    display=() xpid=""
    if [ -n "$xvfb" ]; then
        # Abstract socket only (-nolisten unix): probing display numbers with a file
        # socket unlinks the live /tmp/.X11-unix/X0 of the session's Xwayland
        # (xtrans), which breaks every X11 app (Steam) until relogin.
        # A private display (tools/lib/xvfb.sh: 90+, never one in use).
        . "$here/../lib/xvfb.sh"
        xvfb_up 1920x1200x24 "$rt/xvfb.log" || exit 1
        xpid=$XVFB_PID
        display=(DISPLAY="$XVFB_DISPLAY" QT_QPA_PLATFORM=xcb LIBGL_ALWAYS_SOFTWARE=1)
    else
        display=(QT_QPA_PLATFORM=offscreen)
    fi
    rc=0
    log=$(env -i HOME="$HOME" PATH="$PATH" LANG="${LANG:-C.UTF-8}" \
        XDG_RUNTIME_DIR="$rt" XDG_CACHE_HOME="$rt/cache" XDG_STATE_HOME="$rt/state" "${display[@]}" \
        SPECTRA_SOCKET="$rt/no-daemon.sock" SPECTRA_FONT_DIR="$fonts" SPECTRA_LOCK_PREVIEW=1 \
        QML_IMPORT_PATH="$here/plugin-import" SPECTRA_NODES="$repo/nodes" \
        GALLERY_OUT="$out" GALLERY_STYLE="$s" GALLERY_PAGES="$pages" GALLERY_CELLS="${GALLERY_CELLS:-}" GALLERY_THEME="${GALLERY_THEME:-}" \
        ${GALLERY_PLUGINS:+GALLERY_PLUGINS=$GALLERY_PLUGINS} ${TZDIR:+TZDIR=$TZDIR} TZ=UTC \
        ${GALLERY_SCALE:+QT_SCALE_FACTOR=$GALLERY_SCALE} \
        ${FONTCONFIG_FILE:+FONTCONFIG_FILE=$FONTCONFIG_FILE} ${LD_LIBRARY_PATH:+LD_LIBRARY_PATH=$LD_LIBRARY_PATH} \
        ${LIBGL_DRIVERS_PATH:+LIBGL_DRIVERS_PATH=$LIBGL_DRIVERS_PATH} \
        ${__EGL_VENDOR_LIBRARY_DIRS:+__EGL_VENDOR_LIBRARY_DIRS=$__EGL_VENDOR_LIBRARY_DIRS} \
        timeout "${GALLERY_TIMEOUT:-120}" "$qs" -p "$here/shell.qml" 2>&1) || rc=$?
    [ "$rc" = 0 ] || status=$rc
    [ "$rc" != 124 ] || echo "render.sh: $s: qs stopped after ${GALLERY_TIMEOUT:-120} s (GALLERY_TIMEOUT)" >&2
    if [ -n "$xpid" ]; then
        kill "$xpid" 2>/dev/null || true
        wait "$xpid" 2>/dev/null || true
    fi
    rm -rf "$rt"
    grep -E 'GALLERY (WROTE|FAIL)' <<<"$log" | sed 's/.*GALLERY/GALLERY/' || true
    # Problems: everything that is not the expected effect of the isolation
    # (no Hyprland, D-Bus, UPower, Wayland, PipeWire, daemon; placeholder pictures).
    problems=$(grep -E "GALLERY FAIL|ERROR|WARN|TypeError|ReferenceError" <<<"$log" |
        grep -vE "HYPRLAND_INSTANCE_SIGNATURE|quickshell.hyprland.ipc|DBus|wl_display|global_shortcuts|GlobalShortcut|pipewire|Socket error|window masks|Cannot open: file:///nonexistent|Could not start UPower" || true)
    if [ -n "$problems" ]; then
        echo "$problems" >&2
        status=1
    fi
done
exit $status
