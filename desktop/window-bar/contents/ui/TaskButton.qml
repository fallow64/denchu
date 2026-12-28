import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.taskmanager as TaskManager
import org.denchu

// One app in the bar, open or pinned. The dots on the wire are its windows, and the bright one is the window you are using.
//
// Click: switch to it, or minimise it. With several windows: the one you used last, then the next one with every further click.
// Middle click or Shift+click: open another one. Right click: menu. Scroll: next window. Hover: pictures of its windows.
// Drag: move it along the bar.
Item {
    id: button

    required property int index
    required property var model
    required property var tasks          // the TasksModel
    required property var menu           // the TaskMenu
    required property real unit         // 1 when the bar is 48 high
    required property Item previews      // the WindowPreviews
    required property real iconWidth
    required property real widestNamed   // 0 if there is no room for names
    required property BarWire barWire    // the icon and name are centred above it

    signal scrolled(int step)
    signal dragged(real left)   // where the mouse has pulled its left edge, in the row of buttons

    readonly property bool isWindow: model.IsWindow === true
    readonly property bool isActive: model.IsActive === true
    readonly property bool isMinimized: model.IsMinimized === true
    readonly property bool wantsAttention: model.IsDemandingAttention === true
    readonly property bool isGroup: model.IsGroupParent === true   // several windows of one app
    readonly property int windowCount: isGroup ? model.ChildCount : isWindow ? 1 : 0

    readonly property real fullWidth: name.x + Math.ceil(name.implicitWidth) + 14 * unit   // what the whole name needs
    readonly property bool showsName: isWindow && widestNamed > 0

    property int activeWindow: -1   // its place among windows(), because a group does not tell which of them is active
    function updateActiveWindow() {
        if (isGroup)
            activeWindow = windows().findIndex(window => tasks.data(window, TaskManager.AbstractTasksModel.IsActive));
        else
            activeWindow = isActive ? 0 : -1;
    }
    // the windows of a group, in the order in which they were opened
    function windows() {
        const indexes = [];
        for (let i = 0; i < windowCount; i++)
            indexes.push(tasks.makeModelIndex(index, i));
        return indexes;
    }
    function activateNextOfGroup() {
        const all = windows();
        if (activeWindow >= 0) {
            tasks.requestActivate(all[(activeWindow + 1) % all.length]);
            return;
        }
        const lastUsed = window => tasks.data(window, TaskManager.AbstractTasksModel.LastActivated)?.getTime() || 0;
        tasks.requestActivate(all.reduce((latest, window) => lastUsed(window) > lastUsed(latest) ? window : latest));
    }
    Component.onCompleted: updateActiveWindow()
    Timer {
        id: activeWindowUpdate
        interval: 0   // once, after all the changes that come together
        onTriggered: button.updateActiveWindow()
    }
    onIndexChanged: activeWindowUpdate.restart()
    onWindowCountChanged: {
        activeWindowUpdate.restart();
        publishPlace.restart();
    }
    Connections {
        target: button.tasks
        function onDataChanged() {
            activeWindowUpdate.restart();
        }
        function onLayoutChanged() {   // the apps have been sorted again, so this may be another app now
            activeWindowUpdate.restart();
        }
    }

    readonly property real brightness: {
        if (wantsAttention || isActive || mouse.containsMouse)
            return 1;
        if (isMinimized)
            return 0.4;
        return isWindow ? 0.72 : 0.6;
    }

    readonly property real settledWidth: showsName ? Math.min(widestNamed, fullWidth) : iconWidth
    width: settledWidth
    Behavior on width {
        NumberAnimation {
            duration: 170
            easing.type: Easing.OutCubic
        }
    }

    Kirigami.Icon {
        id: icon
        x: (button.iconWidth - width) / 2
        y: (button.barWire.restingY - height) / 2 + 1
        width: Math.round(30 * button.unit)
        height: width
        roundToIconSize: false
        source: button.model.decoration
        opacity: button.brightness

        Behavior on opacity {
            NumberAnimation {
                duration: 120
            }
        }
        SequentialAnimation on scale {   // it pulses while the app starts
            running: button.model.IsStartup === true
            loops: Animation.Infinite
            alwaysRunToEnd: true
            NumberAnimation {
                to: 0.8
                duration: 260
            }
            NumberAnimation {
                to: 1
                duration: 260
            }
        }
    }
    Text {
        id: name
        x: 47 * button.unit
        width: Math.max(0, button.width - x - 12 * button.unit)
        anchors.verticalCenter: icon.verticalCenter
        visible: button.showsName
        text: button.model.AppName || button.model.display || ""
        textFormat: Text.PlainText
        elide: Text.ElideRight
        font.family: Wire.sans
        font.pixelSize: 14 * button.unit
        color: button.wantsAttention ? Wire.caution : button.isActive ? Wire.enamel : Wire.bone
        opacity: button.brightness
    }

    // The dots, five at most. The last one then stands for all further windows.
    Repeater {
        id: dots
        model: Math.min(5, button.windowCount)

        Rectangle {
            required property int index
            readonly property real middle: button.iconWidth / 2 + (index - (dots.count - 1) / 2) * 8 * button.unit

            readonly property bool isCurrent: index === Math.min(button.activeWindow, dots.count - 1)

            width: (isCurrent ? 6.4 : 5.2) * button.unit
            height: width
            radius: width / 2
            x: middle - width / 2
            y: button.barWire.heightAt(button.parent.x + button.x + middle) - height / 2
            color: button.wantsAttention ? Wire.caution : isCurrent ? Wire.enamel : "#8a8899"   // the grey of the wire
        }
    }

    PlasmaCore.ToolTipArea {
        id: toolTip
        anchors.fill: parent
        location: Plasmoid.location
        active: !mouse.dragging
        interactive: button.isWindow   // stays open while the mouse is on it
        mainItem: button.isWindow ? button.previews : null
        onAboutToShow: button.previews.button = button
        icon: button.model.decoration
        mainText: button.model.AppName || button.model.display || ""
        subText: button.model.GenericName || ""

        Connections {
            target: button.previews
            enabled: button.previews.button === button
            function onDone() {
                toolTip.hideImmediately();
            }
        }

        MouseArea {   // inside the tooltip's area, or that would not notice the mouse
            id: mouse

            readonly property var task: button.tasks.makeModelIndex(button.index)
            property real pressedAt
            property bool dragging: false

            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton

            onPressed: event => {
                pressedAt = event.x;
                dragging = false;
                toolTip.hideImmediately();
                if (event.button === Qt.RightButton)
                    button.menu.openFor(button, button.tasks.makePersistentModelIndex(button.index), event);
            }
            onPositionChanged: event => {
                if (!(pressedButtons & Qt.LeftButton))
                    return;
                if (Math.abs(event.x - pressedAt) > 14)
                    dragging = true;
                if (dragging)
                    button.dragged(mapToItem(button.parent, event.x - pressedAt, 0).x);
            }
            onReleased: if (dragging) button.tasks.syncLaunchers()   // saves the order of the pinned apps
            onClicked: event => {
                if (dragging || event.button === Qt.RightButton)
                    return;
                if (event.button === Qt.MiddleButton || (event.modifiers & Qt.ShiftModifier))
                    button.tasks.requestNewInstance(task);
                else if (button.isGroup)
                    button.activateNextOfGroup();
                else if (button.isActive)
                    button.tasks.requestToggleMinimized(task);
                else
                    button.tasks.requestActivate(task);
            }
            onWheel: wheel => wheelSteps.turn(wheel)

            readonly property WheelSteps wheelSteps: WheelSteps {
                onStepped: down => button.scrolled(down ? 1 : -1)
            }
        }
    }

    // Tells KWin where this button is, for animations that go to it.
    onXChanged: publishPlace.restart()
    onWidthChanged: publishPlace.restart()
    Timer {
        id: publishPlace
        interval: 400
        onTriggered: {
            if (!button.isWindow)
                return;
            const corner = button.mapToGlobal(0, 0);
            const place = Qt.rect(corner.x, corner.y, button.width, button.height);
            button.tasks.requestPublishDelegateGeometry(button.tasks.makeModelIndex(button.index), place, button);
        }
    }
}
