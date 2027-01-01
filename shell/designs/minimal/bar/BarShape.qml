import QtQuick
import ".."

// A flush bar's fill with its fillets (corners "round" or "all"): the bar
// plus Look.barFillet on the screen side; a dock join keeps that end square.
//   body: the BarContent it is drawn for
JoinedShape {
    required property var body

    visible: body.rounded
    x: body.atRight ? -Look.barFillet : 0
    width: body.width + Look.barFillet
    height: body.height
    bx: body.atRight ? Look.barFillet : 0
    by: 0
    bw: body.width
    bh: body.height
    fillet: Look.barFillet
    color: body.fill
    tl: body.atRight && !body.joinTop ? "left" : "square"
    bl: body.atRight && !body.joinBottom ? "left" : "square"
    tr: body.atRight || body.joinTop ? "square" : "right"
    br: body.atRight || body.joinBottom ? "square" : "right"
}
