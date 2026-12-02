import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/home"

// The room's desktop widget (place "float"): compact and full,
// today and later, 360 px as configured by default; compact today with its
// scene dropdown open (over the card, same size) and with the effect list
// open (scrolls inside the card). Fake rooms.
Page {
    id: page

    readonly property var cases: [
        {
            label: "HD1 today",
            info: FakeHome.info(false),
            look: "compact",
            open: -1
        },
        {
            label: "HD1 today, scene open",
            info: FakeHome.info(false),
            look: "compact",
            open: 2
        },
        {
            label: "HD1 today, effect open",
            info: FakeHome.info(false),
            look: "compact",
            open: 0
        },
        {
            label: "HD1 later",
            info: FakeHome.info(true),
            look: "compact",
            open: -1
        },
        {
            label: "HD2 today",
            info: FakeHome.info(false),
            look: "full",
            open: -1
        },
        {
            label: "HD2 later",
            info: FakeHome.info(true),
            look: "full",
            open: -1
        },
        {
            label: "RS1 HD1 on Living room",
            info: FakeHome.info(false),
            look: "compact",
            open: -1,
            room: "living_room"
        },
        {
            label: "RS1 room menu (over the card)",
            info: FakeHome.info(false),
            look: "compact",
            open: -1,
            menu: true
        },
        {
            label: "RS1 HD2 on Bathroom (sensors only)",
            info: FakeHome.info(true),
            look: "full",
            open: -1,
            room: "bathroom"
        },
        {
            label: "long names: Basement storage room from Upstairs guest bedroom",
            info: FakeHome.info(false, {
                hereName: "Upstairs guest bedroom"
            }),
            look: "compact",
            open: -1,
            room: "storage"
        },
        {
            label: "RS1 small room (Bathroom), menu open",
            info: FakeHome.info(false),
            look: "compact",
            open: -1,
            room: "bathroom",
            menu: true
        },
        {
            label: "RS1 Living room (longer: scrolls, same size)",
            info: FakeHome.info(false, {}),
            look: "compact",
            open: -1,
            room: "living_room"
        }
    ]

    // The room switch under `item`.
    function header(item) {
        for (const c of item.children) {
            if (c.hereId !== undefined)
                return c;
            const h = header(c);
            if (h !== null)
                return h;
        }
        return null;
    }

    // The visible dropdowns under `item`, in tree order.
    function dropdowns(item, out) {
        for (const c of item.children) {
            if (c.homeDropdown === true && c.visible)
                out.push(c);
            dropdowns(c, out);
        }
        return out;
    }

    Flow {
        width: 4 * 360 + 3 * Look.space.xl
        spacing: Look.space.xl

        Repeater {
            model: page.cases

            Column {
                id: c
                required property var modelData
                spacing: Look.space.sm

                Label {
                    role: "caption"
                    text: c.modelData.label
                }
                HomeWidgetContent {
                    id: card
                    width: 360
                    info: c.modelData.info
                    look: c.modelData.look
                    room: c.modelData.room ?? ""

                    Timer {
                        interval: 200
                        running: c.modelData.open >= 0
                        onTriggered: page.dropdowns(card, [])[c.modelData.open]?.toggle()
                    }
                    Timer {
                        interval: 200
                        running: c.modelData.menu === true
                        onTriggered: page.header(card)?.toggle()
                    }
                }
            }
        }
    }
}
