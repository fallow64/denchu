import QtQuick
import org.denchu

// A bird on its way to another monitor, after its window. Every monitor's wallpaper has its own copy, and they all fly the same
// way at the same time. Each shows the part that is on its monitor, so together they look like one bird.
Crow {
    id: bird

    required property string windowId
    required property var from               // {x, y, size, screen}, see placeOf() in main.qml
    required property var to
    required property point screenCorner     // of this monitor, among all monitors

    property real progress: 0
    readonly property real distance: Math.hypot(to.x - from.x, to.y - from.y)
    readonly property real dip: Math.min(110, distance * 0.08)

    // Where its feet are, among all monitors
    readonly property real feetX: from.x + (to.x - from.x) * progress
    readonly property real feetY: from.y + (to.y - from.y) * progress + Math.sin(progress * Math.PI) * dip

    flying: true
    mirrored: to.x > from.x
    size: from.size + (to.size - from.size) * progress
    x: feetX - screenCorner.x - size / 2
    y: feetY - screenCorner.y - size

    // If the window goes back before the bird has landed, the bird turns around here.
    onProgressChanged: Wire.birdPlaces[windowId] = { x: feetX, y: feetY, size: size, screen: to.screen }

    function stop() {
        flight.stop();
        visible = false;   // destroy() can take a frame
        destroy();
    }
    NumberAnimation on progress {
        id: flight
        from: 0
        to: 1
        duration: Math.max(700, Math.min(1700, 600 + bird.distance * 0.35))
        easing.type: Easing.InOutQuad
        onFinished: Wire.birdLanded(bird.windowId)   // main.qml then stops all copies
    }
}
