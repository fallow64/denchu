import QtQuick
import org.denchu

// The shadow of one window: a white rectangle, in a layer where white means "hole in the street". See Town.casters.
Rectangle {
    id: shadow

    required property var model
    required property Item town
    required property point screenCorner     // of this screen, among all screens
    required property var currentDesktop
    required property real delay             // milliseconds, how late the wallpaper is: see below

    readonly property rect windowPlace: model.Geometry || Qt.rect(0, 0, 0, 0)
    readonly property bool isOnThisDesktop: model.IsOnAllVirtualDesktops || (model.VirtualDesktops || []).includes(currentDesktop)
    readonly property bool hasShadow: isOnThisDesktop && !model.IsMinimized && !model.IsMaximized && !model.IsFullScreen

    // The window that you are using floats higher, so its shadow falls further away.
    property real lift: model.IsActive ? 1.55 : 0.75
    Behavior on lift {
        NumberAnimation {
            duration: 260
            easing.type: Easing.OutCubic
        }
    }

    // The wallpaper hears of a move after KWin has made it, so the shadow would drag behind the window by two frames.
    // To make up for that, it is drawn where the window will be by then.
    property point ahead: Qt.point(0, 0)            // how far, in pixels
    property rect lastPlace
    property real lastMove: 0                       // when that was
    onWindowPlaceChanged: {
        const now = Date.now();
        const passed = now - lastMove;
        const wasResized = windowPlace.width !== lastPlace.width || windowPlace.height !== lastPlace.height;
        if (passed > 100 || wasResized) {
            ahead = Qt.point(0, 0);                 // the first step of a move, or not a move
        } else {
            const time = Math.max(4, passed);
            const speedX = (windowPlace.x - lastPlace.x) / time;
            const speedY = (windowPlace.y - lastPlace.y) / time;
            ahead = Qt.point(predict(ahead.x, speedX), predict(ahead.y, speedY));
        }
        lastPlace = windowPlace;
        lastMove = now;
        comeToRest.restart();
    }
    function predict(before, speed) {
        const furthest = 60;
        const wanted = Math.max(-furthest, Math.min(furthest, speed * delay));
        return before + (wanted - before) * 0.35;   // evens out moves that arrive unevenly
    }
    SequentialAnimation {
        id: comeToRest
        PauseAnimation {
            duration: 40
        }
        PropertyAnimation {
            target: shadow
            property: "ahead"
            to: Qt.point(0, 0)
            duration: 140
            easing.type: Easing.OutQuad
        }
    }

    x: windowPlace.x - screenCorner.x + Wire.cast.x * lift * town.unit + ahead.x
    y: windowPlace.y - screenCorner.y + Wire.cast.y * lift * town.unit + ahead.y
    width: windowPlace.width
    height: windowPlace.height
    color: "white"

    // Not `visible`: this layer is only drawn into a texture, and hiding something in it does not repaint the texture.
    opacity: hasShadow ? 1 : 0
}
