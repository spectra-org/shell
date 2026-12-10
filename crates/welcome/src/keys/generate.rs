//! Makes `globals.rs` from the QML's `GlobalShortcut`s (name, description)
//! and docs/running.md's binds (the suggested key), and checks the
//! committed file against them. `tools/globals/gen` writes it
//! (`SPECTRA_GLOBALS_WRITE=1`).

use std::collections::BTreeMap;
use std::path::{Path, PathBuf};

use super::GLOBALS;

fn root() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../..")
}

#[derive(Debug, Clone, PartialEq)]
struct Found {
    name: String,
    label: String,
    repo: String,
}

/// links.txt: (path in this repo, repo).
fn links(root: &Path) -> Vec<(String, String)> {
    let txt = std::fs::read_to_string(root.join("links.txt")).unwrap_or_default();
    txt.lines()
        .filter(|l| !l.trim().is_empty() && !l.starts_with('#'))
        .filter_map(|l| {
            let mut w = l.split_whitespace();
            Some((w.next()?.to_string(), w.next()?.to_string()))
        })
        .collect()
}

fn repo_of(rel: &str, links: &[(String, String)]) -> String {
    links
        .iter()
        .filter(|(p, _)| rel == p || rel.starts_with(&format!("{p}/")))
        .max_by_key(|(p, _)| p.len())
        .map_or("shell".into(), |(_, r)| r.clone())
}

fn qml_files(dir: &Path, rel: &str, depth: u32, out: &mut Vec<(String, PathBuf)>) {
    let Ok(rd) = std::fs::read_dir(dir) else {
        return;
    };
    let mut es: Vec<_> = rd.flatten().collect();
    es.sort_by_key(|e| e.file_name());
    for e in es {
        let name = e.file_name().to_string_lossy().to_string();
        let r = format!("{rel}/{name}");
        let p = e.path();
        if p.is_dir() && depth < 8 {
            qml_files(&p, &r, depth + 1, out);
        } else if name.ends_with(".qml") {
            out.push((r, p));
        }
    }
}

fn quoted(line: &str, key: &str) -> Option<String> {
    let rest = line.trim().strip_prefix(key)?.trim();
    let rest = rest.strip_prefix('"')?;
    Some(rest[..rest.find('"')?].to_string())
}

/// The `spectra` globals one QML file defines.
fn in_file(text: &str) -> Vec<(String, String)> {
    let lines: Vec<&str> = text.lines().collect();
    let mut out = Vec::new();
    for (i, l) in lines.iter().enumerate() {
        if l.trim() != "GlobalShortcut {" {
            continue;
        }
        let (mut appid, mut name, mut desc) = (None, None, None);
        for b in lines.iter().skip(i + 1).take(8) {
            appid = appid.or_else(|| quoted(b, "appid:"));
            name = name.or_else(|| quoted(b, "name:"));
            desc = desc.or_else(|| quoted(b, "description:"));
            if b.trim() == "}" {
                break;
            }
        }
        if let (Some("spectra"), Some(n), Some(d)) = (appid.as_deref(), name, desc) {
            out.push((n, d));
        }
    }
    // An app window's shortcut (the kit's AppWindowState).
    if text.contains("\nAppWindowState {") {
        let first = |k| lines.iter().find_map(|l| quoted(l, k));
        if let (Some(n), Some(d)) = (first("shortcut:"), first("description:")) {
            out.push((n, d));
        }
    }
    out
}

fn qml_globals(root: &Path) -> Vec<Found> {
    let links = links(root);
    let mut files = Vec::new();
    qml_files(&root.join("shell"), "shell", 0, &mut files);
    let mut out: Vec<Found> = Vec::new();
    for (rel, p) in files {
        let Ok(text) = std::fs::read_to_string(&p) else {
            continue;
        };
        for (name, label) in in_file(&text) {
            if !out.iter().any(|f| f.name == name) {
                out.push(Found {
                    name,
                    label,
                    repo: repo_of(&rel, &links),
                });
            }
        }
    }
    out
}

fn is_key(t: &str) -> bool {
    !t.is_empty()
        && t.chars().all(|c| c.is_ascii_alphanumeric() || c == '_')
        && t.starts_with(|c: char| c.is_ascii_uppercase())
}

/// A bind docs/running.md suggests: the key and the bind's options
/// (`locked = true, repeating = true`).
#[derive(Debug, Clone, PartialEq)]
struct Suggested {
    name: String,
    key: String,
    opts: Option<String>,
}

/// The `{ … }` right after a bind's action, inner text.
fn opts_after(rest: &str) -> Option<String> {
    let r = rest.trim_start_matches([')', '"']).trim_start();
    let r = r.strip_prefix(", {").or_else(|| r.strip_prefix("({"))?;
    Some(r[..r.find('}')?].trim().to_string()).filter(|s| !s.is_empty())
}

/// The first bind docs/running.md suggests for each global, in its order.
fn running_keys(text: &str) -> Vec<Suggested> {
    let mut out: Vec<Suggested> = Vec::new();
    let mut add = |name: String, key: &str, opts: Option<String>| {
        if !key.contains('<') && !out.iter().any(|s| s.name == name) {
            out.push(Suggested {
                name,
                key: key.into(),
                opts,
            });
        }
    };
    let ident = |s: &str| -> String {
        s.chars()
            .take_while(|c| c.is_ascii_alphanumeric() || *c == '_')
            .collect()
    };
    const GLOBAL: &str = "hl.dsp.global(\"spectra:";
    for line in text.lines() {
        let mut line_opts = None;
        for part in line.split("hl.bind(\"").skip(1) {
            let Some((key, rest)) = part.split_once('"') else {
                continue;
            };
            let head = &rest[..rest.len().min(60)];
            if let Some(at) = head.find(GLOBAL) {
                let after = &rest[at + GLOBAL.len()..];
                let n = ident(after);
                let opts = opts_after(&after[n.len()..]);
                line_opts = opts.clone().or(line_opts);
                add(n, key, opts);
            }
        }
        // `XF86AudioNext -> spectra:media_next`, optionally `({ … })` or
        // `(same flags)` after it.
        for (at, _) in line.match_indices(" -> spectra:") {
            let k = line[..at].rsplit([' ', '(', ',']).next().unwrap_or("");
            if !is_key(k) {
                continue;
            }
            let after = &line[at + " -> spectra:".len()..];
            let n = ident(after);
            let tail = after[n.len()..].trim_start();
            let opts = if tail.starts_with("(same flags)") {
                line_opts.clone()
            } else {
                opts_after(tail)
            };
            add(n, k, opts);
        }
    }
    out
}

fn esc(s: &str) -> String {
    s.replace('\\', "\\\\").replace('"', "\\\"")
}

fn render(found: &[Found], keys: &[Suggested]) -> String {
    let order = |n: &str| keys.iter().position(|s| s.name == n).unwrap_or(usize::MAX);
    let mut fs = found.to_vec();
    fs.sort_by(|a, b| (order(&a.name), &a.name).cmp(&(order(&b.name), &b.name)));
    let keyed: BTreeMap<&str, &Suggested> = keys.iter().map(|s| (s.name.as_str(), s)).collect();
    let some = |v: Option<&str>| v.map_or("None".into(), |v| format!("Some(\"{}\")", esc(v)));
    let mut s = String::from(
        "//! @generated by tools/globals/gen from the QML's GlobalShortcut names and\n\
         //! docs/running.md's binds; do not edit (keys/generate.rs checks it).\n\n\
         /// One of Spectra's Hyprland globals (`spectra:<name>`).\n\
         pub struct Global {\n    pub name: &'static str,\n    pub label: &'static str,\n    \
         /// The key docs/running.md suggests.\n    pub key: Option<&'static str>,\n    \
         /// Its bind's options there (`locked = true`).\n    pub opts: Option<&'static str>,\n    \
         /// The repo whose QML defines it.\n    pub repo: &'static str,\n}\n\n\
         pub const GLOBALS: &[Global] = &[\n",
    );
    for f in fs {
        let k = keyed.get(f.name.as_str());
        s += &format!(
            "    Global {{\n        name: \"{}\",\n        label: \"{}\",\n        key: {},\n        opts: {},\n        repo: \"{}\",\n    }},\n",
            esc(&f.name),
            esc(&f.label),
            some(k.map(|k| k.key.as_str())),
            some(k.and_then(|k| k.opts.as_deref())),
            esc(&f.repo)
        );
    }
    s + "];\n"
}

#[test]
fn globals_match_the_qml_and_the_docs() {
    let r = root();
    let found = qml_globals(&r);
    let running = std::fs::read_to_string(r.join("docs/running.md")).unwrap();
    let keys = running_keys(&running);
    let path = r.join("crates/welcome/src/keys/globals.rs");
    let links = links(&r);
    // An app's QML is a link to its checkout; without it (a clean
    // checkout) only the repos present are compared.
    let present = |repo: &str| {
        repo == "shell" || links.iter().any(|(p, rp)| rp == repo && r.join(p).exists())
    };
    let all_present =
        GLOBALS.iter().all(|g| present(g.repo)) && links.iter().all(|(p, _)| r.join(p).exists());
    if std::env::var_os("SPECTRA_GLOBALS_WRITE").is_some() {
        assert!(all_present, "link the apps' QML first (tools/kit-link)");
        std::fs::write(&path, render(&found, &keys)).unwrap();
        return;
    }
    if all_present {
        let want = render(&found, &keys);
        let have = std::fs::read_to_string(&path).unwrap();
        assert!(
            want == have,
            "keys/globals.rs is stale: run tools/globals/gen"
        );
        return;
    }
    let mut want: Vec<_> = found
        .iter()
        .filter(|f| present(&f.repo))
        .map(|f| (f.name.clone(), f.label.clone()))
        .collect();
    let mut have: Vec<_> = GLOBALS
        .iter()
        .filter(|g| present(g.repo))
        .map(|g| (g.name.to_string(), g.label.to_string()))
        .collect();
    want.sort();
    have.sort();
    assert_eq!(
        want, have,
        "keys/globals.rs is stale: run tools/globals/gen"
    );
}

#[test]
fn reads_shortcuts_and_suggested_keys() {
    let qml = "Item {\n    GlobalShortcut {\n        appid: \"spectra\"\n        name: \"lock\"\n        description: \"Lock the session\"\n    }\n    GlobalShortcut {\n        appid: \"caelestia\"\n        name: \"lock\"\n        description: \"x\"\n    }\n}\n";
    assert_eq!(
        in_file(qml),
        [("lock".to_string(), "Lock the session".to_string())]
    );
    let app = "pragma Singleton\nAppWindowState {\n    shortcut: \"calendar\"\n    description: \"Toggle the calendar\"\n}\n";
    assert_eq!(in_file(app)[0].0, "calendar");
    let md = "- x: hl.bind(\"SUPER + N\", (hl.dsp.global(\"spectra:history\"))) and XF86AudioNext -> spectra:media_next, hl.bind(\"<your key>\", (hl.dsp.global(\"spectra:calendar\")))\n\
              - v: hl.bind(\"XF86AudioRaiseVolume\", (hl.dsp.global(\"spectra:volume_up\")), { locked = true, repeating = true }), XF86AudioLowerVolume -> spectra:volume_down (same flags), XF86AudioMicMute -> spectra:mic_mute ({ locked = true }).\n";
    let got: Vec<_> = running_keys(md)
        .into_iter()
        .map(|s| (s.name, s.key, s.opts))
        .collect();
    let s = |n: &str, k: &str, o: Option<&str>| (n.to_string(), k.to_string(), o.map(String::from));
    let flags = Some("locked = true, repeating = true");
    assert_eq!(
        got,
        [
            s("history", "SUPER + N", None),
            s("media_next", "XF86AudioNext", None),
            s("volume_up", "XF86AudioRaiseVolume", flags),
            s("volume_down", "XF86AudioLowerVolume", flags),
            s("mic_mute", "XF86AudioMicMute", Some("locked = true")),
        ]
    );
}
