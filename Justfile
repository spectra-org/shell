# Spectra dev tasks: run `just` to list, `just <recipe>` to run.
# Inside the dev shell (direnv), or prefix with `nix develop -c`.
set shell := ["bash", "-uc"]

_default:
    @just --list

# The shell from this tree: daemon + qs (tools/dev; extra args go to `spectra shell`).
dev *args:
    tools/dev {{args}}

# Rebuild and restart the daemon on changes, qs stays (tools/dev --watch).
watch *args:
    tools/dev --watch {{args}}

# Every Rust test.
test:
    cargo test --workspace

# clippy as CI runs it.
clippy:
    cargo clippy --workspace --all-targets -- -D warnings

# Format the tree (treefmt: rustfmt, alejandra, qmlformat, shfmt, taplo, prettier).
fmt:
    nix fmt

# The commit hooks on what this branch changed against master (before handing over).
check:
    prek run --from-ref master --to-ref HEAD

# Every flake check (builds the packages the checks need).
flake-check:
    nix flake check -L

# Render gallery pages off-screen: just gallery <outdir> [style] [Pages].
gallery out *args:
    tools/gallery/render.sh {{out}} {{args}}

# Regenerate the Nix options and docs/options.md after changing a config type.
options:
    tools/nix-options/gen

# The other Spectra repos side by side and linked (clone, then link): tools/workspace.
workspace *args:
    tools/workspace {{args}}

# This repo's release: preview, apply [level], tag, bump <repo> <tag> (tools/release).
release *args:
    tools/release {{args}}
