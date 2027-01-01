import Spectra.Design.Minimal

// The connect menu (175) as the entry's popout.
//   cfg, popouts: from the bar's host
ConnectPopoutContent {
    property var cfg: null
    property var popouts: null

    controller: popouts
    pinned: popouts?.pinned ?? false
}
