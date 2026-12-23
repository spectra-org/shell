# 188 Shared file chooser: `spectra-portal` in the kit, Connect and Mail on it
Status: accepted (you, 2026-12-23; built: kit `portal`, connect `portal`, mail `portal`) · Source: you ("i thought we have reusable code here, why do you reinvent it everywhere and worsen it") + inferred (the crate, its shape)

**Decision:** The XDG portal's FileChooser client moves into a kit crate `spectra-portal`, so Connect (`send_pick`) and Mail (attach, save) use one copy:
- **In the kit:** `chooser::pick(conn, ask)` (`Kind::Open` several files, `Kind::Folder`, `Kind::Save { name }`; `folder`, `parent`, modal; the Request/`Response` flow with the match rule before the call), `Picked::{Uris, Cancelled}`, `Error::{NoPortal, NoChooser, Failed}` (`unavailable()`: an app shows its own dialog), `uri::path` (`file://` to a path, percent-decoded). Feature `fake`: `FakePortal` (answers URIs, cancel, failure or never; records each call) and `private_bus()`.
- **In the apps:** what they do with the answer: Connect sends the URIs to kdeconnectd and words the errors (the kit's `Display`); Mail keeps its `Chooser` port and the `Portal` adapter, which maps its `Ask` to the kit's and URIs to paths, `unavailable` to its Qt-dialog fallback.
- **No behaviour change:** same calls and options as before (Connect's `OpenFile` now names its token `spectra_<pid>_<n>`, not `spectra_connect_…`); both apps' tests pass against the kit's fake.

**Why:** two apps had the same D-Bus flow, error mapping and fake; a third (any app that saves a file) would copy it again.

**Flaws:**
- Every chooser fix costs a kit release plus two pin moves.
- `private_bus()` now exists in the kit four times (qsapp's and secret's tests, this `fake`, and Connect's kdeconnect fake): only this one is public.
- Files' own portal *backend* (`files-service/src/portal`) is the other side of the same interface and stays apart (it serves, not calls).

**Open:**
- The kit's qsapp and secret tests and Connect's kdeconnect fake on `spectra_portal::fake::private_bus` (inferred: when touched; it would make the test bus one copy).
