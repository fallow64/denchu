import QtQuick
import QtQuick.Shapes

// The street. The wallpaper, the login screen and the splash screen are all this.
//
// street/ draws the masks in art/ once and for all. town.frag colours them live, and this file adds what moves.
Item {
    id: town

    property bool running: true           // false = hold still, for when nobody can see it

    property real load: 0                 // 0 to 1; the wires sag with it
    property real traffic: 0              // bytes per second; yellow beads run along the wires
    property int current: 0               // the thicker wire
    property var words: []                // names in the shadows, see RunningNames.qml

    property real flood: 0                // radius of the dark that spreads over the street: 0 = none, 2.6 = everything
    property point floodOrigin: Qt.point(0, 0.04)

    property alias casters: casterLayer.data   // white rectangles that are holes in the street: the windows' shadows
    property alias birds: birdLayer.data

    // The girl, who can only be seen through the dark: the middle of her feet, and her height, in fractions of the picture.
    property bool hasGirl: true
    property real girlU: 0.40
    property real girlV: 0.985
    property real girlH: 0.46
    property point gaze: Qt.point(0, 0)    // where she looks: -1 to 1, to the right and down

    readonly property real unit: height / 1080
    readonly property rect crop: Wire.cropFor(width, height)

    // from a place in the picture (0 to 1) to a place on the screen
    function sx(u) {
        return (u - crop.x) / crop.width * width;
    }
    function sy(v) {
        return (v - crop.y) / crop.height * height;
    }

    clip: true

    // Everything slow moves by this clock. It goes up by 8 in a second, in small steps: `framesPerSecond` times.
    // A timer and not an animation, because an animation would draw as often as the screen can, up to 180 times a second.
    property int framesPerSecond: 60
    property real tick: 0
    property real lastFrame: 0
    Timer {
        running: town.running && town.visible
        interval: 1000 / town.framesPerSecond
        repeat: true
        onRunningChanged: town.lastFrame = Date.now()
        onTriggered: {
            const now = Date.now();
            const passed = Math.max(0, Math.min(1, (now - town.lastFrame) / 125));   // in ticks
            town.lastFrame = now;
            town.tick = (town.tick + passed) % 100000;
            town.moveWires(passed);
        }
    }

    // ---------------------------------------------------------------- the wires

    // Where they end at the pole, in fractions of the picture. street/ prints these numbers.
    readonly property var ends: [[0.8128, 0.1244], [0.8215, 0.1964], [0.8331, 0.2685], [0.8331, 0.3405]]
    readonly property color wireColor: flooded ? "#cfdccf" : "#8f8ca3"
    readonly property bool flooded: flood > 1

    // The wires follow the load slowly.
    readonly property real wantedSag: 0.030 + 0.150 * Math.pow(Math.min(1, load), 0.8)
    property real sag: 0.030
    function moveWires(ticks) {
        const missing = wantedSag - sag;
        const largestStep = 0.002;
        if (Math.abs(missing) > 0.001)
            sag += ticks * Math.max(-largestStep, Math.min(largestStep, missing * 0.1));
    }

    // A point on a wire. `t` goes from 0 at the left edge of the screen to 1 at the pole.
    function wireAt(wire, t) {
        const startY = Wire.wireY[wire] * height;
        const endX = sx(ends[wire][0]);
        const endY = sy(ends[wire][1]);
        const drop = 4 * t * (1 - t) * sag * (1 + 0.18 * wire) * height;
        return Qt.point(endX * t, startY + (endY - startY) * t + drop);
    }

    // ---------------------------------------------------------------- what the shader needs

    component Mask: Image {
        visible: false
        smooth: true
    }

    // There is a sun mask for every ten minutes. The shader blends the one before and the one after.
    readonly property int sunSlot: Math.max(300, Math.min(1130, Math.floor(Wire.minutes / 10) * 10))
    function sunFile(minute) {
        return "art/sun-" + String(minute).padStart(4, "0") + ".png";
    }

    Mask {
        id: baseImage
        source: "art/base.png"
        mipmap: true
    }
    Mask {
        id: emissionImage
        source: "art/emis.png"
        mipmap: true
    }
    Mask {
        id: sunImageBefore
        source: town.sunFile(town.sunSlot)
    }
    Mask {
        id: sunImageAfter
        source: town.sunFile(town.sunSlot + 10)
    }
    Mask {
        id: lampImage
        source: "art/lamps.png"
    }

    component LayerTexture: ShaderEffectSource {
        width: 1
        height: 1
        opacity: 0
        textureSize: Qt.size(town.width, town.height)
    }

    Item {
        id: casterLayer
        anchors.fill: parent
        visible: false
    }
    LayerTexture {
        id: casterTexture
        sourceItem: casterLayer
    }

    Item {
        id: insideLayer
        anchors.fill: parent
        visible: false

        RunningNames {
            anchors.fill: parent
            town: town
            programs: town.words
        }
        Image {
            id: girl
            visible: town.hasGirl
            readonly property real unit: height / 520   // she is drawn 200 wide and 520 high

            source: "art/her-mask.png"   // red = white parts, blue = all of her
            mipmap: true
            height: town.girlH * town.height
            width: height * 200 / 520
            x: town.sx(town.girlU) - width / 2
            y: town.sy(town.girlV) - height

            Repeater {
                model: [83, 120]   // her pupils

                Rectangle {
                    required property int modelData
                    width: 9 * girl.unit
                    height: 12 * girl.unit
                    radius: width / 2
                    x: (modelData + 5 * town.gaze.x) * girl.unit - width / 2
                    y: (113 + (town.gaze.y > 0 ? 5 : 2) * town.gaze.y) * girl.unit - height / 2
                    color: "#0000ff"
                }
            }
        }
    }
    LayerTexture {
        id: insideTexture
        sourceItem: insideLayer
    }

    // The names here are the names of the uniforms in town.frag.
    ShaderEffect {
        anchors.fill: parent
        blending: false
        fragmentShader: "town.frag.qsb"

        property variant baseMask: baseImage
        property variant emissionMask: emissionImage
        property variant sunMaskBefore: sunImageBefore
        property variant sunMaskAfter: sunImageAfter
        property variant lampMask: lampImage
        property variant windowShadows: casterTexture
        property variant insideShadows: insideTexture

        property vector4d crop: Qt.vector4d(town.crop.x, town.crop.y, town.crop.width, town.crop.height)
        property size resolution: Qt.size(width, height)
        property point floodOrigin: town.floodOrigin
        property real flood: town.flood
        property real tick: town.tick
        property real sunBlend: Math.max(0, Math.min(1, (Wire.minutes - town.sunSlot) / 10))
        property real night: Wire.night
        property real dusk: Wire.dusk * (1 - Wire.night)
        property real dawn: Wire.dawn * (1 - Wire.night)
    }

    // ---------------------------------------------------------------- what is drawn on top

    Repeater {
        model: town.ends.length

        Shape {
            id: line
            required property int index
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeColor: town.wireColor
                strokeWidth: (line.index === town.current ? 3.4 : 1.7) * town.unit
                fillColor: "transparent"

                PathPolyline {
                    path: Array.from({ length: 49 }, (_, i) => town.wireAt(line.index, i / 48))
                }
            }
        }
    }

    // traffic: more beads when there is more of it
    Repeater {
        model: 8

        Rectangle {
            required property int index
            readonly property int beadCount: town.traffic < 2000 ? 0 : Math.round(Math.log10(town.traffic / 1000) * 2 + 1)
            readonly property real progress: (town.tick * (0.010 + index * 0.0011) + index * 0.137) % 1
            readonly property point center: town.wireAt(index % town.ends.length, 1 - progress)

            visible: index < beadCount
            width: 7 * town.unit
            height: width
            rotation: 45
            x: center.x - width / 2
            y: center.y - height / 2
            color: Wire.caution
        }
    }

    Item {
        id: birdLayer
        anchors.fill: parent
    }
}
