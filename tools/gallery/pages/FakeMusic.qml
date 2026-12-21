pragma Singleton

import Quickshell
import QtQuick
import "../shell/modules/music"

// Fake music data for the gallery, shaped like docs/protocol.md's
// music contract: state.music, the lists `music_list` answers, covers as
// cached file paths (tools/gallery/icons/covers). All names invented, as in
// the mockup. use(opts) puts it into the Music singleton:
//   opts.status, opts.error, opts.hidden, opts.place, opts.home_look,
//   opts.player (false: nothing loaded), opts.player_error (a player_error
//   kind: mpv not running; status error, error player, nothing plays),
//   opts.lyrics ("synced" (default) | "plain" | "none"), opts.layout
//   (fake saved layouts: {place: layout}, see MusicLayout), opts.autoplay
//   (true queues three suggestions after the queue; false: autoplay off),
//   opts.spoken ("book" | "episode" plays one; an
//   Audiobookshelf account beside the music one), opts.abs (that account,
//   nothing spoken playing)
Singleton {
    id: root

    readonly property string dir: Quickshell.shellDir + "/icons/covers/"
    function cover(n) {
        return dir + "c" + n + ".png";
    }

    readonly property var albums: [al("al-1", "Glass Harbour", "Low Tide Choir", "ar-1", 2025, 9, 2580, 1, true, 14), al("al-2", "Paper Satellites", "Mira Calder", "ar-2", 2024, 11, 2900, 2, false, 6), al("al-3", "Small Hours Radio", "Otis Varga Trio", "ar-3", 2023, 8, 2410, 3, false, 3), al("al-4", "Concrete Bloom", "Pale Cartographers", "ar-4", 2025, 10, 2700, 4, false, 2), al("al-5", "Hollow Orchard", "Saskia Ren", "ar-5", 2022, 12, 3100, 5, true, 9), al("al-6", "Afterimage", "Kalle Brandt", "ar-6", 2021, 9, 2250, 6, true, 4), al("al-7", "Velvet Arithmetic", "Juno & the Fathoms", "ar-7", 2025, 10, 2640, 7, true, 1), al("al-8", "Slow Weather", "Ida Morrow", "ar-8", 2020, 7, 1980, 8, false, 0), al("al-9", "Northbound Static", "The Quiet Engines", "ar-9", 2025, 11, 3020, 5, false, 0), al("al-10", "Lumen Drift", "Northern Arc", "ar-10", 2024, 6, 1800, 2, false, 0), al("al-11", "Copper Sun Motel", "The Dunewalkers", "ar-11", 2025, 12, 2990, 7, false, 0), al("al-12", "Kites Over Linz", "Fennel Lake", "ar-12", 2023, 9, 2300, null, false, 0)]
    // Low Tide Choir's releases: some with the daemon's `release`,
    // the rest guessed (songs; another album artist: appears on).
    readonly property var artistAlbums: [Object.assign({}, albums[0], {
            release: "album"
        }), al("al-20", "Undertow", "Low Tide Choir", "ar-1", 2022, 10, 2500, 4, false, 3), Object.assign(al("al-21", "Salt EP", "Low Tide Choir", "ar-1", 2024, 5, 1200, 6, false, 2), {
            release: "ep"
        }), al("al-22", "Lanterns (Radio Edit)", "Low Tide Choir", "ar-1", 2025, 2, 420, 1, false, 5), al("al-23", "Ferry Lights", "Low Tide Choir", "ar-1", 2023, 1, 240, 8, false, 1), Object.assign(al("al-24", "Live at the Pier", "Low Tide Choir", "ar-1", 2024, 14, 4100, 3, false, 0), {
            release: "live"
        }), Object.assign(al("al-25", "Harbour Lights, Vol. 2", "Various Artists", "ar-30", 2021, 18, 4300, 7, false, 0), {
            release: "compilation"
        }), al("al-26", "Coastline Sessions", "Fennel Lake", "ar-12", 2023, 11, 2700, 2, false, 0)]
    function al(id, name, artist, artistId, year, songs, duration, c, starred, plays) {
        return {
            kind: "album",
            id: id,
            name: name,
            artist: artist,
            artist_id: artistId,
            year: year,
            songs: songs,
            duration: duration,
            cover: c === null ? null : cover(c),
            starred: starred,
            play_count: plays
        };
    }

    readonly property var glassTracks: [tr("tr-1", "Undertow Bells", 1, 238, false), tr("tr-2", "Lanterns in the Shallows", 2, 287, true), tr("tr-3", "Salt on the Wires", 3, 201, false), tr("tr-4", "Ferryman's Waltz", 4, 302, false), tr("tr-5", "Glass Harbour", 5, 374, false), tr("tr-6", "Night Pilots", 6, 220, false), tr("tr-7", "Low Light Signal", 7, 249, false), tr("tr-8", "Driftwood Choir", 8, 273, false), tr("tr-9", "The Last Ferry", 9, 421, false)]
    // A two-disc album with disc subtitles.
    readonly property var discAlbum: Object.assign(al("al-2d", "Tides and Harbours", "Low Tide Choir", "ar-1", 2024, 7, 2140, 3, false, 2), {
        discs: [
            {
                disc: 1,
                title: "Harbour Side"
            },
            {
                disc: 2,
                title: "Open Water"
            }
        ]
    })
    readonly property var discTracks: [dt("dt-1", "Tide Tables", 1, 1, 238), dt("dt-2", "Lanterns in the Shallows", 1, 2, 287), dt("dt-3", "Salt on the Wires", 1, 3, 201), dt("dt-4", "Ferryman's Waltz", 1, 4, 302), dt("dt-5", "Glass Harbour", 2, 1, 374), dt("dt-6", "Night Pilots", 2, 2, 220), dt("dt-7", "The Last Ferry", 2, 3, 421)]
    function dt(id, title, disc, n, duration) {
        return Object.assign(tr(id, title, n, duration, false), {
            disc: disc,
            album: "Tides and Harbours",
            album_id: "al-2d"
        });
    }
    function tr(id, title, n, duration, starred) {
        return {
            kind: "track",
            id: id,
            title: title,
            artist: "Low Tide Choir",
            artist_id: "ar-1",
            album: "Glass Harbour",
            album_id: "al-1",
            track: n,
            disc: 1,
            year: 2025,
            duration: duration,
            cover: cover(1),
            starred: starred
        };
    }
    readonly property var orbit: ({
            kind: "track",
            id: "tr-20",
            title: "Orbit for Two",
            artist: "Mira Calder",
            artist_id: "ar-2",
            album: "Paper Satellites",
            album_id: "al-2",
            track: 3,
            disc: 1,
            year: 2024,
            duration: 235,
            cover: cover(2),
            starred: false
        })
    // The queue: the album from track 2, "Orbit for Two" played next.
    readonly property var queue: [glassTracks[1], glassTracks[2], orbit].concat(glassTracks.slice(3))
    // Autoplay's suggestions (opts.autoplay): queued after it, marked.
    readonly property var autoTracks: [
        {
            kind: "track",
            id: "tr-30",
            title: "Tidewater Hymn",
            artist: "Saskia Ren",
            artist_id: "ar-5",
            album: "Hollow Orchard",
            album_id: "al-5",
            track: 4,
            disc: 1,
            year: 2022,
            duration: 262,
            cover: cover(5),
            starred: false,
            auto: true
        },
        {
            kind: "track",
            id: "tr-31",
            title: "Static Lullaby",
            artist: "The Quiet Engines",
            artist_id: "ar-9",
            album: "Northbound Static",
            album_id: "al-9",
            track: 2,
            disc: 1,
            year: 2025,
            duration: 244,
            cover: cover(5),
            starred: false,
            auto: true
        },
        {
            kind: "track",
            id: "tr-32",
            title: "Midnight Ferry Song",
            artist: "Ida Morrow",
            artist_id: "ar-8",
            album: "Slow Weather",
            album_id: "al-8",
            track: 6,
            disc: 1,
            year: 2020,
            duration: 318,
            cover: cover(8),
            starred: false,
            auto: true
        }
    ]
    property var liveQueue: queue

    readonly property var artists: [
        {
            kind: "artist",
            id: "ar-9",
            name: "Fennel Lake",
            albums: 2,
            cover: null,
            starred: false
        },
        {
            kind: "artist",
            id: "ar-6",
            name: "Kalle Brandt",
            albums: 1,
            cover: cover(6),
            starred: false
        },
        {
            kind: "artist",
            id: "ar-1",
            name: "Low Tide Choir",
            albums: 3,
            cover: cover(1),
            starred: true
        },
        {
            kind: "artist",
            id: "ar-2",
            name: "Mira Calder",
            albums: 2,
            cover: cover(2),
            starred: false
        },
        {
            kind: "artist",
            id: "ar-3",
            name: "Otis Varga Trio",
            albums: 4,
            cover: cover(3),
            starred: false
        },
        {
            kind: "artist",
            id: "ar-5",
            name: "Saskia Ren",
            albums: 1,
            cover: cover(5),
            starred: false
        }
    ]
    readonly property var playlists: [
        {
            kind: "playlist",
            id: "pl-1",
            name: "Sunday Slow",
            songs: 24,
            duration: 5820,
            cover: cover(8),
            owner: "alice"
        },
        {
            kind: "playlist",
            id: "pl-2",
            name: "Night Drive",
            songs: 41,
            duration: 9400,
            cover: cover(3),
            owner: "alice"
        },
        {
            kind: "playlist",
            id: "pl-3",
            name: "Focus",
            songs: 18,
            duration: 4100,
            cover: null,
            owner: "anna"
        }
    ]

    readonly property var genres: [
        {
            kind: "genre",
            id: "Ambient",
            name: "Ambient",
            albums: 14,
            songs: 160
        },
        {
            kind: "genre",
            id: "Folk",
            name: "Folk",
            albums: 9,
            songs: 101
        },
        {
            kind: "genre",
            id: "Indie",
            name: "Indie",
            albums: 31,
            songs: 344
        },
        {
            kind: "genre",
            id: "Jazz",
            name: "Jazz",
            albums: 6,
            songs: 58
        }
    ]
    readonly property var morePlaylists: playlists.concat([
        {
            kind: "playlist",
            id: "pl-4",
            name: "Running 170 bpm",
            songs: 44,
            duration: 9900,
            cover: cover(7),
            owner: "alice"
        },
        {
            kind: "playlist",
            id: "pl-5",
            name: "Old Favourites",
            songs: 112,
            duration: 25000,
            cover: cover(2),
            owner: "alice"
        }
    ])
    // The playing track's lyrics at 1:49 (the 6th line current).
    readonly property var lyricLines: ["We hung our lanterns on the pier", "And watched the water learn their names", "The tide came in without a sound", "It took the light but not the flames", "", "Hold the rope, the boat is drifting", "Every harbour knows the way", "Low and slow, the shallows shifting", "Carry what the night won't say", "We were young and salt-eyed, singing", "Counting buoys like falling stars", "Half the town was still believing", "All the sea was ever ours"]
    property string lyricsMode: "synced"
    function lyrics() {
        if (lyricsMode === "none")
            return null;
        const synced = lyricsMode === "synced";
        return {
            synced: synced,
            source: synced ? "server" : "server_plain",
            lang: null,
            lines: lyricLines.map((t, i) => ({
                        start: synced ? 60000 + i * 9000 : null,
                        text: t
                    }))
        };
    }

    // Every field of a music_result (Music.list adds req, ok, error, kind).
    function reply(kind, args) {
        return Object.assign({
            title: null,
            head: null,
            items: [],
            total: null,
            more: false,
            index: null
        }, body(kind, args));
    }
    function body(kind, args) {
        const spoken = FakeSpoken.body(kind, args);
        if (spoken !== null)
            return spoken;
        if (kind === "lyrics")
            return {
                lyrics: lyrics()
            };
        if (kind === "songs")
            return {
                items: queue.concat(glassTracks.slice(0, 3)).slice(0, args.size ?? 40)
            };
        if (kind === "genres")
            return {
                items: genres
            };
        if (kind === "home")
            return {
                items: ["recent", "newest", "starred", "random"].map((s, i) => ({
                            shelf: s,
                            items: rotate(i * 3)
                        }))
            };
        if (kind === "albums" && args.genre)
            return {
                items: rotate(4).slice(0, 7)
            };
        if (kind === "albums")
            return {
                items: args.sort === "starred" ? albums.filter(a => a.starred) : rotate(args.sort === "recent" ? 0 : 8),
                more: false
            };
        if (kind === "album" && args.id === "al-2d")
            return {
                title: "Tides and Harbours",
                head: discAlbum,
                items: discTracks
            };
        if (kind === "album")
            return {
                title: "Glass Harbour",
                head: albums[0],
                items: glassTracks
            };
        if (kind === "artist")
            return {
                title: "Low Tide Choir",
                head: artists[2],
                items: artistAlbums
            };
        if (kind === "artists")
            return {
                items: artists
            };
        if (kind === "playlists")
            return {
                items: morePlaylists
            };
        if (kind === "playlist")
            return {
                title: "Sunday Slow",
                head: playlists[0],
                items: queue
            };
        if (kind === "search")
            return {
                items: [artists[2], albums[0], glassTracks[1], glassTracks[4], orbit]
            };
        if (kind === "queue")
            return {
                items: liveQueue,
                index: 0
            };
        return {
            items: []
        };
    }
    function rotate(n) {
        return albums.slice(n).concat(albums.slice(0, n));
    }

    readonly property real clock: 1795000000000

    function info(opts) {
        const o = opts ?? {};
        // The service hides titles while sharing (FakeServices); a page may ask for it.
        const hidden = o.hidden ?? FakeServices.musicHidden;
        // Hidden: only id, duration and starred; text "", ids and numbers null.
        const spoken = o.spoken === "bare" ? FakeSpoken.bareTrack : o.spoken === "book" ? FakeSpoken.bookTrack : o.spoken === "episode" ? FakeSpoken.episodeTrack : null;
        const t = spoken !== null ? spoken : hidden ? Object.assign({}, glassTracks[1], {
            title: "",
            artist: "",
            artist_id: null,
            album: "",
            album_id: null,
            track: null,
            disc: null,
            year: null,
            cover: null
        }) : glassTracks[1];
        return {
            enable: true,
            place: o.place ?? "float",
            position: "right",
            monitor: "main",
            monitors: [],
            home: ["recent", "newest", "starred", "random"],
            home_look: o.home_look ?? "shelves",
            status: o.player_error ? "error" : (o.status ?? "ok"),
            error: o.player_error ? "player" : (o.error ?? null),
            player_error: o.player_error ?? null,
            shuffle_button: o.shuffle_button === true,
            server: {
                name: "navidrome",
                version: "0.55.2",
                open_subsonic: true
            },
            hidden: hidden,
            lyrics: {
                enable: true,
                online: false,
                look: "cover",
                offset_ms: 0
            },
            library: o.library ?? {
                status: "ok",
                synced_at: clock - 600000,
                albums: 412,
                artists: 120,
                tracks: 5230
            },
            accounts: o.accounts ?? (o.spoken || o.abs ? FakeSpoken.accounts : FakeSpoken.accounts.slice(0, 1)),
            // A sign-in the service runs (opts.signin).
            signin: o.signin ?? null,
            // The last connection test (opts.check).
            check: o.check ?? null,
            player: o.player === false ? null : {
                playing: !o.player_error,
                position: o.spoken === "bare" ? 1200 : o.spoken === "book" ? 18527 : o.spoken === "episode" ? 1740 : 109,
                position_at: clock,
                duration: spoken !== null ? spoken.duration : 287,
                volume: 64,
                shuffle: false,
                repeat: "all",
                queue_rev: 1,
                index: 0,
                count: liveQueue.length,
                track: t
            },
            autoplay: {
                on: o.autoplay !== false,
                enable: true,
                history: 50,
                source: "subsonic"
            },
            // The explicit filter and spaces (opts.spokenInfo), else none.
            spoken: o.spokenInfo ?? {}
        };
    }

    function use(opts) {
        liveQueue = opts?.spoken === "bare" ? [FakeSpoken.bareTrack, FakeSpoken.bareEpisodeTrack, FakeSpoken.bookTrack] : opts?.spoken === "book" ? [FakeSpoken.bookTrack] : opts?.spoken === "episode" ? [FakeSpoken.episodeTrack].concat(FakeSpoken.harbourEpisodes.slice(3, 4)) : opts?.autoplay ? queue.concat(autoTracks) : queue;
        lyricsMode = opts?.lyrics ?? "synced";
        MusicLayout.fake = opts?.layout ?? {};
        Music.fakeClock = clock;
        Music.fakeSource = (kind, args) => root.reply(kind, args);
        Music.fakeInfo = info(opts);
        Music.queue = liveQueue;
        Music.queueIndex = 0;
        // The queue was started from Sunday Slow (the sidebar marks it).
        Music.playingFrom = {
            kind: "playlist",
            id: "pl-1"
        };
        MusicSearchHistory.fake = opts?.searches ?? ["low tide choir", "glass harbour", "night pilots", "mira", "ambient"];
        MusicLyrics.byId = {};
        MusicLyrics.order = [];
        MusicLyrics.fetch();
    }
    // A layout over the defaults (MusicLayout's keys), for opts.layout.
    function layout(patch) {
        return Object.assign({
            nav: "sidebar",
            nowPlaying: "panel",
            home: homeSections
        }, patch ?? {});
    }
    // Home as in the mockup: a shelf, a list of songs, a playlist, a grid.
    readonly property var homeSections: [
        {
            id: "h1",
            kind: "recent",
            look: "shelf",
            size: "m",
            rows: 1,
            count: 20
        },
        {
            id: "h2",
            kind: "top_songs",
            look: "list",
            size: "m",
            rows: 1,
            count: 6
        },
        {
            id: "h3",
            kind: "playlist",
            look: "playlist-hero",
            size: "m",
            rows: 1,
            count: 4,
            source: "pl-1",
            sourceName: "Sunday Slow"
        },
        {
            id: "h4",
            kind: "newest",
            look: "grid",
            size: "s",
            rows: 2,
            count: 20
        }
    ]
}
