import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/calendar"
import "../shell/designs/minimal/blocks"
import "../shell/modules/calendar"

// The calendar's accounts (the accounts kit): the Accounts row at the
// window sidebar's foot ("1 problem"), the page with the list and the
// detail: "work", managed by calendar.toml, with no password yet (Sign in
// needed, locked fields); then the add steps: 1 the kind, 2 a CalDAV
// server with a passing test, 3 Nextcloud waiting for the browser; and the
// detail of an app account that failed its test.
Page {
    id: page

    readonly property real nowS: FakeCalendar.calendarNow.getTime() / 1000
    readonly property var accounts: [Object.assign({}, FakeCalendar.calendarInfo.accounts[0], {
            kind: "nextcloud",
            url: "https://cloud.example.invalid/remote.php/dav",
            host: "cloud.example.invalid",
            source: "app",
            adopted: true,
            locked: [],
            managed_by: "",
            login: "ok",
            auth: "device"
        }),
        {
            name: "work",
            status: "error",
            error: "no_password",
            offline_since: null,
            last_sync: null,
            web_url: null,
            calendars: [],
            kind: "caldav",
            url: "https://dav.example.invalid/cal/",
            host: "dav.example.invalid",
            source: "config",
            adopted: false,
            locked: ["name", "kind", "url", "username"],
            managed_by: "calendar.toml",
            login: "needed",
            auth: "password"
        },
        Object.assign({}, FakeCalendar.calendarInfo.accounts[1], {
            kind: "caldav",
            url: "https://holidays.example.invalid/dav/",
            host: "holidays.example.invalid",
            source: "app",
            locked: [],
            managed_by: "",
            login: "ok",
            auth: "password",
            status: "offline",
            offline_since: nowS - 3600
        })]

    Component.onCompleted: {
        CalendarLink.info = Object.assign({}, FakeCalendar.calendarInfo, {
            accounts: page.accounts,
            signin: {
                account: "",
                step: "browser",
                url: "https://cloud.example.invalid/login/v2/flow/x",
                paste: false
            },
            check: {
                account: "holidays",
                step: "done",
                ok: false,
                problem: "auth"
            }
        });
        CalendarDesk.page = "accounts";
    }
    Component.onDestruction: {
        CalendarDesk.page = "";
        CalendarLink.info = FakeCalendar.calendarInfo;
    }

    Column {
        spacing: Look.space.lg

        Label {
            role: "label"
            text: "Accounts page (sidebar foot) · work: managed by calendar.toml, Sign in needed, locked"
        }
        Rectangle {
            width: 1440
            height: 640
            color: Look.surfaceColor("normal")

            CalendarWindowContent {
                anchors.fill: parent
            }
        }
        Label {
            role: "label"
            text: "Add · 1 kind · 2 CalDAV server · 3 Nextcloud, waiting for the browser · 2 Next with nothing typed"
        }
        Row {
            spacing: Look.space.lg

            Repeater {
                model: [
                    {
                        step: 1,
                        kind: "nextcloud"
                    },
                    {
                        step: 2,
                        kind: "caldav"
                    },
                    {
                        step: 3,
                        kind: "nextcloud"
                    },
                    {
                        step: 2,
                        kind: "caldav",
                        problems: true
                    }
                ]

                Surface {
                    id: pane
                    required property var modelData
                    width: 470
                    height: 470
                    level: "high"
                    bordered: false

                    CalendarAccountAdd {
                        anchors.fill: parent
                        anchors.margins: Look.space.xl
                        kind: pane.modelData.kind
                        step: pane.modelData.step
                        busy: pane.modelData.step === 3
                        showProblems: pane.modelData.problems ?? false
                    }
                }
            }
        }
        Label {
            role: "label"
            text: "holidays: offline, its test refused the password"
        }
        Surface {
            width: 720
            height: 520
            level: "high"
            bordered: false

            CalendarAccountDetail {
                anchors.fill: parent
                anchors.margins: Look.space.xl
                account: CalendarAccounts.find("holidays")
            }
        }
    }
}
