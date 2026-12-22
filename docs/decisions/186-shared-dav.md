# 186 Shared DAV code: `spectra-dav` in the kit, CalDAV and CardDAV on it
Status: accepted (you, 2026-12-22; built: kit `dav` and `dav-sync`, calendar `dav`, contacts `app`) · Source: you ("i still want code reusage dav code so we need some refactoring then"; contacts option A, its own app) + inferred (the split, the names)

**Decision:** The WebDAV part of Calendar's CalDAV client moves into a kit crate `spectra-dav`, so the Contacts app (contacts C1) and Calendar use one client:
- **In the kit:** the transport port and its ureq adapter (`system_transport(user_agent)`), the multistatus reader and namespaces, `Dav` (same-origin redirects, PROPFIND, REPORT, PUT/DELETE with ETag preconditions, `writable`), discovery per `Service::{CalDav, CardDav}` (current-user-principal, else `.well-known/caldav|carddav`, then the home set), URL and principal helpers, `DavError` (kinds only). Feature `fake`: the fake DAV server the apps' tests use (objects with ETags; the REPORT answers in the asked service's data property). Feature `login-v2`: the transport as Login Flow v2's port (the flow itself was already in `spectra-accounts`).
- **In the apps:** what the collections hold and the requests only one app makes: Calendar keeps the calendar list (component set, colours, sharing properties), the time-range calendar-query, iCalendar and its fake Nextcloud homes; Contacts gets the address-book list, vCard and groups.
- **No behaviour change for Calendar:** same requests, error kinds (`NoHome(CalDav)` is still `no_calendars`), messages and user agent; its tests (114 + 37, the 9 transport and XML tests moved to the kit's 18) and its live check against a local radicale pass.
- **Added with Contacts (kit `dav-sync`):** `Dav::sync_collection` (RFC 6578; `None` when the server forgot the token), `Dav::etags` (the listing fallback) and `Dav::multiget` (address-book or calendar multiget), the fake server answering them. The address-book listing and vCard stay in Contacts (the kit keeps transport only).

**Why:** two apps need the same discovery, auth, redirects and ETag handling; a second copy would drift (the privacy and same-origin rules live in it).

**Flaws:**
- Every kit change costs a kit push plus a pin move in Calendar and Contacts; Calendar now waits on the kit for a DAV fix.
- Calendar's `Dav` is a thin wrapper (CalDAV methods over the kit's client): one more layer to read.
- The Nextcloud app (`nextcloud` repo) has its own small WebDAV code for files (PROPFIND `oc:fileid`, versions); not moved now, it could use the kit's client later.
- The fake decides CalDAV or CardDAV from the REPORT body, a shortcut a real server doesn't take.

**Open:**
- Whether Calendar moves from ctag + time-range queries to sync-collection once the kit has it (fewer bytes on big calendars).
- The Nextcloud app on `spectra-dav` (inferred: later, when it is touched anyway).
