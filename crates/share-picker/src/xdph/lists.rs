//! The three lists xdph passes its picker. Malformed input ends a list at
//! the first entry that doesn't parse (as xdph's own picker does); what came
//! before it stays.

/// `XDPH_OUTPUT_SHARING_LIST`: `<len>:<name>:<x>:<y>:<w>:<h>;` per output,
/// logical position and size.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Output {
    pub name: String,
    pub x: i32,
    pub y: i32,
    pub w: i32,
    pub h: i32,
}

/// `XDPH_WINDOW_SHARING_LIST`: `<handle>[HC>]<class>[HT>]<title>[HE>]<address>[HA>]`
/// per window. `handle` is xdph's own (the low 32 bits of its toplevel
/// handle), `address` Hyprland's window address (0 when xdph has none).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Window {
    pub handle: u32,
    pub address: u64,
}

/// `XDPH_WORKSPACE_SHARING_LIST_V3`:
/// `<id>[HN>]<len>:<name>[HM>]<n>:(<len>:<output>)*[HE>]` per workspace.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Workspace {
    pub id: u64,
    pub name: String,
    pub outputs: Vec<String>,
}

/// Everything xdph offered.
#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct Lists {
    pub outputs: Vec<Output>,
    pub windows: Vec<Window>,
    pub workspaces: Vec<Workspace>,
}

impl Lists {
    /// From the picker's environment (missing variables = empty lists).
    pub fn from_env() -> Lists {
        let var = |k: &str| std::env::var(k).unwrap_or_default();
        Lists {
            outputs: parse_outputs(&var("XDPH_OUTPUT_SHARING_LIST")),
            windows: parse_windows(&var("XDPH_WINDOW_SHARING_LIST")),
            workspaces: parse_workspaces(&var("XDPH_WORKSPACE_SHARING_LIST_V3")),
        }
    }

    pub fn output(&self, name: &str) -> Option<&Output> {
        self.outputs.iter().find(|o| o.name == name)
    }
}

/// Takes `<len>:` and then `len` bytes.
fn take_sized<'a>(s: &mut &'a str) -> Option<&'a str> {
    let (len, rest) = s.split_once(':')?;
    let len: usize = len.parse().ok()?;
    let value = rest.get(..len)?;
    *s = &rest[len..];
    Some(value)
}

fn take_until<'a>(s: &mut &'a str, sep: &str) -> Option<&'a str> {
    let (head, rest) = s.split_once(sep)?;
    *s = rest;
    Some(head)
}

pub fn parse_outputs(mut s: &str) -> Vec<Output> {
    let mut out = Vec::new();
    while !s.is_empty() {
        let Some(o) = (|| {
            let name = take_sized(&mut s)?.to_string();
            s = s.strip_prefix(':')?;
            let x = take_until(&mut s, ":")?.parse().ok()?;
            let y = take_until(&mut s, ":")?.parse().ok()?;
            let w: i32 = take_until(&mut s, ":")?.parse().ok()?;
            let h: i32 = take_until(&mut s, ";")?.parse().ok()?;
            (!name.is_empty() && w > 0 && h > 0).then_some(Output { name, x, y, w, h })
        })() else {
            break;
        };
        out.push(o);
    }
    out
}

pub fn parse_windows(mut s: &str) -> Vec<Window> {
    let mut out = Vec::new();
    while !s.is_empty() {
        let Some(w) = (|| {
            let handle = take_until(&mut s, "[HC>]")?.parse().ok()?;
            // Class and title: stepped over, never kept.
            take_until(&mut s, "[HT>]")?;
            take_until(&mut s, "[HE>]")?;
            let address = take_until(&mut s, "[HA>]")?.parse().ok()?;
            Some(Window { handle, address })
        })() else {
            break;
        };
        out.push(w);
    }
    out
}

pub fn parse_workspaces(mut s: &str) -> Vec<Workspace> {
    let mut out = Vec::new();
    while !s.is_empty() {
        let Some(w) = (|| {
            let id: u64 = take_until(&mut s, "[HN>]")?.parse().ok()?;
            let name = take_sized(&mut s)?.to_string();
            s = s.strip_prefix("[HM>]")?;
            let n: usize = take_until(&mut s, ":")?.parse().ok()?;
            let mut outputs = Vec::new();
            for _ in 0..n.min(64) {
                outputs.push(take_sized(&mut s)?.to_string());
            }
            s = s.strip_prefix("[HE>]")?;
            (id != 0).then_some(Workspace { id, name, outputs })
        })() else {
            break;
        };
        out.push(w);
    }
    out
}
