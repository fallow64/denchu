import QtQuick
import org.denchu

// The login screen. SDDM provides `sddm`, `userModel` and `sessionModel`.
FocusScope {
    id: root

    property int userIndex: Math.max(0, userModel.lastIndex)
    property int sessionIndex: Math.max(0, sessionModel.lastIndex)
    property string userName
    property string sessionName
    property string message
    property int leavingBirds: 0       // the letters of a wrong password, while they fly away
    readonly property real unit: height / 1080

    width: 1920
    height: 1080
    focus: true
    Component.onCompleted: password.forceActiveFocus()

    function startOver() {
        password.text = "";
        password.enabled = true;
        password.forceActiveFocus();
    }
    function chooseUser(step) {
        userIndex = (userIndex + step + userModel.count) % userModel.count;
        password.forceActiveFocus();
    }

    // SDDM's models can only be read by a delegate, so these invisible items pick out the names.
    Repeater {
        model: userModel
        Item {
            id: user
            required property int index
            required property string name
            Binding {
                target: root
                property: "userName"
                value: user.name
                when: user.index === root.userIndex
            }
        }
    }
    Repeater {
        id: sessions
        model: sessionModel
        Item {
            id: session
            required property int index
            required property string name
            Binding {
                target: root
                property: "sessionName"
                value: session.name
                when: session.index === root.sessionIndex
            }
        }
    }

    // It starts all dark and clears up. Logging in makes it dark again, and the splash screen goes on from there.
    Town {
        id: town
        anchors.fill: parent
        current: Math.min(3, Math.floor((password.text.length - 1) / 12))   // the wire the next bird lands on
        hasGirl: false
        framesPerSecond: 30
        flood: 2.6
        floodOrigin: Qt.point(0.03, 0.5)

        birds: Flock {
            id: flock
            town: town
            count: Math.min(48, root.leavingBirds || password.text.length)     // 48 is how many fit
            onGone: root.leavingBirds = 0
        }

        NumberAnimation on flood {
            from: 2.6
            to: 0
            duration: 1500
            easing.type: Easing.InOutQuad
        }
    }
    NumberAnimation {
        id: goDark
        target: town
        property: "flood"
        to: 2.6
        duration: 700
        easing.type: Easing.InOutQuad
    }

    Connections {
        target: sddm
        function onLoginFailed() {
            root.leavingBirds = password.text.length;
            root.startOver();                       // you can type again at once
            root.message = "wrong password";
            flock.scare();
            goDark.stop();
            town.flood = 0;
        }
        function onLoginSucceeded() {
            root.message = "";
            goDark.start();
        }
    }

    // Invisible: the birds show what you typed.
    TextInput {
        id: password
        width: 1
        height: 1
        opacity: 0
        focus: true
        echoMode: TextInput.Password
        cursorVisible: false
        onTextEdited: root.message = ""
        onAccepted: {
            enabled = false;
            sddm.login(root.userName, text, root.sessionIndex);
        }
        Keys.onEscapePressed: text = ""
        Keys.onUpPressed: root.chooseUser(-1)
        Keys.onDownPressed: root.chooseUser(1)
    }
    MouseArea {
        anchors.fill: parent
        onClicked: password.forceActiveFocus()
    }

    BigClock {
        screen: root
    }

    NamePlate {
        screen: root
        name: root.userName
        message: root.message || (password.text ? "press return" : "type your password")
        isWarning: root.message !== ""

        MouseArea {
            anchors.fill: parent
            onClicked: root.chooseUser(1)
        }
    }

    Row {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 26 * root.unit
        spacing: 8 * root.unit

        SmallButton {
            text: root.sessionName
            unit: root.unit
            visible: sessions.count > 1
            onClicked: root.sessionIndex = (root.sessionIndex + 1) % sessions.count
        }
        SmallButton {
            text: "sleep"
            unit: root.unit
            visible: sddm.canSuspend
            onClicked: sddm.suspend()
        }
        SmallButton {
            text: "restart"
            unit: root.unit
            visible: sddm.canReboot
            onClicked: sddm.reboot()
        }
        SmallButton {
            text: "shut down"
            unit: root.unit
            visible: sddm.canPowerOff
            onClicked: sddm.powerOff()
        }
    }
}
