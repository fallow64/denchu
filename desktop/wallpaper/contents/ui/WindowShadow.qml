import QtQuick
import org.denchu

// The shadow of one window: a white rectangle, in a layer where white means "hole in the street". See Town.casters.
Rectangle {
    id: shadow

    required property var model
    required property Item town
    required property point screenCorner     // of this screen, among all screens
    required property var currentDesktop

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

    x: windowPlace.x - screenCorner.x + Wire.cast.x * lift * town.unit
    y: windowPlace.y - screenCorner.y + Wire.cast.y * lift * town.unit
    width: windowPlace.width
    height: windowPlace.height
    color: "white"

    // Not `visible`: this layer is only drawn into a texture, and hiding something in it does not repaint the texture.
    opacity: hasShadow ? 1 : 0
}
