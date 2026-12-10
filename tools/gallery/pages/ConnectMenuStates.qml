// The connect menu (CM2, 175), more states: the Tab selected (its strip),
// a low device, `away = "hide"`, `max_rows = 3` ("n more in Connect"),
// only the laptop in reach (the Pixel selected: actions off); hovered, so
// no key hints.

ConnectPopout {
    cases: ["unread", "low", "hide", "more", "laptop"]
    selected: ({
            unread: 1,
            laptop: 1
        })
    pinned: false
}
