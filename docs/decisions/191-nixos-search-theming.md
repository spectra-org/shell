# 191 Live theming for search.nixos.org: the `nixos-search` style, plus the leftovers
Status: accepted (you, 2026-12-23; built on theming `nixos-search`) · Source: you ("id like another page to be live themed like we did with protonmail, search.nixos.org would be nice") + inferred (the leftovers rules)

**Decision:** the same way as Proton Mail (116, the `zen-web` target): list the style, `programs.spectra.theming.settings.web.styles = [ "proton" "nixos-search" ];` (`web.styles` is the dotfiles' `themedSites`), with `apps = [ "zen" "zen-web" ]` as before.
- **The style is Catppuccin's** `nixos-search` (already in the pinned userstyles): it sets the site's CSS variables from the 26 Catppuccin names that Spectra makes from the theme, both schemes, live on every theme change like any `zen-web` style.
- **What Spectra adds** (`web/nixsearch.rs`, plain CSS after the compiled style, in the style's own `@-moz-document`, every declaration `!important`, as for Proton's mail bodies): the site's light base has literals and variables the style skips (inline `code`, `pre`, inputs, alerts, navbar links, the "show more" bar, selected and hovered items, borders). Checked in headless Chromium against the live site in a dark and a light theme: without it a light theme keeps pink inline code, white boxes and blue navbar links.
- No new option, no new target; `extra()` dispatches by style name.

**Flaws:**
- The leftovers rules are the site's class names today (Bootstrap 2 base, `.navbar`, `.alert`); a site redesign needs them updated, the style's variables keep working.
- The `.screenshot-lightbox` (dark by design) is left alone.
- Checked in Chromium (no `@-moz-document`: the blocks were unwrapped), not in Zen; Zen's own loader path is the one Proton uses.

**Open:** other sites of the same kind (wiki.nixos.org, the NixOS manual) have Catppuccin styles; the same leftovers pass per site if the owner wants them.
