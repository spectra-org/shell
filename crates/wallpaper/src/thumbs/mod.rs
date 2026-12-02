//! Thumbnail cache for the picker strip: one small JPEG per
//! picture in `$XDG_CACHE_HOME/spectra/wallpaper-thumbs`, keyed by path,
//! modification time and size, so the strip never decodes a full picture.
//! Made in the background, a few at a time; files whose picture is gone are
//! pruned.
//!
//! `key`: the file name for a picture; `render`: the `image` crate adapter
//! (decode, cover-crop, encode); `cache`: lookup, the jobs left, prune.

mod cache;
mod key;
mod render;

pub use cache::{Job, ThumbCache};
pub use key::key;
pub use render::render;

/// The strip's thumbnail (`Look.pickerThumbWidth` x `pickerThumbHeight`)
/// at twice its size for HiDPI.
pub const WIDTH: u32 = 640;
pub const HEIGHT: u32 = 360;
