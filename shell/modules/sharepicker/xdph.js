.pragma library

// xdg-desktop-portal-hyprland's lists for its share picker (123; xdph 1.5.0
// ScreencopyShared.cpp), as the picker gets them in its environment. Pure;
// tests in tools/share-picker-test. The same grammar as crates/share-picker's
// xdph module, which reads only the ids; this side also keeps a window's
// class and title, for the picker's own screen and nothing else (009).
// Malformed input ends a list at the first entry that doesn't parse.

// UTF-8 length of one UTF-16 code unit sequence's character at `i`, and
// how many code units it takes.
function charAt(s, i) {
    const c = s.charCodeAt(i);
    if (c < 0x80)
        return [1, 1];
    if (c < 0x800)
        return [2, 1];
    if (c >= 0xd800 && c < 0xdc00 && i + 1 < s.length)
        return [4, 2];
    return [3, 1];
}

// Takes `<len>:` and then `len` UTF-8 bytes from s.v; null when it can't.
function takeSized(st) {
    const colon = st.v.indexOf(":");
    if (colon <= 0)
        return null;
    const want = Number(st.v.substring(0, colon));
    if (!Number.isInteger(want) || want < 0)
        return null;
    let i = colon + 1, bytes = 0;
    while (bytes < want) {
        if (i >= st.v.length)
            return null;
        const [b, u] = charAt(st.v, i);
        bytes += b;
        i += u;
    }
    if (bytes !== want)
        return null;
    const out = st.v.substring(colon + 1, i);
    st.v = st.v.substring(i);
    return out;
}

function takeUntil(st, sep) {
    const at = st.v.indexOf(sep);
    if (at < 0)
        return null;
    const out = st.v.substring(0, at);
    st.v = st.v.substring(at + sep.length);
    return out;
}

function int(s) {
    if (s === null || !/^-?[0-9]+$/.test(s))
        return null;
    return Number(s);
}

// [{name, x, y, w, h}] from `<len>:<name>:<x>:<y>:<w>:<h>;`.
function outputs(text) {
    const st = {
        v: text ?? ""
    };
    const out = [];
    while (st.v.length > 0) {
        const name = takeSized(st);
        if (name === null || name === "" || !st.v.startsWith(":"))
            break;
        st.v = st.v.substring(1);
        const x = int(takeUntil(st, ":")), y = int(takeUntil(st, ":"));
        const w = int(takeUntil(st, ":")), h = int(takeUntil(st, ";"));
        if (x === null || y === null || w === null || h === null || w <= 0 || h <= 0)
            break;
        out.push({
            name: name,
            x: x,
            y: y,
            w: w,
            h: h
        });
    }
    return out;
}

// A decimal u64 as lower-case hex without 0x (Hyprland's address), by long
// division: the number may not fit a double. "" for 0 or garbage.
function decToHex(dec) {
    if (!/^[0-9]+$/.test(dec ?? ""))
        return "";
    let digits = dec.replace(/^0+/, "").split("").map(Number);
    if (digits.length === 0)
        return "";
    let hex = "";
    while (digits.length > 0) {
        const q = [];
        let rem = 0;
        for (const d of digits) {
            const cur = rem * 10 + d;
            const qd = Math.floor(cur / 16);
            rem = cur % 16;
            if (q.length > 0 || qd > 0)
                q.push(qd);
        }
        hex = "0123456789abcdef"[rem] + hex;
        digits = q;
    }
    return hex;
}

// [{handle, cls, title, address}] from
// `<handle>[HC>]<class>[HT>]<title>[HE>]<address>[HA>]`; address is hex
// without 0x, "" when xdph has none.
function windows(text) {
    const st = {
        v: text ?? ""
    };
    const out = [];
    while (st.v.length > 0) {
        const handle = int(takeUntil(st, "[HC>]"));
        const cls = takeUntil(st, "[HT>]");
        const title = takeUntil(st, "[HE>]");
        const addr = takeUntil(st, "[HA>]");
        if (handle === null || handle < 0 || handle > 4294967295 || cls === null || title === null || addr === null || !/^[0-9]+$/.test(addr))
            break;
        out.push({
            handle: handle,
            cls: cls,
            title: title,
            address: decToHex(addr)
        });
    }
    return out;
}

// [{id, name, outputs}] from `<id>[HN>]<len>:<name>[HM>]<n>:(<len>:<out>)*[HE>]`.
function workspaces(text) {
    const st = {
        v: text ?? ""
    };
    const out = [];
    while (st.v.length > 0) {
        const id = int(takeUntil(st, "[HN>]"));
        if (id === null || id <= 0)
            break;
        const name = takeSized(st);
        if (name === null || !st.v.startsWith("[HM>]"))
            break;
        st.v = st.v.substring(5);
        const n = int(takeUntil(st, ":"));
        if (n === null || n < 0 || n > 64)
            break;
        const outs = [];
        for (let i = 0; i < n; i++) {
            const o = takeSized(st);
            if (o === null)
                break;
            outs.push(o);
        }
        if (outs.length !== n || !st.v.startsWith("[HE>]"))
            break;
        st.v = st.v.substring(5);
        out.push({
            id: id,
            name: name,
            outputs: outs
        });
    }
    return out;
}
