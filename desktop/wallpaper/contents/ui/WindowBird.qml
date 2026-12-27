import QtQuick
import org.denchu

// The bird of one window. It sleeps when the window is minimised and calls when the window wants attention.
// Click: it flies up and sits down a little further along the wire. Double click: go to its window.
Crow {
    id: bird

    required property var model
    required property int index
    required property Item town
    required property point screenCorner  // of this monitor, among all monitors

    signal shooed(int direction)          // 1 = to the right, -1 = to the left
    signal activated

    readonly property string screenName: Screen.name
    property string windowId
    Component.onCompleted: windowId = String(model.WinIdList)

    property bool isSeated: false         // it has got its first seat
    property bool isCrossing: false       // it comes from another monitor. Until it is here, CrossingBird is shown instead
    property var seatAfterCrossing
    visible: isSeated && !isCrossing

    // Where it sits, or where it is flying to. See findSeats() in main.qml.
    property int wire: 0
    property real t: 0.5
    property int desktop: 0               // of its window
    property real room: 46                // how large it can be without touching its neighbours, in pixels at 1080p

    readonly property point goal: town.wireAt(wire, t)
    property point start                  // of its flight
    property real travelled: 1            // 0 = at the start, 1 = at the goal
    readonly property point standsAt: Qt.point(start.x + (goal.x - start.x) * travelled, start.y + (goal.y - start.y) * travelled)

    property real landed: 0               // 0 = just coming in, 1 = sitting
    property real hop: 1                  // likewise, for hops
    property real hopHeight: 0            // pixels at 1080p
    readonly property bool isSitting: landed === 1 && hop === 1
    property var facesRight: undefined     // decided by the last flight

    asleep: model.IsMinimized === true
    calling: model.IsDemandingAttention === true
    flying: landed < 1 || (hop < 1 && hopHeight > 20)
    size: Math.min(desktop === Wire.desktop ? 46 : 38, room) * town.unit
    mirrored: facesRight ?? (index * 7 + 3) % 5 < 2

    readonly property real toGo: 1 - landed
    x: standsAt.x - size / 2 + toGo * town.width * 0.55
    y: {
        const comingIn = toGo * town.height * 0.30 - toGo * Math.sin(landed * 9) * 26;
        const hopping = Math.sin(hop * Math.PI) * hopHeight * town.unit;
        return standsAt.y - size - comingIn - hopping;
    }

    NumberAnimation {
        id: arrival
        target: bird
        property: "landed"
        from: 0
        to: 1
        duration: 1150
        easing.type: Easing.OutQuad
    }

    // Takes a seat from findSeats(). Birds that already sit somewhere else fly there.
    function sitDown(seat) {
        if (!seat)
            return;
        if (isCrossing) {
            seatAfterCrossing = seat;
            return;
        }
        desktop = seat.desktop;
        room = seat.room;
        if (!isSeated) {
            wire = seat.wire;
            t = seat.t;
            isSeated = true;
            const from = Wire.birdPlaces[windowId];
            if (from && from.screen !== screenName)
                crossFrom(from);
            else
                arrival.start();
            Wire.birdPlaces[windowId] = place();
        } else if (landed < 1) {
            wire = seat.wire;
            t = seat.t;
        } else if (wire !== seat.wire || t !== seat.t) {
            const isFar = wire !== seat.wire || Math.abs(t - seat.t) > 0.1;
            flyTo(seat.wire, seat.t, isFar ? 40 : 9, isFar ? 620 : 300);
        }
    }

    // Where it is among all monitors
    function place() {
        return { x: screenCorner.x + x + size / 2, y: screenCorner.y + y + size, size: size, screen: screenName };
    }
    function crossFrom(from) {
        landed = 1;
        isCrossing = true;
        const to = place();
        facesRight = to.x > from.x;
        Wire.birdCrosses(windowId, from, to);
    }
    Connections {
        target: Wire
        function onBirdLanded(windowId) {
            if (windowId !== bird.windowId || !bird.isCrossing)
                return;
            bird.isCrossing = false;
            bird.sitDown(bird.seatAfterCrossing);
        }
    }

    // Someone clicked it.
    function flyAway(newT) {
        flyTo(wire, newT, 40 + Math.random() * 26, 620);
    }

    // Its neighbour was shooed.
    function jump() {
        if (isSitting)
            flyTo(wire, t, 9, 200);
    }

    function flyTo(newWire, newT, height, duration) {
        start = standsAt;
        travelled = 0;
        wire = newWire;
        t = newT;
        if (goal.x !== start.x)
            facesRight = goal.x > start.x;
        hopHeight = height;
        upAndDown.duration = duration;
        glide.duration = duration;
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
            property: "travelled"
            from: 0
            to: 1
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
        onClicked: mouse => {
            if (bird.isSitting)
                bird.shooed(mouse.x < width / 2 ? 1 : -1);   // away from the mouse
        }
        onDoubleClicked: bird.activated()
    }
}
