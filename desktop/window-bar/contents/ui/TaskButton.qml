import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.denchu

// One window or pinned app in the bar.
//
// Click: switch to it, or minimise it. Middle click or Shift+click: open another one. Right click: menu. Scroll: next window.
// Drag: move it along the bar.
Item {
    id: button

    required property int index
    required property var model
    required property var tasks          // the TasksModel
    required property var menu           // the TaskMenu
    required property real unit         // 1 when the bar is 48 high
    required property real iconWidth
    required property real windowWidth
    required property real wireY         // the icon and title are centred above this

    signal scrolled(int step)

    readonly property bool isWindow: model.IsWindow === true
    readonly property bool isActive: model.IsActive === true
    readonly property bool isMinimized: model.IsMinimized === true
    readonly property bool wantsAttention: model.IsDemandingAttention === true
    readonly property bool showsTitle: isWindow && width > 96 * unit

    readonly property real brightness: {
        if (wantsAttention || isActive || mouse.containsMouse)
            return 1;
        if (isMinimized)
            return 0.4;
        return isWindow ? 0.72 : 0.6;
    }

    width: isWindow ? windowWidth : iconWidth
    Behavior on width {
        NumberAnimation {
            duration: 170
            easing.type: Easing.OutCubic
        }
    }

    Kirigami.Icon {
        id: icon
        x: button.showsTitle ? 9 * button.unit : (button.width - width) / 2
        y: (button.wireY - height) / 2 + 1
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
        anchors.left: icon.right
        anchors.leftMargin: 8 * button.unit
        anchors.right: parent.right
        anchors.rightMargin: 10 * button.unit
        anchors.verticalCenter: icon.verticalCenter
        visible: button.showsTitle
        text: {
            const title = button.model.display || "";
            return title.length > 2 ? title : button.model.AppName || title;   // a title like "~" says nothing
        }
        textFormat: Text.PlainText
        elide: Text.ElideRight
        font.family: Wire.sans
        font.pixelSize: 14 * button.unit
        color: button.wantsAttention ? Wire.caution : button.isActive ? Wire.enamel : Wire.bone
        opacity: button.brightness
    }

    PlasmaCore.ToolTipArea {
        anchors.fill: parent
        location: Plasmoid.location
        icon: button.model.decoration
        mainText: button.model.AppName || button.model.display || ""
        subText: button.isWindow ? button.model.display : button.model.GenericName || ""
    }

    MouseArea {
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
            if (event.button === Qt.RightButton)
                button.menu.openFor(button, button.tasks.makePersistentModelIndex(button.index), event);
        }
        onPositionChanged: event => {
            if (!(pressedButtons & Qt.LeftButton))
                return;
            if (Math.abs(event.x - pressedAt) > 14)
                dragging = true;
            if (dragging)
                dragTo(mapToItem(button.parent, event.x, event.y).x);
        }
        onClicked: event => {
            if (dragging || event.button === Qt.RightButton)
                return;
            if (event.button === Qt.MiddleButton || (event.modifiers & Qt.ShiftModifier))
                button.tasks.requestNewInstance(task);
            else if (button.isActive)
                button.tasks.requestToggleMinimized(task);
            else
                button.tasks.requestActivate(task);
        }
        onWheel: wheel => wheelSteps.turn(wheel)

        readonly property WheelSteps wheelSteps: WheelSteps {
            onStepped: down => button.scrolled(down ? 1 : -1)
        }

        // Changes places with the button at `x`, once the mouse is well inside it. (At its edge they would flicker back and forth.)
        function dragTo(x) {
            const other = button.parent.childAt(x, 4);
            if (!other || other === button || other.index === undefined)
                return;
            if (Math.abs(x - other.x - other.width / 2) < other.width / 3) {
                button.tasks.move(button.index, other.index);
                button.tasks.syncLaunchers();
            }
        }
    }

    // Tells KWin where this button is, for animations that go to it.
    Timer {
        running: button.isWindow
        interval: 400
        onTriggered: {
            const corner = button.mapToGlobal(0, 0);
            const place = Qt.rect(corner.x, corner.y, button.width, button.height);
            button.tasks.requestPublishDelegateGeometry(button.tasks.makeModelIndex(button.index), place, button);
        }
    }
}
