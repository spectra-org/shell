import Quickshell
import QtQuick
import "../../../core"
import ".."

// The first step: the active design, style and theme (read-only; where
// to change them in Nix).
Column {
    spacing: Look.space.md

    WelcomeRow {
        icon: "palette"
        title: "Design " + (Quickshell.env("SPECTRA_DESIGN") || "minimal") + " · style " + (Daemon.state?.look?.style ?? "filled")
        sub: "programs.spectra.shell.settings.look"
    }
    WelcomeRow {
        icon: "contrast"
        title: ["Theme", Daemon.state?.theme?.scheme ?? "", "(" + (Daemon.state?.theme?.mode ?? "dark") + ")"].filter(s => s !== "").join(" ")
        sub: "programs.spectra.shell.settings.theme"
    }
}
