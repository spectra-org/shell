pragma Singleton

import QtQuick

// The labelled cells of the page on screen (a case registers its body with
// add(label, item)), in creation order: with
// GALLERY_CELLS=1 the gallery writes each one as its own PNG too
// (<page>-<style>--<slug of the label>.png), so the docs site (147) names a
// cell, never a pixel crop. A cell's picture is its body, without the label.
QtObject {
    property var items: []
    // The page's state being built (galleryStates, shell.qml): a page's one
    // case takes it as its label.
    property string variant: ""

    function add(label: string, body: Item) {
        items = items.concat([
            {
                label: label,
                body: body
            }
        ]);
    }

    function clear() {
        items = [];
    }

    // The file name part of a label: lower case, a-z0-9 runs joined by "-".
    function slug(label: string): string {
        return label.toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-+|-+$/g, "").slice(0, 60);
    }
}
