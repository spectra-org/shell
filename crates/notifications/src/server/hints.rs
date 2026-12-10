//! The `Notify` arguments and hints mapped onto the store's input.

use std::collections::HashMap;

use spectra_core::model::{NotifAction, Urgency};
use zbus::OwnedVariant;

use crate::store::Incoming;

/// Text caps in UTF-8 bytes (cut on a char boundary).
pub const SUMMARY_CAP: usize = 1024;
pub const BODY_CAP: usize = 8 * 1024;

/// The `(iiibiiay)` payload of the `image-data` hint.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct RawImage {
    pub width: i32,
    pub height: i32,
    pub rowstride: i32,
    pub has_alpha: bool,
    pub bits: i32,
    pub channels: i32,
    pub data: Vec<u8>,
}

type RawImageTuple = (i32, i32, i32, bool, i32, i32, Vec<u8>);

fn raw_image(v: &OwnedVariant) -> Option<RawImage> {
    // Tuple conversion panics on a struct with too few fields, so the
    // signature is checked first (the sender controls it).
    if v.value_signature() != "(iiibiiay)" {
        return None;
    }
    let (width, height, rowstride, has_alpha, bits, channels, data) =
        RawImageTuple::try_from(v.try_clone().ok()?).ok()?;
    Some(RawImage {
        width,
        height,
        rowstride,
        has_alpha,
        bits,
        channels,
        data,
    })
}

fn string_hint(hints: &HashMap<String, OwnedVariant>, key: &str) -> Option<String> {
    hints
        .get(key)
        .and_then(|v| <&str>::try_from(v).ok())
        .filter(|s| !s.is_empty())
        .map(|s| capped(s.to_string(), 256))
}

/// Cuts `s` to at most `cap` bytes on a char boundary.
fn capped(mut s: String, cap: usize) -> String {
    if s.len() > cap {
        let mut end = cap;
        while !s.is_char_boundary(end) {
            end -= 1;
        }
        s.truncate(end);
    }
    s
}

/// Maps the raw `Notify` arguments onto the store's input.
#[allow(clippy::too_many_arguments)]
pub fn incoming(
    app: String,
    replaces_id: u32,
    icon: String,
    summary: String,
    body: String,
    actions: Vec<String>,
    hints: &HashMap<String, OwnedVariant>,
    expire_timeout: i32,
) -> Incoming {
    let urgency = match hints.get("urgency").and_then(|v| u8::try_from(v).ok()) {
        Some(0) => Urgency::Low,
        Some(2) => Urgency::Critical,
        _ => Urgency::Normal,
    };
    let transient = hints
        .get("transient")
        .and_then(|v| bool::try_from(v).ok())
        .unwrap_or(false);
    let image = ["image-path", "image_path"]
        .iter()
        .filter_map(|k| hints.get(*k))
        .filter_map(|v| <&str>::try_from(v).ok())
        .find(|s| !s.is_empty())
        .map(str::to_string);
    let image_data = ["image-data", "image_data", "icon_data"]
        .iter()
        .filter_map(|k| hints.get(*k))
        .find_map(raw_image);
    let actions = actions
        .as_chunks::<2>()
        .0
        .iter()
        .map(|p| NotifAction {
            key: p[0].clone(),
            label: p[1].clone(),
        })
        .collect();
    Incoming {
        app,
        replaces_id,
        icon,
        summary: capped(summary, SUMMARY_CAP),
        body: capped(body, BODY_CAP),
        actions,
        urgency,
        image,
        transient,
        desktop_entry: string_hint(hints, "desktop-entry"),
        category: string_hint(hints, "category"),
        origin: string_hint(hints, "x-kdeconnect-source-device")
            .or_else(|| string_hint(hints, "x-kde-origin-name")),
        image_data,
        expire_timeout,
        pid: None,
        sender: None,
        reply_placeholder: string_hint(hints, "x-kde-reply-placeholder-text"),
    }
}
