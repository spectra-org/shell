//! Image cache: raw `image-data` hints become small RGBA PNGs on disk.

use std::collections::HashSet;
use std::path::{Path, PathBuf};

use crate::server::RawImage;

const MAX_SIDE_IN: i64 = 4096;
const MAX_SIDE_OUT: usize = 256;

/// Validates a raw image (the sender is untrusted), downscales it to at most
/// 256 on the longer side and returns `(key, RGBA PNG bytes)`.
pub fn encode(img: &RawImage) -> Option<(String, Vec<u8>)> {
    let (w, h) = (i64::from(img.width), i64::from(img.height));
    let (stride, ch) = (i64::from(img.rowstride), i64::from(img.channels));
    let ok_channels = (ch == 3 && !img.has_alpha) || (ch == 4 && img.has_alpha);
    if img.bits != 8 || !ok_channels {
        return None;
    }
    if !(1..=MAX_SIDE_IN).contains(&w) || !(1..=MAX_SIDE_IN).contains(&h) {
        return None;
    }
    let row = w * ch;
    // Cannot overflow i64: stride < 2^31 and h <= 4096.
    if stride < row || stride * (h - 1) + row > img.data.len() as i64 {
        return None;
    }
    let (w, h) = (w as usize, h as usize);
    let (stride, ch, row) = (stride as usize, ch as usize, row as usize);

    let mut hash: u64 = 0xcbf2_9ce4_8422_2325;
    let mut feed = |bytes: &[u8]| {
        for b in bytes {
            hash ^= u64::from(*b);
            hash = hash.wrapping_mul(0x0100_0000_01b3);
        }
    };
    feed(&(w as u32).to_le_bytes());
    feed(&(h as u32).to_le_bytes());
    feed(&(ch as u32).to_le_bytes());
    for y in 0..h {
        feed(&img.data[y * stride..y * stride + row]);
    }
    let key = format!("{hash:016x}");

    let longest = w.max(h);
    let (ow, oh) = if longest > MAX_SIDE_OUT {
        let scale = |n: usize| (n * MAX_SIDE_OUT / longest).max(1);
        (scale(w), scale(h))
    } else {
        (w, h)
    };
    let mut rgba = Vec::with_capacity(ow * oh * 4);
    for oy in 0..oh {
        let sy = oy * h / oh;
        for ox in 0..ow {
            let at = sy * stride + (ox * w / ow) * ch;
            let px = &img.data[at..at + ch];
            rgba.extend_from_slice(&px[..3]);
            rgba.push(if ch == 4 { px[3] } else { 255 });
        }
    }

    let mut out = Vec::new();
    let mut enc = png::Encoder::new(&mut out, ow as u32, oh as u32);
    enc.set_color(png::ColorType::Rgba);
    enc.set_depth(png::BitDepth::Eight);
    let mut writer = enc.write_header().ok()?;
    writer.write_image_data(&rgba).ok()?;
    writer.finish().ok()?;
    Some((key, out))
}

/// Writes the image to `dir/<key>.png` unless it is already there.
pub fn store(dir: &Path, img: &RawImage) -> Option<PathBuf> {
    let (key, bytes) = encode(img)?;
    let path = dir.join(format!("{key}.png"));
    if path.exists() {
        return Some(path);
    }
    let tmp = dir.join(format!("{key}.png.tmp"));
    let written = std::fs::create_dir_all(dir)
        .and_then(|()| std::fs::write(&tmp, &bytes))
        .and_then(|()| std::fs::rename(&tmp, &path));
    match written {
        Ok(()) => Some(path),
        Err(e) => {
            eprintln!("notifications: cannot store image {}: {e}", path.display());
            let _ = std::fs::remove_file(&tmp);
            None
        }
    }
}

/// The local file an image or icon names (`/…` or `file://…`); none for
/// icon names, other URLs and undecodable escapes.
pub fn local_file(s: &str) -> Option<PathBuf> {
    if s.starts_with('/') {
        return Some(PathBuf::from(s));
    }
    let rest = s.strip_prefix("file://")?;
    // `file://host/path`: only the empty host is this machine.
    let path = rest.strip_prefix("localhost").unwrap_or(rest);
    if !path.starts_with('/') {
        return None;
    }
    let mut out = Vec::with_capacity(path.len());
    let mut bytes = path.bytes();
    while let Some(b) = bytes.next() {
        if b == b'%' {
            let hex = [bytes.next()?, bytes.next()?];
            out.push(u8::from_str_radix(std::str::from_utf8(&hex).ok()?, 16).ok()?);
        } else {
            out.push(b);
        }
    }
    use std::os::unix::ffi::OsStringExt;
    Some(PathBuf::from(std::ffi::OsString::from_vec(out)))
}

/// Whether `s` names a local file that is not there (e.g. a screenshot under
/// `$XDG_RUNTIME_DIR`, wiped at logout). Unknown means there.
pub fn gone(s: &str) -> bool {
    local_file(s).is_some_and(|p| {
        std::fs::metadata(p).is_err_and(|e| e.kind() == std::io::ErrorKind::NotFound)
    })
}

/// Deletes the `*.png` files directly in `dir` that are not in `keep`.
pub fn prune(dir: &Path, keep: &HashSet<PathBuf>) {
    let Ok(entries) = std::fs::read_dir(dir) else {
        return;
    };
    for path in entries.flatten().map(|e| e.path()) {
        if path.extension().is_some_and(|x| x == "png") && path.is_file() && !keep.contains(&path) {
            let _ = std::fs::remove_file(&path);
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn img(w: i32, h: i32, alpha: bool, stride: i32, fill: impl Fn(usize) -> u8) -> RawImage {
        let channels = if alpha { 4 } else { 3 };
        let len = (stride * (h - 1) + w * channels) as usize;
        RawImage {
            width: w,
            height: h,
            rowstride: stride,
            has_alpha: alpha,
            bits: 8,
            channels,
            data: (0..len).map(fill).collect(),
        }
    }

    fn decode(png_bytes: &[u8]) -> (u32, u32, Vec<u8>) {
        let dec = png::Decoder::new(std::io::Cursor::new(png_bytes));
        let mut r = dec.read_info().unwrap();
        let mut buf = vec![0; r.output_buffer_size().unwrap()];
        let info = r.next_frame(&mut buf).unwrap();
        assert_eq!(info.color_type, png::ColorType::Rgba);
        buf.truncate(info.buffer_size());
        (info.width, info.height, buf)
    }

    #[test]
    fn encode_rgba_roundtrip() {
        let i = img(2, 2, true, 8, |n| n as u8);
        let (key, bytes) = encode(&i).unwrap();
        assert_eq!(key.len(), 16);
        assert!(key.bytes().all(|b| b.is_ascii_hexdigit()));
        let (w, h, px) = decode(&bytes);
        assert_eq!((w, h), (2, 2));
        assert_eq!(px, i.data);
    }

    #[test]
    fn encode_rgb_padded_rowstride() {
        // 2x2 RGB, rowstride 8 (2 padding bytes per row).
        let i = RawImage {
            width: 2,
            height: 2,
            rowstride: 8,
            has_alpha: false,
            bits: 8,
            channels: 3,
            data: vec![
                1, 2, 3, 4, 5, 6, 99, 99, //
                7, 8, 9, 10, 11, 12,
            ],
        };
        let (_, bytes) = encode(&i).unwrap();
        let (_, _, px) = decode(&bytes);
        assert_eq!(
            px,
            vec![1, 2, 3, 255, 4, 5, 6, 255, 7, 8, 9, 255, 10, 11, 12, 255]
        );
    }

    #[test]
    fn encode_downscales_to_256() {
        let i = img(1024, 512, true, 4096, |n| n as u8);
        let (_, bytes) = encode(&i).unwrap();
        let (w, h, _) = decode(&bytes);
        assert_eq!((w, h), (256, 128));
    }

    #[test]
    fn encode_rejects_bad() {
        let good = img(2, 2, true, 8, |n| n as u8);
        assert!(encode(&good).is_some());
        let bad = |f: fn(&mut RawImage)| {
            let mut i = good.clone();
            f(&mut i);
            assert!(encode(&i).is_none());
        };
        bad(|i| i.bits = 16);
        bad(|i| i.channels = 2);
        bad(|i| i.has_alpha = false); // 4 channels without alpha
        bad(|i| {
            i.channels = 3; // 3 channels with alpha
        });
        bad(|i| i.width = 0);
        bad(|i| i.height = 0);
        bad(|i| i.width = -1);
        bad(|i| i.width = 4097);
        bad(|i| i.height = 4097);
        bad(|i| i.rowstride = 7); // < w*channels
        bad(|i| i.data.pop().map(drop).unwrap_or(()));
        bad(|i| i.rowstride = i32::MAX);
        bad(|i| i.rowstride = -8);
    }

    #[test]
    fn same_pixels_same_key() {
        let a = img(2, 2, true, 8, |n| n as u8);
        let b = img(2, 2, true, 8, |n| n as u8);
        let c = img(2, 2, true, 8, |n| (n + 1) as u8);
        assert_eq!(encode(&a).unwrap().0, encode(&b).unwrap().0);
        assert_ne!(encode(&a).unwrap().0, encode(&c).unwrap().0);
    }

    #[test]
    fn store_dedups() {
        let d = tempfile::tempdir().unwrap();
        let dir = d.path().join("images");
        let i = img(2, 2, true, 8, |n| n as u8);
        let p = store(&dir, &i).unwrap();
        assert_eq!(p.parent().unwrap(), dir);
        assert_eq!(p.extension().unwrap(), "png");
        std::fs::write(&p, b"sentinel").unwrap();
        assert_eq!(store(&dir, &i).unwrap(), p);
        assert_eq!(std::fs::read(&p).unwrap(), b"sentinel");
        assert_eq!(std::fs::read_dir(&dir).unwrap().count(), 1);
    }

    #[test]
    fn local_file_reads_paths_and_file_urls_only() {
        let p = |s: &str| local_file(s).map(|p| p.to_string_lossy().into_owned());
        assert_eq!(p("/a b.png").as_deref(), Some("/a b.png"));
        assert_eq!(p("file:///a%20b.png").as_deref(), Some("/a b.png"));
        assert_eq!(p("file://localhost/a.png").as_deref(), Some("/a.png"));
        assert_eq!(p("file://host/a.png"), None);
        assert_eq!(p("file:///a%2.png"), None);
        assert_eq!(p("firefox"), None);
        assert_eq!(p("https://x/a.png"), None);
        assert_eq!(p(""), None);
    }

    #[test]
    fn gone_only_for_missing_local_files() {
        let d = tempfile::tempdir().unwrap();
        let here = d.path().join("here.png");
        std::fs::write(&here, b"x").unwrap();
        let missing = d.path().join("missing.png");
        assert!(!gone(&here.to_string_lossy()));
        assert!(gone(&missing.to_string_lossy()));
        assert!(gone(&format!("file://{}", missing.display())));
        assert!(!gone("firefox"));
    }

    #[test]
    fn prune_keeps_referenced_and_ignores_other_files() {
        let d = tempfile::tempdir().unwrap();
        let keep = d.path().join("a.png");
        let drop = d.path().join("b.png");
        let txt = d.path().join("c.txt");
        for p in [&keep, &drop, &txt] {
            std::fs::write(p, b"x").unwrap();
        }
        prune(d.path(), &HashSet::from([keep.clone()]));
        assert!(keep.exists());
        assert!(!drop.exists());
        assert!(txt.exists());
        prune(&d.path().join("missing"), &HashSet::new());
    }
}
