import QtQuick
import org.kde.ksysguard.sensors as Sensors
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.plasma.plasmoid
import org.kde.taskmanager as TaskManager
import org.denchu

// The wallpaper: the street, with a bird on the wires for every window and the windows' shadows on the houses.
// The lock screen has it as its background too.
WallpaperItem {
    id: root

    // ---------------------------------------------------------------- the machine

    Sensors.Sensor {
        sensorId: "cpu/all/usage"
        updateRateLimit: 2000
        onValueChanged: if (value !== undefined) Wire.cpu = 0.4 * Wire.cpu + 0.6 * value / 100   // smoothed a little
    }
    Sensors.Sensor {
        id: download
        sensorId: "network/all/download"
        updateRateLimit: 2000
    }
    Sensors.Sensor {
        id: upload
        sensorId: "network/all/upload"
        updateRateLimit: 2000
    }
    Binding {
        target: Wire
        property: "traffic"
        value: (download.value || 0) + (upload.value || 0)
    }

    // The names in the shadows. desktop/wired prints them as JSON.
    property var programs: []
    Plasma5Support.DataSource {
        engine: "executable"
        interval: 15000
        connectedSources: ["/usr/lib/denchu/wired"]
        onNewData: (source, result) => {
            if (result["exit code"] !== 0)
                return;
            const programs = JSON.parse(result.stdout);
            if (JSON.stringify(programs) !== JSON.stringify(root.programs))
                root.programs = programs;
        }
    }

    // ---------------------------------------------------------------- desktops and windows

    TaskManager.VirtualDesktopInfo {
        id: desktopInfo
    }
    TaskManager.ActivityInfo {
        id: activityInfo
    }
    Binding {
        target: Wire
        property: "desktops"
        value: desktopInfo.numberOfDesktops
    }
    Binding {
        target: Wire
        property: "desktop"
        value: Math.max(0, desktopInfo.desktopIds.indexOf(desktopInfo.currentDesktop))
    }

    TaskManager.TasksModel {
        id: tasks
        groupMode: TaskManager.TasksModel.GroupDisabled
        sortMode: TaskManager.TasksModel.SortDisabled
        filterByActivity: true
        activity: activityInfo.currentActivity
        onCountChanged: assignSeats.restart()
        onDataChanged: assignSeats.restart()
    }

    property var seats: []                // for every window, where its bird sits: {wire, t}, see Town.wireAt()
    property bool covered: false          // by a maximised window

    // Changes come in bursts, so this waits until things are quiet for a moment.
    Timer {
        id: assignSeats
        interval: 60
        onTriggered: {
            const Role = TaskManager.AbstractTasksModel;
            const birdsOnWire = [0, 0, 0, 0];
            const seats = [];
            let covered = false;

            for (let i = 0; i < tasks.count; i++) {
                const task = tasks.makeModelIndex(i);
                const desktops = tasks.data(task, Role.VirtualDesktops) || [];
                const onAllDesktops = tasks.data(task, Role.IsOnAllVirtualDesktops) || !desktops.length;
                const desktop = onAllDesktops ? Wire.desktop : Math.max(0, desktopInfo.desktopIds.indexOf(desktops[0]));

                const wire = desktop % 4;
                const nth = birdsOnWire[wire]++;
                seats.push({ wire: wire, t: root.seatOf(wire, nth) });

                const maximised = tasks.data(task, Role.IsMaximized) && !tasks.data(task, Role.IsMinimized);
                if (maximised && wire === Wire.desktop % 4)
                    covered = true;
            }
            root.seats = seats;
            root.covered = covered;
            Wire.windows = birdsOnWire;
        }
    }

    // In loose groups of three, and not in the same places on every wire.
    function seatOf(wire, nth) {
        const group = Math.floor(nth / 3);
        const unevenness = nth % 3 * 0.021;
        return 0.15 + (nth * 0.067 + group * 0.06 + unevenness + wire * 0.045) % 0.78;
    }

    // ---------------------------------------------------------------- the dark, when the app menu opens

    property real flood: 0

    states: State {
        name: "dark"
        when: Wire.open || Wire.stare
        PropertyChanges {
            root.flood: 2.6
        }
    }
    transitions: [
        Transition {
            to: "dark"
            NumberAnimation {
                property: "flood"
                duration: 620
                easing.type: Easing.InOutQuad
            }
        },
        Transition {
            from: "dark"
            NumberAnimation {
                property: "flood"
                duration: 420
                easing.type: Easing.InQuad
            }
        }
    ]

    // ---------------------------------------------------------------- secrets

    // Sometimes there is one bird more than there are windows. It comes more often at night. Clicking it is a mistake.
    property bool strangerIsHere: false
    Timer {
        interval: 60000
        repeat: true
        running: true
        onTriggered: {
            const chanceToCome = Wire.minutes < 300 ? 0.12 : 0.02;
            const chanceToStay = 0.8;
            root.strangerIsHere = Math.random() < (root.strangerIsHere ? chanceToStay : chanceToCome);
        }
    }
    Timer {
        running: Wire.stare
        interval: 4200
        onTriggered: {
            Wire.stare = false;
            root.strangerIsHere = false;
        }
    }

    // The girl moves every five minutes, but never while you could see it.
    readonly property var girlPlaces: [
        { u: 0.400, v: 0.985, height: 0.46 },
        { u: 0.575, v: 0.905, height: 0.125 },
        { u: 0.272, v: 0.612, height: 0.20 },
        { u: 0.872, v: 0.592, height: 0.19 },
        { u: 0.722, v: 0.770, height: 0.17 },
        { u: 0.150, v: 1.12, height: 0.62 }
    ]
    readonly property var girlStaring: ({ u: 0.40, v: 1.35, height: 1.2 })
    property var girlPlace: randomGirlPlace()
    readonly property var girl: Wire.stare ? girlStaring : girlPlace

    function randomGirlPlace() {
        return girlPlaces[Math.floor(Math.random() * girlPlaces.length)];
    }
    Timer {
        interval: 300000
        repeat: true
        running: true
        onTriggered: if (!Wire.open) root.girlPlace = root.randomGirlPlace()
    }

    // ---------------------------------------------------------------- the picture

    signal startled(int wire, real t, int culprit)   // a bird was shooed; the ones next to it jump

    Town {
        id: street
        anchors.fill: parent
        running: !root.covered
        load: Wire.cpu
        traffic: Wire.traffic
        current: Wire.desktop
        words: root.programs
        flood: root.flood
        girlU: root.girl.u
        girlV: root.girl.v
        girlH: root.girl.height

        casters: Repeater {
            model: tasks

            WindowShadow {
                town: street
                screenCorner: Qt.point(root.Screen.virtualX, root.Screen.virtualY)
                currentDesktop: desktopInfo.currentDesktop
            }
        }

        birds: [
            Repeater {
                model: Wire.locked ? 0 : tasks   // on the lock screen the birds are the letters that you type

                WindowBird {
                    id: bird
                    town: street
                    seat: root.seats[index] || { wire: 0, t: 0.5 }

                    onShooed: root.startled(seat.wire, t, index)
                    onActivated: tasks.requestActivate(tasks.makeModelIndex(index))
                    Component.onDestruction: {
                        if (typeof street !== "undefined" && street)   // not when the whole wallpaper goes away
                            departingBird.createObject(root, { startX: x, startY: y, size: size });
                    }

                    Connections {
                        target: root
                        function onStartled(wire, t, culprit) {
                            if (wire === bird.seat.wire && culprit !== bird.index && Math.abs(t - bird.t) < 0.11)
                                bird.jump();
                        }
                        function onSeatsChanged() {
                            bird.returnToSeat();
                        }
                    }
                }
            },
            Flock {
                id: flock
                town: street
                count: Wire.typed
                onGone: Wire.scared()

                Connections {
                    target: Wire
                    function onScare() {
                        flock.scare();
                    }
                }
            },
            Crow {
                id: stranger
                readonly property point seat: street.wireAt(3, 0.083)

                visible: root.strangerIsHere
                size: 46 * street.unit
                mirrored: true
                x: seat.x - size / 2
                y: seat.y - size

                Rectangle {   // its eye
                    x: parent.size * 0.63
                    y: parent.size * 0.30
                    width: 5 * street.unit
                    height: width
                    radius: width
                    color: Wire.blood
                }
                BirdMouseArea {
                    bird: stranger
                    onClicked: Wire.stare = true
                }
            }
        ]
    }

    // The bird of a window that was closed
    Component {
        id: departingBird

        Crow {
            id: departing
            required property real startX
            required property real startY
            property real progress: 0

            flying: true
            x: startX - progress * street.width * 0.5
            y: startY - progress * street.height * 0.5

            NumberAnimation on progress {
                from: 0
                to: 1
                duration: 1500
                easing.type: Easing.InQuad
                onFinished: departing.destroy()
            }
        }
    }
}
