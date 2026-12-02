# 069 Calendar: add, edit, delete in the shell; the calendars sheet
Status: done · Source: you (2026-11-20) + inferred

**Decision:** step 2 of 067. Mockups `docs/designs/mockups/CalendarEdit.dc.html` (ED1–ED4) and `CalendarToggles2.dc.html` (CT5–CT9). You: "CT5 is best, drop rest; for edit I go with your recommendation but I like the rest you proposed too. Build now."

**Showing and hiding calendars: CT5 sheet (you):** a labelled header button ("Calendars", with "3/4" when some are hidden) drops a sheet over the month grid, inside the card. Rows grouped by account: colour square, name, count this month or "read-only", a switch. Right-click a row: "Only this", "Show all", "Open in browser". `[calendar.widget] toggles = "sheet"` (default) | `"chips"` (CT1, kept: the never-drop rule, inferred; it is already built). CT6–CT9 dropped (you).

**Editing (you: the recommendation, the rest too):**
- **ED2 (main):** the event popover gets edit and delete. Edit turns it into a small form in place (title, day, from/to, all day, calendar, location, notes). Delete is at once with an Undo snackbar.
- **ED1:** a quick-add line ("Lunch with Anna tomorrow 13:00 @Café Central #family") read into chips before saving (day, time, place, calendar). Enter adds, Tab opens the full form.
- **ED4:** the full editor sheet behind "More options" in ED1/ED2 (the same fields plus repeat presets for new events only: none, daily, weekly, monthly, yearly). Shows the conflict banner.
- **ED3:** drag on empty week time to create (snaps to 15 min); a small popover takes the title.
- **Repeating events** can't be changed in the shell yet: their popover says "Repeats: edit in Nextcloud" with the open-in-browser button (inferred; an occurrence override is a later step).
- **Read-only calendars** (no write privilege): no edit/delete, not in the calendar picker.

**Data (inferred):**
- Writes go through the daemon (the shell never sees the password). Add: `PUT` with `If-None-Match: *`; edit: `PUT` with `If-Match: <etag>`; delete: `DELETE` with `If-Match`. A 412 is a **conflict**: the shell shows "Changed in Nextcloud": Reload (drop mine) | Overwrite (no If-Match) | Save as copy (create).
- Edits **patch the stored raw iCalendar** (only the changed properties, SEQUENCE+1, DTSTAMP/LAST-MODIFIED), so alarms, attendees and unknown properties survive. The cache keeps each object's raw data, href and ETag.
- **Undo:** the daemon holds a delete for `undo_sec` (default 6, 0-30) before sending it; the event leaves replies at once; `calendar_undo` within that time cancels it. It survives a shell restart; a daemon stop within the window sends it first (inferred).
- **Quick-add parsing** in the daemon (testable): English words (today, tomorrow, weekday names, "next friday", dates 21.11. / 21/11 / 2026-11-21 / "nov 21"), times (13:00, 1pm, 13-14, "for 2h"), `@place`, `#calendar` (by name or id, case-insensitive prefix). Default length 1 h; no time: all day.
- **Default calendar** for new events: `[calendar] default_calendar = "<account>/<id>"`, else the first writable shown one. `[calendar] edit = true` (false: read-only as before).
- After a write the daemon syncs that calendar and pushes as usual; offline writes fail visibly and are not queued.

**Flaws:**
- Repeating events stay read-only in the shell for now.
- Invitations (ATTENDEE/ORGANIZER) edited here don't send iTIP mail; Nextcloud may or may not notify attendees (server-side scheduling). The editor warns on events with attendees (inferred).
- Quick-add parsing is English only.
- The undo window delays the server delete; another device sees the event for up to `undo_sec` longer.

**Open:** none.

**Built (data, 2026-11-20):** daemon side, protocol in `docs/protocol.md` (v1, additive).
- Messages: `calendar_create`, `calendar_update` (`force`, move with `event.account`/`event.calendar`), `calendar_delete` (`series` for a whole repeating event), `calendar_undo` (by the delete's `req`), `calendar_parse`; replies `calendar_write` (`req`, `ok`, `error` kind, `id`, `undo_until`) and `calendar_parsed`, only to the asker. State: `edit`, `undo_sec`, `default`, calendars' `writable`, events' `editable`; widget `toggles = "sheet"` (default) | `"chips"`.
- Config: `[calendar] edit = true`, `undo_sec = 6` (0-30), `default_calendar = "<account>/<id>"` (validated: a configured account).
- `crates/calendar`: `write.rs` (new VEVENTs, patching the raw resource line by line: changed properties only, SEQUENCE+1, DTSTAMP/LAST-MODIFIED; a VTIMEZONE built from chrono-tz for the local zone), `quick.rs` (pure quick-add parser), `writes.rs` (PUT/DELETE jobs, `pending.json`), `dav.rs` PUT/DELETE with `If-Match`/`If-None-Match`, 412 = `conflict`, privileges from `current-user-privilege-set`. The cache already kept href, ETag and raw data per object; it gained `writable` (old files load as writable, no migration).
- Inferred (overrule if wrong): new timed events are written in the local IANA zone (`TZ`, else the system's) with a generated VTIMEZONE, UTC when unknown; a moved event keeps its UID and file name; an update replaces the whole event (fields left out are empty); a quick-add time that already passed today means tomorrow; weekday names include today, `next friday` is that day of next week; `#tags` match writable calendars only, unknown tags stay in the title; held deletes are kept in `calendar/pending.json` (addresses and ETags, no text), sent first when the daemon stops or reloads (it waits up to 5 s, new bus events `FlushHold`/`Flush`), leftovers after a crash at the next start; a held delete that later fails is only logged and the event shows again; `spectra calendar list` marks read-only calendars.
- Checked: unit tests against the fake CalDAV server (create, update, conflict, force, move, refusals, hold/undo/send, flush, leftovers, offline, parse), protocol serde, daemon flush; end to end against a local radicale (temp socket, config, state): create, update (patched resource checked on disk), conflict after a direct PUT, force, delete held then gone, undo, parse, a held delete sent at daemon stop and at config reload.
- Flaws: the `calendar` push and the `calendar_write` reply can arrive in either order; a failed held delete gives the shell no message; quick-add is English only and its date order is day/month.

**Built (shell, 2026-11-20; inferred rulings, overrule any):**
- **Data:** requests carry `req` ("r<n>") with a callback; no daemon → `offline`, no answer in 80 s → `server`. Missing state fields = edit off, so an old daemon shows no edit UI. One thing open per screen (sheet, quick add, editor, drag popover, popover); keyboard and focus grab while any is open, floating and docked; a click outside closes it.
- **CT5:** header button (layers icon, "Calendars" at L, "3/4" while some are hidden); at S the title shortens ("Nov"), Today becomes an icon and the browser button moves to the popover and the sheet's menu. The sheet sits under the switch (S/M, full width) or under the header at the right (L, 400 px), with a dim over the view behind it; per account its sync state; per calendar colour square (a ring while hidden), name, lock when read-only, "N this month", a switch (a click on the row toggles too); right-click/hold: Only this, Show all, Open in Nextcloud. Footer: the sync line alone. Hidden while sharing.
- **ED2:** popover edit, delete, "Nextcloud"; edit = a 360 px form in place (title, day, from–to, all day, calendar, place, notes; More options, Cancel, Save → "Saving…"; "Not saved · why" + Retry; the conflict banner Reload | Overwrite | Save as copy). Delete at once, snackbar with seconds left and Undo. Repeating: "edit in Nextcloud for now" + Delete series (confirm). Read-only: a lock, no buttons.
- **ED1:** "+" opens a line under the header; parsed 250 ms after typing; chips title, day (date picker), time and place (open the editor), calendar (menu); a picked day/calendar wins over the text; Enter adds, Tab opens ED4, Esc closes.
- **ED4:** slides over the card (docked: the calendar section); repeat presets for new events only; Delete event and Nextcloud for existing ones. No reminder or time zone fields (not in the protocol).
- **ED3:** in Week, drag on empty time (15 min snap; a click = 1 h) → a small popover with title, chips, More, Add. Mouse drag no longer scrolls the week there (the wheel does).
- New blocks `Switch`, `CalendarPick`, `CalendarMenu`, `CalendarDatePicker`; Look tokens for the sheet/form sizes. `Field` shows the start of text set from outside.
- **Flaws:** a click outside closes an open form and loses what was typed; the undo countdown is text, not the mocked ring; the S popover form is tight; Tab doesn't scroll the editor; quick-add chips don't underline the matched text; no attendee warning (events carry no attendee data).
- **Not checked by hand:** clicking, typing, Esc order, focus, drag, update/delete/undo through the shell (create and parse were run against the daemon).
