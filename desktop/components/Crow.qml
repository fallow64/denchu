import QtQuick

// One bird. `x` and `y` are the corner of a square that it stands at the bottom of.
Item {
    id: crow

    property real size: 40
    property bool asleep: false
    property bool calling: false
    property bool flying: false
    property bool mirrored: false

    property int beat: 0
    readonly property bool evenBeat: beat % 2 === 0
    readonly property string pose: {
        if (flying)
            return evenBeat ? "down" : "up";
        if (calling)
            return evenBeat ? "sit" : "caw";
        return asleep ? "sleep" : "sit";
    }

    width: size
    height: size

    Timer {
        running: (crow.flying || crow.calling) && crow.visible
        interval: crow.flying ? 90 : 380
        repeat: true
        onTriggered: crow.beat++
    }

    // All five pictures are always loaded, or it would blink the first time it takes off.
    Repeater {
        model: ["sit", "sleep", "caw", "up", "down"]

        Image {
            required property string modelData
            readonly property bool inFlight: modelData === "up" || modelData === "down"

            visible: modelData === crow.pose
            source: "art/crow-" + modelData + ".svg"
            sourceSize.width: 128
            mirror: crow.mirrored
            mipmap: true

            width: crow.size * (inFlight ? 1.45 : 1)
            height: width * (inFlight ? 0.75 : 0.887)
            x: (crow.size - width) / 2
            y: crow.size - height * (inFlight ? 0.8 : 0.915)
        }
    }
}
