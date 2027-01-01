import Spectra.Design.Minimal

// The bar's "nextcloud" entry: minimal's sync glyph, as `[bar.nextcloud]
// show` says, plain when grouped in the status pill.
//   cfg, popouts, grouped: from the bar's host
NextcloudEntry {
    property var cfg: null
    property bool grouped: false

    show: cfg?.show ?? "active"
    plain: grouped
}
