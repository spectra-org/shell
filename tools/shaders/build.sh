#!/usr/bin/env bash
# Compile the shell's fragment shaders to .qsb next to their source.
#   nix develop -c tools/shaders/build.sh
# The .qsb files are committed (Quickshell loads them straight from the
# tree); the Nix package rebuilds them from the .frag, so they can't drift
# there. Run this after editing a .frag.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/../.." && pwd)
qsb=${QSB:-$(command -v qsb || true)}
[ -n "$qsb" ] || {
    echo "build.sh: qsb not found (run in nix develop)" >&2
    exit 1
}
find "$repo/shell" -name '*.frag' -print0 | while IFS= read -r -d '' f; do
    "$qsb" --glsl "100 es,120,150" --hlsl 50 --msl 12 -o "$f.qsb" "$f"
    echo "built ${f#"$repo"/}.qsb"
done
