# 076 Music: lyrics
Status: done · Source: you (2026-11-21: "we're not done yet with the music player. where is lyrics?") + inferred

**Decision:** the own player shows lyrics for the playing track, time-synced when the source has timings (the playing line highlighted, the view following it, a click on a line seeks there), plain text otherwise.

**Sources, in order (you, 2026-11-21: "get the lyrics from Subsonic like Symfonium does": 1 and 2 are exactly that, the main path; 3 is inferred, opt-in):**
1. **Navidrome** (OpenSubsonic `getLyricsBySongId`): embedded lyrics and `.lrc` / `.txt` files next to the music, synced or plain; several languages possible.
2. Subsonic `getLyrics` (artist + title, plain), for servers without the OpenSubsonic extension.
3. **LRCLIB** (lrclib.net, free, no account, synced lyrics by artist/title/album/duration): off by default, `[music.lyrics] online = true`. It sends artist, title, album and length of the playing track to lrclib.net (that's the privacy cost).
- Fetched by the daemon (library side, cached in the store per track; "none" remembered too), never in logs; while sharing (072 `hidden`) no lyrics show.
- `[music.lyrics] enable = true`, `online = false`, `offset_ms = 0` (a global nudge if timings run early/late).

**Where (mockup `MusicLyrics.dc.html`, variants LY*):** in now playing (NP1 narrow, NP2 wide: NP2 already has a Lyrics tab) and maybe in the media widget for the own player. Picked by you.

**Flaws:** most libraries have few embedded or `.lrc` lyrics, so without `online` many tracks show "No lyrics"; LRCLIB's matches can be wrong for live/remastered versions; the online source leaks what you're listening to to a third party (opt-in).

**Open:** the look (mockup).

**Defaults (inferred, 2026-11-21, all switchable live in the app, overrule any):** LY1, the cover turns into lyrics (`[music.lyrics] look = "cover"`; LY2 "full", LY3 "strip"); the media widget shows the current synced line for the own player (`[media.widget] lyrics = true`). NP2's Lyrics tab is new work (the column had no tabs). Mockup `MusicLyrics.dc.html`.

**Built (2026-11-21, branch music-app; daemon side only, the shell view is separate):**
- Code: `crates/music/src/lyrics/` (`lrc.rs` LRC parser, `server.rs` the OpenSubsonic/Subsonic replies, `lrclib.rs`, `cache.rs` the `lyrics` table, `fetch.rs` sources in order + cache, `serve.rs` one lookup per track), `MusicSource::lyrics` (Subsonic: `getOpenSubsonicExtensions` once, `songLyrics` → `getLyricsBySongId`, else `getLyrics` by artist + title), the worker in `run.rs` (`music_list` kind `lyrics`, prefetch). `[media.widget] lyrics` in `crates/media`.
- Protocol: `music_list` kind `lyrics` + `id` → `music_result.lyrics` `{"synced","source","lines":[{"start","text"}],"lang"}` or `null`; `state.music.lyrics` `{"enable","online","look","offset_ms"}`; `state.media.widget.lyrics` (protocol.md "Music").
- Order: the server's structured lyrics; else (server without `songLyrics`) `getLyrics`; else LRCLIB only with `online`. Several server entries (inferred): synced before plain, then the locale's language (`LC_ALL`/`LC_MESSAGES`/`LANG`, first two letters against the entry's code), then the server's order; the others are stored for later (not served yet).
- Cache (inferred lifetimes): in `music/library.db` beside the library (`CREATE TABLE IF NOT EXISTS`, kept across library schema changes); found: 30 days, then fetched again (the old copy served while that fails); none: 7 days, or at once after `online` is turned on; a lookup where a source failed is not cached (a server that was down is asked again).
- `offset_ms` (inferred sign, as LRC's `[offset:]`): positive shows lines earlier; -60000–60000; applied by the daemon when serving (the cache keeps the source's times), so the shell must not add it again. LRC and OpenSubsonic `offset` are applied at parse time the same way.
- Off (`enable = false`) or `hidden` (sharing): `lyrics: null`, nothing fetched (no prefetch either); hidden during a lookup: the answer is `null`.
- Prefetch: when the player's state shows a new track, the daemon looks it up in the background; a request for a track being looked up waits for that lookup.
- LRCLIB: `https://lrclib.net`, `SPECTRA_LRCLIB_URL` replaces it (hidden, for live checks); the shared transport (User-Agent "Spectra music", no redirects, 30 s); sends artist, title, album, length only; `/api/search` hits more than 3 s off the track's length are skipped, synced first; "instrumental" counts as none. Nothing about tracks or lyrics is logged.
- Checked: unit tests (parser, replies, LRCLIB against a fake, cache, picking, offset; the daemon against the fake server: cached, none remembered, online only when on, server before LRCLIB, hidden, off, errors not cached, prefetch); live with a local Navidrome 0.64.2 (a FLAC with an embedded synced `LYRICS` tag → `server`, synced, 3 lines; one without → `null` (LRCLIB asked, 404 + search); prefetch stored the playing track's row before any request) and a local fake LRCLIB via `SPECTRA_LRCLIB_URL` (→ `lrclib`, synced).
- Not checked: a server with several languages, `.lrc`/`.txt` sidecar files (Navidrome's job), a real Subsonic server without OpenSubsonic, the real lrclib.net (never contacted).
