import QtQuick

// The calendar window on a desktop with title bars (179 WC1): no desktop
// title bar, the window's own minimize, maximize and close in the strip
// above the cards (`galleryWindow`: what AppWindow says of its frame).
// CalendarWindowControlsPane: details open (the buttons over the details
// card's side); CalendarWindowControlsMax: maximized, the restore icon.
CalendarWindowPage {
    own: true
    view: "week"
    select: "Dentist"
    label: "WC1 · Week, Dentist selected, the window's own buttons"
}
