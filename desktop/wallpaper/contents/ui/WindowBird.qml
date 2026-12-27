import QtQuick
import org.denchu

// The bird of one window. It sleeps when the window is minimised and calls when the window wants attention.
// Click: it flies up and sits down a little further along the wire. Double click: go to its window.
Crow {
    id: bird

    required property var model
    required property int index
    required property Item town
    required property var seat            // {wire, t}, see Town.wireAt()

    signal shooed
    signal activated

    // How far it is from its seat, after being shooed
    property real offset: 0
    readonly property real t: seat.t + offset
    readonly property point standsAt: town.wireAt(seat.wire, t)

    property real landed: 0               // 0 = just coming in, 1 = sitting
    property real hop: 1                  // likewise, for hops
    property real hopHeight: 0            // pixels at 1080p
    readonly property bool isSitting: landed === 1 && hop === 1
    property var facesRight: undefined     // decided by the last flight

    asleep: model.IsMinimized === true
    calling: model.IsDemandingAttention === true
    flying: landed < 1 || (hop < 1 && hopHeight > 20)
    size: (seat.wire === Wire.desktop % 4 ? 46 : 38) * town.unit
    mirrored: facesRight ?? (index * 7 + 3) % 5 < 2

    readonly property real toGo: 1 - landed
    x: standsAt.x - size / 2 + toGo * town.width * 0.55
    y: {
        const comingIn = toGo * town.height * 0.30 - toGo * Math.sin(landed * 9) * 26;
        const hopping = Math.sin(hop * Math.PI) * hopHeight * town.unit;
        return standsAt.y - size - comingIn - hopping;
    }

    NumberAnimation on landed {
        from: 0
        to: 1
        duration: 1150
        easing.type: Easing.OutQuad
    }

    // Someone clicked it: away from the mouse, unless that is the end of the wire.
    function shoo(direction) {
        if (!isSitting)
            return;
        let distance = direction * (0.035 + Math.random() * 0.05);
        if (t + distance < 0.06 || t + distance > 0.92)
            distance = -distance;
        facesRight = distance > 0;
        shooed();
        flyTo(offset + distance, 40 + Math.random() * 26, 620);
    }

    // Its neighbour was shooed.
    function jump() {
        if (isSitting)
            flyTo(offset, 9, 200);
    }

    // Others came or went, and one of them may want to sit here.
    function returnToSeat() {
        if (offset !== 0)
            flyTo(0, 9, 300);
    }

    function flyTo(newOffset, height, duration) {
        hopHeight = height;
        glide.to = newOffset;
        glide.duration = duration;
        upAndDown.duration = duration;
        flight.restart();
    }
    ParallelAnimation {
        id: flight
        NumberAnimation {
            id: upAndDown
            target: bird
            property: "hop"
            from: 0
            to: 1
        }
        NumberAnimation {
            id: glide
            target: bird
            property: "offset"
            easing.type: Easing.InOutQuad
        }
    }

    Rectangle {   // the bird of the window that you are using has a ring on its leg
        visible: bird.model.IsActive === true && bird.landed === 1
        x: bird.size * 0.42
        y: bird.size - 1
        width: 5 * bird.town.unit
        height: 9 * bird.town.unit
        color: Wire.blood
    }

    // While the bird is in the air, the mouse area stays behind. Otherwise a double click would miss it the second time.
    property point lastSeat
    function rememberSeat() {
        if (isSitting)
            lastSeat = Qt.point(x, y);
    }
    onXChanged: rememberSeat()
    onYChanged: rememberSeat()
    onIsSittingChanged: rememberSeat()

    BirdMouseArea {
        bird: bird
        place: bird.lastSeat
        onClicked: mouse => bird.shoo(mouse.x < width / 2 ? 1 : -1)
        onDoubleClicked: bird.activated()
    }
}
