# Spectra logo

The Spectra mark: the two-tone S of the app icons (decision 139), in Catppuccin Macchiato (mauve `#c6a0f6` over blue `#8aadf4` on base `#24273a`).

| File | Use |
|---|---|
| `spectra.svg` | The icon: the S on a rounded tile with a border, like the app icons. READMEs, anywhere that shows it as is. |
| `spectra-avatar.svg` | Full-bleed square, bigger S. For places that round the corners themselves (GitHub/Forgejo org avatar). |
| `spectra-avatar-512.png` | The avatar as a 512×512 PNG, for uploads. Regenerate after changing the SVG: `nix run nixpkgs#librsvg -- -w 512 -h 512 spectra-avatar.svg -o spectra-avatar-512.png` |

The docs site draws the same shape inline in the reader's theme colours ([`spectra-org.github.io: templates/parts/mark.html`](https://github.com/spectra-org/spectra-org.github.io/blob/master/templates/parts/mark.html)); change both together.
