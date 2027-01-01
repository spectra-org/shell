import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/music"
import "../shell/designs/minimal/notifications"

// After a screenshot, close up (the docs site, 147): the notification the
// daemon sends with the default `after` (copied to the clipboard; Edit and
// Save, the shot as its picture) at the top right of the main monitor, as
// SceneNotifications puts popups. 16:9 (SceneCase crop), right of the window.
Page {
    SceneCase {
        label: "screenshot"
        crop: ({
                x: 1440,
                y: 0,
                w: 480,
                h: 270
            })

        SceneDesk {
            id: desk

            dock: false

            SceneWindow {
                x: desk.areaX + 50
                y: desk.areaY + 150
                width: 1060
                height: 700
                active: true
                floating: true

                MusicApp {
                    anchors.fill: parent
                    backdrop: "transparent"
                    router.stack: [
                        {
                            view: "home"
                        }
                    ]
                }
            }

            overlay: PopupStackContent {
                x: desk.width - Look.spacing - width
                y: Look.spacing
                width: Look.notifWidth - 2 * Look.spacing
                popups: [
                    {
                        id: 1,
                        app: "spectra",
                        summary: "Screenshot taken",
                        body: "Copied to clipboard",
                        time: FakeNotifications.nowSec,
                        urgency: "normal",
                        category: "",
                        desktop_entry: "",
                        image: FakeStacks.pics + "screenshot.png",
                        icon: "",
                        actions: [
                            {
                                key: "edit",
                                label: "Edit"
                            },
                            {
                                key: "save",
                                label: "Save"
                            }
                        ]
                    }
                ]
            }
        }
    }
}
