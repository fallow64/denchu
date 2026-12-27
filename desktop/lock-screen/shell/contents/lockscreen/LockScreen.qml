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
    property string waitingPassword    // typed while PAM still makes you wait for the last wrong one
    property int leavingBirds: 0       // the letters of a wrong password, while they fly away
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
        answerTookTooLong.stop();
        waitingPassword = "";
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
            answerTookTooLong.stop();
            root.leavingBirds = password.text.length;
            root.startOver();
            root.message = "wrong password";
            Wire.scare();
            authenticator.startAuthenticating();
        }
        function onInPasswordDelayChanged() {
            if (!authenticator.inPasswordDelay && root.waitingPassword) {
                authenticator.respond(root.waitingPassword);
                root.waitingPassword = "";
                answerTookTooLong.restart();
            }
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

    // You can type again at once. New birds come when the old ones are gone.
    Connections {
        target: Wire
        function onScared() {
            root.leavingBirds = 0;
        }
    }
    Binding {
        target: Wire
        property: "typed"
        value: root.leavingBirds || password.text.length
    }

    // A password that arrives when PAM is not asking for one is lost without an error. So keep it asking, and if there is no
    // answer at all, let you type it again.
    Timer {
        interval: 1000
        repeat: true
        running: !authenticator.unlocked
        onTriggered: authenticator.startAuthenticating()
    }
    Timer {
        id: answerTookTooLong
        interval: 10000
        onTriggered: {
            root.startOver();
            root.message = "no answer, try again";
        }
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

        onTextEdited: {
            root.message = "";
            if (text.length === 1)
                authenticator.startAuthenticating();
        }
        onAccepted: {
            if (!text)
                return;
            enabled = false;
            if (authenticator.inPasswordDelay) {
                root.waitingPassword = text;
            } else {
                authenticator.respond(text);
                answerTookTooLong.restart();
            }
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
