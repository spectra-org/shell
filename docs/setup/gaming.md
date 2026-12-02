# Gaming setup: FPS in the game overlay (092)

The game overlay (side panel or strip) shows FPS and frame times only when
MangoHud runs inside the game. Spectra ships its own MangoHud config that
draws nothing on screen and only writes a log Spectra reads. Without it, the
overlay simply has no FPS section; everything else works.

Do this once per launcher; games installed later get it automatically.
All of it needs Spectra installed through Home Manager
(`programs.spectra.shell.enable = true;`), so `spectra-mangohud` is on your PATH and
`~/.config/spectra/MangoHud.conf` exists.

## Check
```
spectra game status     # "FPS: MangoHud (N fps)" while a game runs, else "none" plus these hints
```

## Steam (NixOS, automatic for Vulkan / Proton games)
In your NixOS config:
```nix
programs.steam.package = pkgs.steam.override {
  extraPkgs = pkgs: [ pkgs.attr pkgs.mangohud ];
  extraProfile = ''export MANGOHUD=1 MANGOHUD_CONFIGFILE="$HOME/.config/spectra/MangoHud.conf"'';
};
```
- Covers every Vulkan game, including Proton (DXVK / VKD3D). The Steam client
  and its overlay are untouched.
- Native Linux games using OpenGL still need the launch option
  `spectra-mangohud %command%` (rare).
- Without `~/.config/spectra/MangoHud.conf`, MangoHud would show its normal
  on-screen display in every game: keep `programs.spectra.shell.enable` on.

## Home Manager (automatic)
```nix
programs.spectra.gaming = {
  packages = [ pkgs.vintagestory /* the Hytale launcher package */ ];  # native games, OpenGL and Vulkan
  vulkanPackages = [ pkgs.lutris ];   # Lutris: every game it starts (umu / Proton) gets MangoHud's Vulkan part
};
```
The wrapped programs and their menu entries take priority over the originals.

## Prism Launcher (Minecraft, one time)
Settings > Custom commands > Wrapper command: `spectra-mangohud`
(or declaratively in your activation script: `["WrapperCommand"]="spectra-mangohud"`).

## Anything else
Prefix the start command with `spectra-mangohud` (OpenGL and Vulkan) or
`spectra-mangohud --vulkan` (Vulkan only, keeps a launcher's own window unhooked).

## Not tried yet with real games
Steam through its container (pressure-vessel), Lutris passing the environment
to umu, Vintage Story (.NET + OpenGL) and the Hytale launcher. Details and
sources: `docs/decisions/092-game-overlay-redo.md`.
