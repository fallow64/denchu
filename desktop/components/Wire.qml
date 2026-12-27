pragma Singleton
import QtQuick
import org.kde.plasma.workspace.dbus as DBus

// What the parts of the desktop know about each other. plasmashell runs them all in one QML engine, so the bar, the app menu
// and the wallpaper see the same object.
QtObject {
    id: wire

    // ---------------------------------------------------------------- time

    property date now: new Date()
    readonly property real minutes: now.getHours() * 60 + now.getMinutes() + now.getSeconds() / 60   // since midnight
    property Timer clock: Timer {
        interval: 5000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: wire.now = new Date()
    }

    // 6:29 PM or 18:29, whichever your region uses
    function time(date) {
        return Qt.formatTime(date, Qt.locale().timeFormat(Locale.ShortFormat));
    }

    // 0 before `from`, 1 after `to`, and in between in between
    function ramp(from, to, x) {
        return Math.max(0, Math.min(1, (x - from) / (to - from)));
    }

    // These go from 0 to 1. The lamps go off between 5:30 and 6:30, and on again between 17:30 and 18:30.
    readonly property real night: 1 - Math.min(ramp(330, 390, minutes), 1 - ramp(1050, 1110, minutes))
    readonly property real dawn: Math.max(0, 1 - Math.abs(minutes - 390) / 75)
    readonly property real dusk: Math.max(0, 1 - Math.abs(minutes - 1015) / 105)

    // Where the light throws a window's shadow, in pixels on a 1080p screen
    readonly property point cast: {
        if (night > 0.5)
            return Qt.point(-20, 24);
        const sun = (minutes - 720) / 360;   // -1 = dawn, 0 = noon, 1 = dusk
        return Qt.point(-46 * sun, 20 + 10 * (1 - Math.abs(sun)));
    }

    // ---------------------------------------------------------------- the machine (set by the wallpaper)

    property real cpu: 0          // 0 to 1
    property real traffic: 0      // bytes per second, both ways

    // ---------------------------------------------------------------- the desktop

    property bool open: false     // the app menu is open
    property bool stare: false    // you clicked the bird that isn't a window
    property int desktop: 0
    property int desktops: 4
    property var windows: [0, 0, 0, 0]   // how many are open on each desktop

    // The wallpapers of all monitors use these, so that a bird can fly from one to another. See CrossingBird.qml.
    property var birdPlaces: ({})        // window id -> where its bird is: {x, y, size, screen}
    signal birdCrosses(string windowId, var from, var to)
    signal birdLanded(string windowId)

    function goTo(desktop) {
        DBus.SessionBus.asyncCall({
            service: "org.kde.KWin",
            path: "/KWin",
            iface: "org.kde.KWin",
            member: "setCurrentDesktop",
            arguments: [new DBus.int32(desktop + 1)]
        });
    }

    // ---------------------------------------------------------------- the lock screen

    property bool locked: false
    property int typed: 0         // letters in the password field; each one is a bird
    signal scare                  // wrong password: birds, fly away
    signal scared                 // they are gone

    // ---------------------------------------------------------------- the picture

    // The street is 16:9. On other screens a part of it is cut off: on the left, so that the big pole stays in view, or mostly
    // at the bottom. This is the part that shows, in fractions of the picture.
    function cropFor(width, height) {
        const pictureShape = 16 / 9;
        const shape = width / Math.max(1, height);
        const visibleWidth = Math.min(1, shape / pictureShape);
        const visibleHeight = Math.min(1, pictureShape / shape);
        return Qt.rect(1 - visibleWidth, (1 - visibleHeight) * 0.35, visibleWidth, visibleHeight);
    }

    // Where the four wires come in at the left edge, in fractions of the screen's height
    readonly property var wireY: [0.092, 0.134, 0.176, 0.218]

    // ---------------------------------------------------------------- colours and fonts

    readonly property color ink: "#17131c"
    readonly property color enamel: "#eef1ec"
    readonly property color bone: "#c6cbc1"
    readonly property color blood: "#8d1f31"
    readonly property color caution: "#e4b400"
    readonly property color plate: "#1d4a45"       // the faded green of a street sign

    readonly property string display: "IBM Plex Sans SmBld"
    readonly property string sans: "IBM Plex Sans"
    readonly property string bitmap: "DotGothic16"
}
