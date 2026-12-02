//! The base16 colours written into theme.json (116): a scheme file's own
//! `base16` block, the shipped Catppuccin's (base16-schemes' values, what
//! Stylix renders), else made from the roles (the wallpaper scheme).

use std::collections::BTreeMap;
use std::path::Path;

use spectra_core::model::{SHIPPED_SCHEME, ThemeInfo};
use spectra_theme_file::base16;

const SHIPPED: &str = include_str!("../schemes/catppuccin-macchiato.base16.json");
const LATTE: &str = include_str!("../schemes/catppuccin-latte.base16.json");

fn block(text: &str) -> Option<BTreeMap<String, String>> {
    let v: serde_json::Value = serde_json::from_str(text).ok()?;
    base16::from_block(v.get("base16").unwrap_or(&v))
}

pub fn for_scheme(info: &ThemeInfo, user_dir: Option<&Path>) -> BTreeMap<String, String> {
    let roles = || base16::from_roles(&info.colours).unwrap_or_default();
    if info.scheme == crate::dynamic::SCHEME_NAME {
        return roles();
    }
    if crate::scheme_path::is_path(&info.scheme) {
        return crate::scheme_path::load(&info.scheme, crate::scheme_path::home().as_deref())
            .map(|s| s.base16)
            .unwrap_or_else(|_| roles());
    }
    if let Some(dir) = user_dir
        && let Ok(text) = std::fs::read_to_string(dir.join(format!("{}.json", info.scheme)))
    {
        return block(&text).unwrap_or_else(roles);
    }
    if info.scheme == SHIPPED_SCHEME {
        return block(SHIPPED).expect("shipped base16 block is complete");
    }
    if info.scheme == "catppuccin-latte" {
        return block(LATTE).expect("shipped base16 block is complete");
    }
    roles()
}
