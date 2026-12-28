import QtQuick
import QtQuick.Shapes

// The wire that runs along the bottom of the bar. It sags under the window that you are using.
Shape {
    id: wire

    property real unit: 1
    property bool sagging: false
    property real weightCenter: 0
    property real weightWidth: 0

    readonly property real restingY: height - 7 * unit

    // the bend: from `bendStart` down to (`middle`, `lowest`) and back up to `bendEnd`
    property real middle: weightCenter
    property real reach: weightWidth / 2 + 26 * unit
    property real sag: sagging ? 5 * unit : 0
    readonly property real bendStart: Math.max(0, middle - reach)
    readonly property real bendEnd: Math.min(width, middle + reach)
    readonly property real lowest: restingY + sag

    // how low the wire hangs at `x`
    function heightAt(x) {
        const position = (x - bendStart) / (bendEnd - bendStart);
        if (!(position > 0 && position < 1))
            return restingY;
        const wanted = 1 - Math.abs(2 * position - 1);   // 0 where the bend starts, 1 in its middle
        let low = 0;
        let high = 1;
        for (let i = 0; i < 12; i++) {   // finds the place on the curve below that is this far along
            const t = (low + high) / 2;
            if (1.5 * t * (1 - t) + t * t * t < wanted)
                low = t;
            else
                high = t;
        }
        return restingY + sag * low * low * (3 - 2 * low);
    }

    preferredRendererType: Shape.CurveRenderer

    Behavior on middle {
        NumberAnimation {
            duration: 260
            easing.type: Easing.OutCubic
        }
    }
    Behavior on reach {
        NumberAnimation {
            duration: 260
            easing.type: Easing.OutCubic
        }
    }
    Behavior on sag {
        NumberAnimation {
            duration: 420
            easing.type: Easing.OutBack
        }
    }

    ShapePath {
        strokeColor: "#8a8899"
        strokeWidth: 1.6 * wire.unit
        fillColor: "transparent"
        startX: 0
        startY: wire.restingY

        PathLine {
            x: wire.bendStart
            y: wire.restingY
        }
        PathCubic {
            x: wire.middle
            y: wire.lowest
            control1X: (wire.bendStart + wire.middle) / 2
            control1Y: wire.restingY
            control2X: (wire.bendStart + wire.middle) / 2
            control2Y: wire.lowest
        }
        PathCubic {
            x: wire.bendEnd
            y: wire.restingY
            control1X: (wire.middle + wire.bendEnd) / 2
            control1Y: wire.lowest
            control2X: (wire.middle + wire.bendEnd) / 2
            control2Y: wire.restingY
        }
        PathLine {
            x: wire.width
            y: wire.restingY
        }
    }
}
