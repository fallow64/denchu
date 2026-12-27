import QtQuick

// Makes a bird clickable. Plasma puts its desktop icons on top of the wallpaper and they take every click, so this has to sit
// on top of them, at the same place as the bird.
MouseArea {
    required property Item bird
    property point place: Qt.point(bird.x, bird.y)

    parent: bird.Window.window ? bird.Window.window.contentItem : bird
    z: 1000
    x: place.x
    y: place.y
    width: bird.width
    height: bird.height
    visible: bird.visible
}
