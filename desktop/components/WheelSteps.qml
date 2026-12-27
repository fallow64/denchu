import QtQuick

// Counts how far a mouse wheel has turned. Fine wheels and touchpads send many small turns, and only a full notch is a step.
QtObject {
    property real turned: 0
    signal stepped(bool down)

    function turn(wheel) {
        const notch = 120;
        turned += wheel.angleDelta.y;
        while (Math.abs(turned) >= notch) {
            const down = turned < 0;
            turned += down ? notch : -notch;
            stepped(down);
        }
    }
}
