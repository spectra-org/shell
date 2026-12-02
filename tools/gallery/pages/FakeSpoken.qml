pragma Singleton

import Quickshell
import QtQuick

// Fake podcasts and audiobooks for the gallery, shaped like
// docs/protocol.md's spoken items (`book`, `show`, `episode`), as in the
// MusicSpoken mockup (invented names). FakeMusic answers the spoken
// `music_list` kinds from here.
Singleton {
    id: root

    readonly property string dir: Quickshell.shellDir + "/icons/covers/"
    function cover(n) {
        return dir + "c" + n + ".png";
    }
    readonly property real clock: 1795000000000

    function prog(pos, dur, fin, ago) {
        return {
            position: pos,
            duration: dur,
            finished: fin,
            updated: clock - ago * 60000
        };
    }
    // Each chapter its own length (never one length for all).
    function ch(titles, len) {
        let t = 0;
        return titles.map((x, i) => {
            const l = len + ((i * 397) % 900) - 450;
            const c = {
                title: x,
                start: t,
                end: t + l
            };
            t += l;
            return c;
        });
    }
    readonly property var chapterTitles: ["Prologue", "The Chart Room", "Penmarrow", "The Guild Hall", "A Debt in Ink", "Leaving Penmarrow", "The Lighthouse Keeper", "Low Water at Saltmarsh", "What the Soundings Said", "The Drowned Beacon", "Fog Bells", "The Pilot's Map", "Shoal Lights", "A Ledger of Tides", "The Harbour Master", "Northbound", "Kelp and Iron", "The Beacon Lit", "Saltmarsh Again", "Charts and Debts", "The Last Sounding", "Home Water", "Epilogue", "Afterword"]
    readonly property var daughter: book("abs:b1", "The Cartographer's Daughter", ["Elsbeth Marrow"], ["Tom Avery"], "Saltmarsh Chronicles", "2", 42480, 3, prog(17830, 42480, false, 300), 2024, ch(chapterTitles, 1770))
    function book(id, title, authors, narrators, series, pos, dur, c, p, year, chapters) {
        return {
            kind: "book",
            id: id,
            account: "abs",
            title: title,
            authors: authors,
            narrators: narrators,
            series: series,
            series_pos: pos,
            description: "Ysolde Penhale inherits her father's unfinished chart of the Saltmarsh coast, and with it a debt to the harbour guild. To pay it she must sail the channels he never came back from.",
            year: year,
            added: clock - parseInt(id.slice(5)) * 5 * 86400000,
            duration: dur,
            cover: c === null ? null : cover(c),
            chapters: chapters ?? [],
            progress: p
        };
    }
    readonly property var books: [daughter, book("abs:b2", "Iron Bells of Ostrava", ["Pavel Lind"], ["Ola Brekke"], "Ostrava Trilogy", "1", 48000, null, null, 2023), book("abs:b3", "A Field Guide to Small Gods", ["Ruth Okafor-Lane"], ["Mei Sato"], null, null, 41000, 7, prog(8460, 41000, false, 1400), 2022), book("abs:b4", "Moths of the Upper Valley", ["Henrik Sæther"], [], null, null, 30000, 6, prog(30000, 30000, true, 9000), 2021), book("abs:b5", "Winter at Kessel Station", ["Dana Whitcombe"], ["Ines Moreau"], "The Kessel Cycle", "3", 36000, 5, prog(32100, 36000, false, 2900), 2025), book("abs:b6", "The Clockmaker's Ledger", ["Ana Ferreira"], [], null, null, 39000, 2, prog(22200, 39000, false, 6000), 2020), book("abs:b7", "Saltmarsh, Book 3: The Tidewright", ["Elsbeth Marrow"], ["Tom Avery"], "Saltmarsh Chronicles", "3", 43680, 8, null, 2025), book("abs:b8", "Nine Nights on the Night Train", ["Theo Brannigan"], [], null, null, 27840, null, null, 2019), book("abs:b9", "The Salt Road", ["Elsbeth Marrow"], ["Tom Avery"], "Saltmarsh Chronicles", "1", 39600, 6, prog(39600, 39600, true, 60000), 2022),
        // A place between two, one without a place (last).
        book("abs:b10", "The Ferryman (a Saltmarsh novella)", ["Elsbeth Marrow"], ["Tom Avery"], "Saltmarsh Chronicles", "2.5", 9000, null, null, 2025), book("abs:b11", "Tales from the Saltmarsh", ["Elsbeth Marrow"], [], "Saltmarsh Chronicles", null, 12000, null, null, 2025)]

    readonly property var harbour: ({
            kind: "show",
            id: "abs:s1",
            account: "abs",
            title: "The Slow Harbour Hour",
            author: "Ferris Quay & Nell Amundsen",
            description: "Two retired harbour pilots talk about tides, ships, weather and the people who keep ports running. New episodes every Thursday.",
            episodes: 148,
            cover: cover(5),
            new_episodes: 3,
            added: clock,
            latest: clock - 2 * 86400000
        })
    readonly property var shows: [harbour,
        {
            kind: "show",
            id: "abs:s2",
            account: "abs",
            title: "Loose Bolts",
            author: "Mara & Dev",
            description: "",
            episodes: 61,
            cover: cover(3),
            new_episodes: 1,
            added: clock,
            latest: clock - 3 * 86400000
        },
        {
            kind: "show",
            id: "abs:s3",
            account: "abs",
            title: "Field Notes from Nowhere",
            author: "Ana Ruiz",
            description: "",
            episodes: 23,
            cover: null,
            new_episodes: 0,
            added: clock,
            latest: clock - 40 * 86400000
        }
    ]
    function ep(n, title, days, min, p, desc) {
        return {
            kind: "episode",
            id: "abs:s1~e" + n,
            account: "abs",
            show_id: "abs:s1",
            show: "The Slow Harbour Hour",
            title: n + " · " + title,
            description: desc,
            episode: String(n),
            published: clock - days * 86400000,
            duration: min * 60,
            cover: cover(5),
            progress: p
        };
    }
    readonly property var harbourEpisodes: [ep(148, "Fog season at the mouth of the river", 2, 58, null, "Radar, horns and the old trick of listening for the breakwater."), ep(147, "Letters from a lighthouse relief keeper", 9, 64, null, "A listener reads her grandmother's logbook from the winter of 1961."), ep(146, "Why container ships sound like whales", 16, 52, prog(1740, 3120, false, 60), "Hull noise, propeller cavitation and a marine biologist who records both."), ep(145, "Bonus: questions from the quay", 21, 21, null, "Your questions about knots, buoys and what a pilot ladder really is."), ep(144, "The tug that saved a cathedral", 23, 47, prog(2820, 2820, true, 9000), "A story from 1953, told by the tug master's son."), ep(143, "Salt, rust and paint", 30, 55, prog(3300, 3300, true, 20000), "Why every harbour has its own colour.")]
    // Counts from the books, as the store does.
    function st(b) {
        return !b.progress ? "new" : b.progress.finished ? "played" : b.progress.position > 0 ? "in_progress" : "new";
    }
    function counts(g, v) {
        return Object.assign(g, {
            books: v.length,
            finished: v.filter(b => st(b) === "played").length,
            in_progress: v.filter(b => st(b) === "in_progress").length,
            duration: v.reduce((s, b) => s + b.duration, 0)
        });
    }
    function seriesBooks(name) {
        return books.filter(b => b.series === name).sort((a, b) => (a.series_pos === null) - (b.series_pos === null) || parseFloat(a.series_pos) - parseFloat(b.series_pos));
    }
    function mkSeries(i, name, desc) {
        const v = seriesBooks(name);
        return counts({
            kind: "series",
            id: "abs:se" + i,
            account: "abs",
            name: name,
            description: desc,
            cover: v.find(b => b.cover)?.cover ?? null,
            front: v.slice(0, 3).map(b => b.id)
        }, v);
    }
    readonly property var authorNames: ["Ana Ferreira", "Dana Whitcombe", "Elsbeth Marrow", "Henrik Sæther", "Pavel Lind", "Ruth Okafor-Lane", "Theo Brannigan"]
    readonly property var authors: authorNames.map((n, i) => counts({
            kind: "author",
            id: "abs:au" + i,
            account: "abs",
            name: n,
            description: i === 2 ? "Elsbeth Marrow writes slow coastal novels about families, salt and the sea. She lives on the Cornish coast and reads two of her books herself." : null,
            cover: i === 2 ? cover(1) : i === 5 ? cover(7) : null
        }, books.filter(b => b.authors.includes(n))))
    readonly property var saltmarsh: Object.assign(mkSeries(1, "Saltmarsh Chronicles", "Three generations of the Penhale family and the coast that keeps them."), {
        by_hand: true
    })
    readonly property var seriesList: [saltmarsh, mkSeries(2, "The Kessel Cycle", null), mkSeries(3, "Ostrava Trilogy", null)]
    readonly property var favourites: counts({
        kind: "collection",
        id: "abs:co1",
        account: "abs",
        name: "Favourites",
        description: "The ones to read again.",
        playlist: false,
        media: "audiobook",
        cover: cover(2),
        front: ["abs:b6", "abs:b1", "abs:b4"]
    }, [books[5], books[0], books[3]])
    readonly property var collections: [favourites, counts({
            kind: "collection",
            id: "abs:co2",
            account: "abs",
            name: "Road trip",
            description: null,
            playlist: true,
            media: "audiobook",
            cover: null,
            front: ["abs:b2", "abs:b8"]
        }, [books[1], books[7]])]
    readonly property var bridges: ({
            kind: "episode",
            id: "abs:s2~e9",
            account: "abs",
            show_id: "abs:s2",
            show: "Loose Bolts",
            title: "Bridges that hum in the wind",
            description: "",
            published: clock - 4 * 86400000,
            duration: 2460,
            cover: cover(3),
            progress: null
        })

    function body(kind, args) {
        // A space: the separate library's books.
        if (kind === "books" && args.library)
            return {
                items: books.slice(5, 8)
            };
        if (kind === "books") {
            let v = books;
            if (args.author)
                v = v.filter(b => b.authors.includes(args.author));
            if (args.series)
                v = v.filter(b => b.series === args.series);
            return {
                items: v
            };
        }
        if (kind === "book")
            return {
                title: null,
                head: books.find(b => b.id === args.id) ?? daughter,
                items: []
            };
        // Authors with images and descriptions, series with their finished
        // count, collections.
        if (kind === "book_authors")
            return {
                items: authors
            };
        if (kind === "book_series")
            return {
                items: seriesList
            };
        if (kind === "book_collections")
            return {
                items: collections
            };
        if (kind === "author") {
            const a = authors.find(x => x.id === args.id || x.name === args.author) ?? authors[2];
            const v = books.filter(b => b.authors.includes(a.name));
            return {
                head: a,
                items: v.concat(seriesList.filter(s => v.some(b => b.series === s.name)))
            };
        }
        if (kind === "series") {
            const s = seriesList.find(x => x.id === args.id || x.name === args.series) ?? saltmarsh;
            return {
                head: s,
                items: seriesBooks(s.name)
            };
        }
        if (kind === "collection") {
            const c = collections.find(x => x.id === args.id) ?? favourites;
            return {
                head: c,
                items: c.front.map(id => books.find(b => b.id === id))
            };
        }
        if (kind === "shows")
            return {
                items: shows
            };
        if (kind === "show")
            // The service sends the show's order (oldest first).
            return {
                head: Object.assign({
                    order: "oldest"
                }, harbour),
                items: harbourEpisodes.slice().reverse()
            };
        if (kind === "episodes")
            return {
                items: harbourEpisodes.slice(0, 2).concat([bridges]).concat(harbourEpisodes.slice(2))
            };
        if (kind === "continue" && args.media === "podcast")
            return {
                items: [harbourEpisodes[2], bridges]
            };
        if (kind === "continue")
            return {
                items: [daughter, books[4], books[2], books[5]]
            };
        return null;
    }

    // The playing book's track and player state (chapter 11 of 24).
    readonly property var bookTrack: ({
            kind: "track",
            id: "abs:b1",
            account: "abs",
            media: "audiobook",
            title: daughter.title,
            artist: "Elsbeth Marrow",
            album: "Saltmarsh Chronicles",
            duration: 42480,
            cover: cover(3),
            starred: false
        })
    // A book and an episode without art.
    readonly property var bareTrack: ({
            kind: "track",
            id: "abs:b8",
            account: "abs",
            media: "audiobook",
            title: "Nine Nights on the Night Train",
            artist: "Theo Brannigan",
            album: "Nine Nights on the Night Train",
            duration: 27840,
            cover: null,
            starred: false
        })
    readonly property var bareEpisodeTrack: ({
            kind: "track",
            id: "abs:s3~e4",
            account: "abs",
            media: "podcast",
            title: "Moss, slowly",
            artist: "Field Notes from Nowhere",
            album: "Field Notes from Nowhere",
            duration: 2100,
            cover: null,
            starred: false
        })
    readonly property var episodeTrack: ({
            kind: "track",
            id: "abs:s1~e146",
            account: "abs",
            media: "podcast",
            title: harbourEpisodes[2].title,
            artist: "The Slow Harbour Hour",
            album: "The Slow Harbour Hour",
            duration: 3120,
            cover: cover(5),
            starred: false
        })
    readonly property var accounts: [
        {
            name: "home",
            kind: "subsonic",
            status: "ok",
            error: null,
            media: ["music"],
            features: ["search", "playlists", "star", "scrobble", "lyrics", "similar", "cover", "genres", "release_types"]
        },
        {
            name: "abs",
            kind: "audiobookshelf",
            status: "ok",
            error: null,
            media: ["podcast", "audiobook"],
            features: ["progress_sync", "cover"],
            libraries: [
                {
                    id: "lib-books",
                    name: "Hörbücher",
                    media: "audiobook",
                    hidden: false,
                    separate: false
                },
                {
                    id: "lib-hypno",
                    name: "Hypno",
                    media: "audiobook",
                    hidden: false,
                    separate: true
                },
                {
                    id: "lib-pods",
                    name: "Podcasts",
                    media: "podcast",
                    hidden: false,
                    separate: false
                }
            ]
        }
    ]
}
