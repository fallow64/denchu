import QtQuick
import org.kde.coreaddons as KCoreAddons
import org.kde.plasma.private.sessions
import org.denchu

// The lock screen: the street, with the shadows of your windows still on it (that part is the wallpaper), the time, what
// is playing, and the name plate from the login screen. Just type; every letter is a bird.
// kscreenlocker provides `authenticator`.
Item {
    id: root

    // kscreenlocker expects these to exist
    property bool debug: false
    property string notification
    property bool viewVisible: false
    signal clearPassword
    signal notificationRepeated

    property string message
    readonly property real unit: height / 1080

    implicitWidth: 800
    implicitHeight: 600

    Component.onCompleted: {
        Wire.locked = true;
        listen();
    }
    onViewVisibleChanged: if (viewVisible) listen()
    onClearPassword: startOver()

    function listen() {
        authenticator.startAuthenticating();
        password.forceActiveFocus();
    }
    function startOver() {
        password.text = "";
        password.enabled = true;
        password.forceActiveFocus();
    }

    Connections {
        target: authenticator

        function onSucceeded() {
            authenticator.stopAuthenticating();
            Qt.quit();
        }
        function onFailed(kind) {
            if (kind !== 0)   // not the password but a fingerprint reader or a smart card
                return;
            root.message = "wrong password";
            Wire.scare();
            birdsTookTooLong.restart();
            authenticator.startAuthenticating();
        }
        function onInfoMessageChanged() {
            if (authenticator.infoMessage)
                root.message = authenticator.infoMessage;
        }
        function onErrorMessageChanged() {
            if (authenticator.errorMessage)
                root.message = authenticator.errorMessage;
        }
    }

    // After a wrong password the field is empty and usable again once the birds are gone. Being able to unlock must not depend
    // on an animation, so it also happens without them.
    Connections {
        target: Wire
        function onScared() {
            birdsTookTooLong.stop();
            root.startOver();
        }
    }
    Timer {
        id: birdsTookTooLong
        interval: 1500
        onTriggered: root.startOver()
    }

    SessionManagement {
        id: session
        onAboutToSuspend: root.startOver()
    }
    KCoreAddons.KUser {
        id: user
    }

    MouseArea {
        anchors.fill: parent
        onClicked: password.forceActiveFocus()
    }
    TextInput {
        id: password
        width: 1
        height: 1
        opacity: 0
        focus: true
        echoMode: TextInput.Password
        cursorVisible: false
        inputMethodHints: Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText

        onTextChanged: Wire.typed = text.length
        onTextEdited: {
            root.message = "";
            if (text.length === 1)
                authenticator.startAuthenticating();
        }
        onAccepted: {
            if (!text)
                return;
            enabled = false;
            authenticator.respond(text);
        }
        Keys.onEscapePressed: text = ""
    }

    BigClock {
        id: clock
        screen: root
    }

    NowPlaying {
        id: music
    }
    Column {
        anchors.left: clock.left
        anchors.top: clock.bottom
        anchors.topMargin: 34 * root.unit
        spacing: 6 * root.unit
        visible: music.hasMusic

        Text {
            width: Math.min(implicitWidth, 420 * root.unit)
            text: music.artist ? music.title + " – " + music.artist : music.title
            textFormat: Text.PlainText
            elide: Text.ElideRight
            font.family: Wire.sans
            font.pixelSize: 17 * root.unit
            color: clock.textColor
        }
        MusicButtons {
            x: -9 * root.unit   // lines up the first icon, not its button, with the text
            music: music
            buttonWidth: 40 * root.unit
            buttonHeight: 32 * root.unit
            iconSize: 22 * root.unit
        }
    }

    NamePlate {
        screen: root
        name: user.loginName
        message: {
            if (root.message)
                return root.message;
            if (!password.enabled)
                return "…";
            return password.text ? "press return" : "type your password";
        }
        isWarning: root.message !== ""
    }

    SmallButton {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 26 * root.unit
        text: "sleep"
        unit: root.unit
        visible: session.canSuspend
        onClicked: session.suspend()
    }
}
