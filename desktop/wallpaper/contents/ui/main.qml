import QtQuick
import org.kde.ksysguard.sensors as Sensors
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.plasma.plasmoid
import org.kde.plasma.workspace.dbus as DBus
import org.kde.taskmanager as TaskManager
import org.denchu

// The wallpaper: the street, with a bird on the wires for every window on its monitor and the windows' shadows on the houses.
// The lock screen has it as its background too.
WallpaperItem {
    id: root

    // ---------------------------------------------------------------- the machine

    Sensors.Sensor {
        sensorId: "cpu/all/usage"
        updateRateLimit: 2000
        enabled: !root.covered
        onValueChanged: if (value !== undefined) Wire.cpu = 0.4 * Wire.cpu + 0.6 * value / 100   // smoothed a little
    }
    Sensors.Sensor {
        id: download
        sensorId: "network/all/download"
        updateRateLimit: 2000
        enabled: !root.covered
    }
    Sensors.Sensor {
        id: upload
        sensorId: "network/all/upload"
        updateRateLimit: 2000
        enabled: !root.covered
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
        connectedSources: root.covered ? [] : ["/usr/lib/denchu/wired"]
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
        onCountChanged: assignSeats.start()
        onDataChanged: assignSeats.start()
    }

    // Only the windows on this monitor. They are the ones with a bird here.
    TaskManager.TasksModel {
        id: tasksOnThisScreen
        groupMode: tasks.groupMode
        sortMode: tasks.sortMode
        filterByActivity: true
        activity: activityInfo.currentActivity
        filterByScreen: true
        screenGeometry: Qt.rect(root.Screen.virtualX, root.Screen.virtualY, root.Screen.width, root.Screen.height)
        onCountChanged: assignSeats.start()
        onDataChanged: assignSeats.start()
    }

    // Everything here pauses while you cannot see it.
    readonly property bool covered: isBehindWindow || isBehindLockScreen
    property bool isBehindWindow: false          // a maximised or full screen one, on this screen
    property bool isBehindLockScreen: false
    property bool hasShadows: false              // there are windows that throw one

    DBus.SignalWatcher {
        busType: DBus.BusType.Session
        service: "org.freedesktop.ScreenSaver"
        path: "/org/freedesktop/ScreenSaver"
        iface: "org.freedesktop.ScreenSaver"

        function dbusActiveChanged(isLocked) {
            root.isBehindLockScreen = Boolean(isLocked) && !Wire.locked;     // the lock screen has a wallpaper too, which is not
        }
    }

    // Changes come in bursts, so this collects them for a moment.
    Timer {
        id: assignSeats
        interval: 60
        onTriggered: {
            const Role = TaskManager.AbstractTasksModel;
            const windowsOnDesktop = [0, 0, 0, 0];
            let isBehindWindow = false;
            let hasShadows = false;

            for (let i = 0; i < tasks.count; i++) {
                const task = tasks.makeModelIndex(i);
                windowsOnDesktop[root.desktopOf(tasks, task) % 4]++;

                const desktops = tasks.data(task, Role.VirtualDesktops) || [];
                const isOnThisDesktop = root.isOnAllDesktops(tasks, task) || desktops.includes(desktopInfo.currentDesktop);
                if (!isOnThisDesktop || tasks.data(task, Role.IsMinimized))
                    continue;
                if (!tasks.data(task, Role.IsMaximized) && !tasks.data(task, Role.IsFullScreen))
                    hasShadows = true;
                else if (root.isOnThisScreen(tasks.data(task, Role.ScreenGeometry)))
                    isBehindWindow = true;
            }

            const windowsWithBird = [];
            for (let i = 0; i < tasksOnThisScreen.count; i++) {
                const task = tasksOnThisScreen.makeModelIndex(i);
                windowsWithBird.push({
                    id: String(tasksOnThisScreen.data(task, Role.WinIdList)),
                    desktop: root.desktopOf(tasksOnThisScreen, task)
                });
            }

            root.seats = root.findSeats(windowsWithBird);
            root.isBehindWindow = isBehindWindow;
            root.hasShadows = hasShadows;
            Wire.windows = windowsOnDesktop;
        }
    }
    function isOnAllDesktops(model, task) {
        const desktops = model.data(task, TaskManager.AbstractTasksModel.VirtualDesktops) || [];
        return model.data(task, TaskManager.AbstractTasksModel.IsOnAllVirtualDesktops) || !desktops.length;
    }
    function desktopOf(model, task) {
        if (isOnAllDesktops(model, task))
            return Wire.desktop;
        const desktops = model.data(task, TaskManager.AbstractTasksModel.VirtualDesktops);
        return Math.max(0, desktopInfo.desktopIds.indexOf(desktops[0]));
    }
    function isOnThisScreen(screen) {
        return !screen || (screen.x === root.Screen.virtualX && screen.y === root.Screen.virtualY);
    }
    Connections {
        target: Wire
        function onDesktopChanged() {
            assignSeats.start();
        }
    }

    // ---------------------------------------------------------------- where the birds sit

    // A bird sits on the wire of its window's desktop. When that is full, it borrows a place on the nearest wire that is not.
    // When all four are full, everyone moves closer together and gets smaller. So birds never overlap.

    readonly property int comfortable: 9   // birds on a wire
    readonly property real firstSeat: 0.12
    readonly property real lastSeat: 0.92

    property var seats: []                 // one for every window, in the order of `tasksOnThisScreen`: see findSeats()
    property var seatOfWindow: ({})        // window id -> its seat, so that birds stay where they are when others come and go

    // For every window: {wire, slot, t, desktop, room}, where `t` is for Town.wireAt() and `room` is the size a bird can have.
    function findSeats(windows) {
        const slots = Math.max(comfortable, Math.ceil(windows.length / 4));
        const taken = [new Set(), new Set(), new Set(), new Set()];
        const seats = windows.map(() => null);

        function sit(i, wire, slot) {
            if (seats[i] || slot < 0 || slot >= slots || taken[wire].has(slot))
                return;
            taken[wire].add(slot);
            const length = street.wireAt(wire, 1).x / street.unit;
            const gap = slots === comfortable ? 0.08 : (lastSeat - firstSeat) / slots;
            seats[i] = {
                wire: wire,
                slot: slot,
                t: slots === comfortable ? looseSeat(wire, slot) : firstSeat + (slot + 0.5) * gap,
                desktop: windows[i].desktop,
                room: gap * length * 0.9
            };
        }
        function sitAnywhereOn(i, wire) {
            for (let slot = 0; slot < slots && !seats[i]; slot++)
                sit(i, wire, slot);
        }

        const home = i => windows[i].desktop % 4;
        const before = i => seatOfWindow[windows[i].id];
        const everyone = windows.map((window, i) => i);

        // those who belong on a wire come first, and whoever has a seat keeps it
        everyone.filter(i => before(i) && before(i).wire === home(i)).forEach(i => sit(i, home(i), before(i).slot));
        everyone.forEach(i => sitAnywhereOn(i, home(i)));
        everyone.filter(i => !seats[i] && before(i)).forEach(i => sit(i, before(i).wire, before(i).slot));
        for (const distance of [1, 2, 3]) {
            for (const wire of [0, 1, 2, 3])
                everyone.filter(i => Math.abs(wire - home(i)) === distance).forEach(i => sitAnywhereOn(i, wire));
        }

        const remembered = {};
        windows.forEach((window, i) => remembered[window.id] = seats[i]);
        seatOfWindow = remembered;
        return seats;
    }

    // In loose groups of three, and not in the same places on every wire. Works for the first nine.
    function looseSeat(wire, slot) {
        const group = Math.floor(slot / 3);
        const unevenness = slot % 3 * 0.021;
        return 0.15 + (slot * 0.067 + group * 0.06 + unevenness + wire * 0.045) % 0.78;
    }

    // Where a bird that was shooed can land without sitting on another one. If there is no such place, back where it was.
    function landingPlace(bird, direction) {
        const needed = 50 * street.unit / street.wireAt(bird.wire, 1).x;
        const others = [];
        for (let i = 0; i < windowBirds.count; i++) {
            const other = windowBirds.itemAt(i);
            if (other && other !== bird && other.wire === bird.wire)
                others.push(other.t);
        }
        for (const way of [direction, -direction]) {
            for (let distance = 0.035 + Math.random() * 0.05; distance < 0.3; distance += 0.01) {
                const t = bird.t + way * distance;
                if (t > firstSeat && t < lastSeat && others.every(other => Math.abs(other - t) > needed))
                    return t;
            }
        }
        return bird.t;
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

    // ---------------------------------------------------------------- the extra bird and the girl

    // Sometimes there is one bird more than there are windows. It comes more often at night.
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
    readonly property var freeGirlPlaces: Wire.locked ? girlPlaces.filter(isBesideClock) : girlPlaces
    property real girlChoice: Math.random()
    readonly property var girlPlace: freeGirlPlaces[Math.floor(girlChoice * freeGirlPlaces.length)] ?? girlPlaces[0]
    readonly property var girl: Wire.stare ? girlStaring : girlPlace

    // On the lock screen the time and the music are at the left. She stays to the right of them.
    function isBesideClock(place) {
        const halfHerWidth = place.height * street.height * 200 / 520 / 2;
        const clockEnd = 620 * street.unit;
        return street.sx(place.u) - halfHerWidth > clockEnd;
    }
    Timer {
        interval: 300000
        repeat: true
        running: true
        onTriggered: if (!Wire.open) root.girlChoice = Math.random()
    }

    // Asks our own service inside KWin: see desktop/window-frame/cursor.h. Without it nothing happens.
    function askKWin(question, details, onAnswer) {
        DBus.SessionBus.asyncCall({
            service: "org.kde.KWin",
            path: "/org/denchu/Cursor",
            iface: "org.denchu.Cursor",
            member: question,
            arguments: details
        }, reply => onAnswer(reply.value), () => {});
    }
    property real refreshRate: 60
    function askRefreshRate() {
        const corner = [new DBus.int32(root.Screen.virtualX), new DBus.int32(root.Screen.virtualY)];
        askKWin("refreshRate", corner, rate => root.refreshRate = Math.max(30, Number(rate) || 60));
    }
    Component.onCompleted: askRefreshRate()
    Screen.onNameChanged: askRefreshRate()
    Screen.onVirtualXChanged: askRefreshRate()

    // She looks at the mouse. Only KWin knows where that is.
    readonly property bool girlCanShow: !Wire.locked && (flood > 0 || hasShadows)
    property point gaze: Qt.point(0, 0)
    Timer {
        running: root.girlCanShow && !root.covered
        interval: 33
        repeat: true
        onTriggered: {
            root.askKWin("position", [], position => root.lookAt(position[0], position[1]));
        }
    }
    function lookAt(cursorX, cursorY) {
        const eyesX = street.sx(girl.u);
        const eyesY = street.sy(girl.v) - girl.height * street.height * (1 - 113 / 520);
        const x = cursorX - root.Screen.virtualX - eyesX;
        const y = cursorY - root.Screen.virtualY - eyesY;
        const farAway = 260 * street.unit;
        const distance = Math.max(farAway, Math.hypot(x, y));
        gaze = Qt.point(x / distance, y / distance);
    }

    // ---------------------------------------------------------------- the picture

    signal startled(int wire, real t, int culprit)   // a bird was shooed; the ones next to it jump

    Town {
        id: street
        anchors.fill: parent
        running: !root.covered
        framesPerSecond: Wire.locked ? 30 : 60
        load: Wire.cpu
        traffic: Wire.traffic
        current: Wire.desktop
        words: root.programs
        flood: root.flood
        girlU: root.girl.u
        girlV: root.girl.v
        girlH: root.girl.height
        gaze: root.gaze

        casters: Repeater {
            model: tasks

            WindowShadow {
                town: street
                screenCorner: root.screenCorner
                currentDesktop: desktopInfo.currentDesktop
                delay: 2.2 * 1000 / root.refreshRate   // the wallpaper is 2.2 frames late, as measured at 60 Hz
            }
        }

        birds: [
            Repeater {
                id: windowBirds
                model: Wire.locked ? 0 : tasksOnThisScreen   // on the lock screen the birds are the letters that you type

                WindowBird {
                    id: bird
                    town: street

                    screenCorner: root.screenCorner
                    onShooed: direction => {
                        root.startled(wire, t, index);
                        flyAway(root.landingPlace(bird, direction));
                    }
                    onActivated: tasksOnThisScreen.requestActivate(tasksOnThisScreen.makeModelIndex(index))
                    Component.onDestruction: {
                        if (typeof street !== "undefined" && street)   // not when the whole wallpaper goes away
                            root.sayGoodbye(bird);
                    }

                    Connections {
                        target: root
                        function onStartled(wire, t, culprit) {
                            if (wire === bird.wire && culprit !== bird.index && Math.abs(t - bird.t) < 0.11)
                                bird.jump();
                        }
                        function onSeatsChanged() {
                            bird.sitDown(root.seats[bird.index]);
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

    readonly property point screenCorner: Qt.point(Screen.virtualX, Screen.virtualY)

    // A window was closed, or it went to another monitor. Then its bird waits here until the wallpaper there has a seat for it.
    property var birdsWithoutSeat: ({})   // window id -> the bird that waits or crosses

    function sayGoodbye(bird) {
        const place = Wire.birdPlaces[bird.windowId];
        const isElsewhere = place && place.screen !== bird.screenName;
        if (!bird.visible || isElsewhere)
            return;
        const isOpen = isWindowOpen(bird.windowId);
        if (isOpen)
            Wire.birdPlaces[bird.windowId] = bird.place();
        else
            delete Wire.birdPlaces[bird.windowId];
        const properties = { startX: bird.x, startY: bird.y, size: bird.size, mirrored: bird.mirrored, isWaiting: isOpen };
        const departing = departingBird.createObject(root, Object.assign(properties, { windowId: bird.windowId }));
        if (isOpen)
            birdsWithoutSeat[bird.windowId] = departing;
    }
    function isWindowOpen(windowId) {
        for (let i = 0; i < tasks.count; i++) {
            if (String(tasks.data(tasks.makeModelIndex(i), TaskManager.AbstractTasksModel.WinIdList)) === windowId)
                return true;
        }
        return false;
    }
    Connections {
        target: Wire
        function onBirdCrosses(windowId, from, to) {
            root.birdsWithoutSeat[windowId]?.stop();
            const details = { windowId: windowId, from: from, to: to, screenCorner: root.screenCorner };
            root.birdsWithoutSeat[windowId] = crossingBird.createObject(root, details);
        }
        function onBirdLanded(windowId) {
            root.birdsWithoutSeat[windowId]?.stop();
            delete root.birdsWithoutSeat[windowId];
        }
    }
    Component {
        id: crossingBird

        CrossingBird {}
    }

    // Flies away and is gone
    Component {
        id: departingBird

        Crow {
            id: departing
            required property real startX
            required property real startY
            required property string windowId
            property bool isWaiting: false
            property real progress: 0

            flying: !isWaiting
            x: startX - progress * street.width * 0.5
            y: startY - progress * street.height * 0.5

            function stop() {
                visible = false;   // destroy() can take a frame
                destroy();
            }
            Timer {   // nobody has a seat for it: the other monitor may have another wallpaper
                running: departing.isWaiting
                interval: 400
                onTriggered: {
                    delete root.birdsWithoutSeat[departing.windowId];
                    delete Wire.birdPlaces[departing.windowId];
                    departing.isWaiting = false;
                }
            }
            NumberAnimation on progress {
                running: !departing.isWaiting
                from: 0
                to: 1
                duration: 1500
                easing.type: Easing.InQuad
                onFinished: departing.destroy()
            }
        }
    }
}
