# 187 App icons: one template per app, in the app; theming finds it
Status: accepted (you, 2026-12-23: "i thought we have reusable code here, why do you reinvent it everywhere"; built: kit, the apps and theming on branch `icon-templates`) · Source: you (one source per icon) + inferred (the paths, the kit helper on the QML kit's package)

**Decision:** Supersedes 124's fixed icon list in theming (its looks, IC1a/IC1b, stay).
- **The app owns its icon, once:** `nix/icon-template.svg` in each app repo, an SVG whose colours are slots (`{{icon-tile}}`, `rim`, `muted`, `ink`, `accent`, `warm`). Calendar, Music, Home, Vault, Files, Mail and Contacts have one; theming kept none of them.
- **The kit installs it:** `${spectra-qml-kit.installIcon} <template> <icon> $out` (kit `qml/nix/icon.nix`) puts the template at `share/icons/spectra-templates/<icon>.svg` (amended 2026-12-23, below) and the packaged icon at `share/icons/hicolor/scalable/apps/<icon>.svg`, the template in the default colours (Catppuccin Macchiato). That slot → colour table exists only there; theming's `primary` style maps the same slots to base16 keys that give the same colours with Catppuccin (a test pins them).
- **theming discovers:** the `icons` target themes every `share/icons/spectra-templates/*.svg` in `$XDG_DATA_HOME` and `$XDG_DATA_DIRS` (the first dir wins per icon), looked up at each pass; a file that is not a small SVG with only icon slots is skipped. `spectra-browser` (the extension, no package) stays built in; an installed template of that name replaces it. Output dir, styles, no `index.theme`: unchanged. An app not installed is not themed.
- **A new app:** its template plus one `installIcon` line in its package; nothing in theming or the kit.

**Amendment (2026-12-23, you picked it):** the templates moved from `share/spectra/icon-templates` to `share/icons/spectra-templates` (kit `installIcon`, theming `icons::TEMPLATES`). Flaw found: with home-manager `useUserPackages = true` the packages land in the NixOS per-user profile (`/etc/profiles/per-user/<user>`), which links only `environment.pathsToLink` (`share/icons`, `share/applications`, …, never `share/spectra`), so theming found no template there. `share/icons` is linked by every profile (NixOS and home-manager). The folder has no `index.theme`, so the freedesktop icon lookup never takes it for a theme (a theme is a base-dir subfolder with an `index.theme`; only its listed `Directories` are searched) and its unthemed fallback reads only files directly in the base dir (`icons/<name>.svg`), not subfolders. No fallback to the old path: nothing was released with it. A kit flake check (`install-icon`) pins the new path.

**Why:** the old list held a hand-made second copy of each app's icon, so Mail and Contacts were never themed and every icon change needed a theming change.

**Flaws:**
- Two tables must agree: the kit's defaults (hex) and theming's `primary` (base16 keys); a test in theming pins the hex values, but nothing checks the kit's file from theming.
- `installIcon` rides on the QML kit's package (Home takes the package only for it); cheap (a passthru script), but an odd home.
- Discovery trusts the data dirs: whatever ships a template there is themed (a third-party package could add one; it only gets an icon in theming's own folder).
- The templates sit beside real icon themes in `share/icons`: a tool that lists every folder there as a theme without reading `index.theme` would show `spectra-templates` (GTK, Qt and the spec skip it).
- A new app's icon is themed at theming's next pass (a theme change or a config change), not at the moment it is installed.

**Open:**
- Nextcloud's desktop entry names `spectra-nextcloud`, but the app ships no icon: it needs a template (and a look; mockups first).
- Connect uses the stock `devices` icon; its own icon later, the same way.
