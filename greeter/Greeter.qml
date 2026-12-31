import Quickshell
import Quickshell.Services.Greetd
import QtQuick

// Greeter boot berbasis Quickshell (dijalankan oleh greetd di dalam cage)
FloatingWindow {
  id: greeter

  // Palet gelap lavender (mengikuti fallback Theme.qml)
  readonly property color colBg: "#17131c"
  readonly property color colCard: "#282230"
  readonly property color colAccent: "#c9b6f2"
  readonly property color colFg: "#ebe6f0"
  readonly property color colDim: "#8a8095"

  property string username: "teguh"
  property string password: ""
  property string status: ""
  property string error: ""
  property bool busy: false
  property bool launching: false
  property string submittedPassword: ""
  property string pendingUser: ""
  property bool promptPending: false
  property string clockText: "--:--"
  property string dateText: "-"

  readonly property var daysId: ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
  readonly property var monthsId: ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

  function pad(n) {
    return n < 10 ? "0" + n : String(n)
  }

  function updateClock() {
    const d = new Date()
    greeter.clockText = greeter.pad(d.getHours()) + ":" + greeter.pad(d.getMinutes())
    greeter.dateText = greeter.daysId[d.getDay()] + ", " + greeter.pad(d.getDate()) + " "
      + greeter.monthsId[d.getMonth()] + " " + d.getFullYear()
  }

  function friendlyError(msg) {
    const raw = String(msg ?? "").trim()
    if (raw === "") return ""
    if (/login incorrect/i.test(raw)) return "Incorrect password"
    if (/authentication failure/i.test(raw)) return "Authentication failed"
    if (/timed out|timeout/i.test(raw)) return "Authentication timed out"
    return raw
  }

  function submit() {
    if (!Greetd.available) {
      greeter.error = "greetd service unavailable"
      return
    }
    if (greeter.busy || greeter.launching) return
    const u = String(greeter.username ?? "").trim()
    if (u === "") {
      greeter.error = "Enter username"
      usernameInput.forceActiveFocus()
      return
    }
    if (greeter.password === "") {
      greeter.error = "Enter password"
      passwordInput.forceActiveFocus()
      return
    }
    greeter.error = ""
    greeter.status = "Checking..."
    greeter.pendingUser = u
    greeter.submittedPassword = greeter.password
    greeter.promptPending = true
    greeter.busy = true
    Greetd.createSession(u)
  }

  function resetFocus() {
    if (greeter.username.trim() === "") usernameInput.forceActiveFocus()
    else passwordInput.forceActiveFocus()
  }

  Connections {
    target: Greetd

    function onAuthMessage(message, error, responseRequired, echoResponse) {
      if (error) {
        greeter.error = greeter.friendlyError(message) || "Authentication failed"
        greeter.status = ""
        return
      }
      if (responseRequired) {
        greeter.status = String(message ?? "").trim() || "Checking..."
        if (greeter.promptPending) {
          greeter.promptPending = false
          Greetd.respond(echoResponse ? greeter.pendingUser : greeter.submittedPassword)
        }
      } else if (String(message ?? "").trim() !== "") {
        greeter.status = String(message).trim()
      }
    }

    function onAuthFailure(message) {
      greeter.busy = false
      greeter.launching = false
      greeter.promptPending = false
      greeter.error = greeter.friendlyError(message) || "Incorrect password"
      greeter.status = ""
      greeter.password = ""
      passwordInput.text = ""
      if (Greetd.state !== GreetdState.Inactive) Greetd.cancelSession()
      passwordInput.forceActiveFocus()
    }

    function onReadyToLaunch() {
      if (greeter.launching) return
      greeter.launching = true
      greeter.busy = true
      greeter.error = ""
      greeter.status = "Signed in — starting Hyprland..."
      Greetd.launch(
        ["/usr/sbin/uwsm", "start", "-e", "-D", "Hyprland", "hyprland.desktop"],
        [
          "XDG_SESSION_TYPE=wayland",
          "XDG_SESSION_CLASS=user",
          "XDG_CURRENT_DESKTOP=Hyprland",
          "XDG_SESSION_DESKTOP=Hyprland"
        ]
      )
    }

    function onError(errorMessage) {
      greeter.busy = false
      greeter.launching = false
      greeter.promptPending = false
      greeter.error = greeter.friendlyError(errorMessage) || "greetd error occurred"
      greeter.status = ""
      greeter.resetFocus()
    }

    function onStateChanged() {
      if (Greetd.state === GreetdState.Inactive && greeter.busy && !greeter.launching) {
        greeter.busy = false
        greeter.promptPending = false
      }
    }
  }

  Component.onCompleted: {
    greeter.updateClock()
    greeter.resetFocus()
  }

  Timer {
    interval: 1000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: greeter.updateClock()
  }

  visible: true
  title: "Kaleido Greeter"
  width: 1280
  height: 720
  fullscreen: true
  color: "#120f18"

  Rectangle {
    anchors.fill: parent
    gradient: Gradient {
      GradientStop { position: 0.0; color: "#221a2a" }
      GradientStop { position: 1.0; color: "#120f18" }
    }
  }

  Image {
    id: wallpaper
    anchors.fill: parent
    source: "file:///usr/local/share/kaleido-greeter/wallpaper.jpg"
    fillMode: Image.PreserveAspectCrop
    asynchronous: true
    visible: status === Image.Ready
  }

  Rectangle {
    anchors.fill: parent
    color: Qt.rgba(0, 0, 0, 0.42)
  }

  Rectangle {
    anchors.fill: parent
    color: Qt.rgba(0.09, 0.07, 0.11, 0.35)
  }

  // Klik area kosong mengembalikan fokus ke input
  MouseArea {
    anchors.fill: parent
    onClicked: greeter.resetFocus()
  }

  Column {
    anchors.centerIn: parent
    width: Math.min(420, parent.width - 48)
    spacing: 22

    Text {
      anchors.horizontalCenter: parent.horizontalCenter
      text: greeter.clockText
      color: "#ffffff"
      font.family: "Noto Sans"
      font.pixelSize: 72
      font.weight: Font.Bold
      style: Text.Raised
      styleColor: Qt.rgba(0, 0, 0, 0.35)
    }

    Text {
      anchors.horizontalCenter: parent.horizontalCenter
      text: greeter.dateText
      color: Qt.rgba(1, 1, 1, 0.82)
      font.family: "Noto Sans"
      font.pixelSize: 14
    }

    Rectangle {
      width: parent.width
      height: cardColumn.implicitHeight + 48
      radius: 24
      color: Qt.rgba(greeter.colCard.r, greeter.colCard.g, greeter.colCard.b, 0.92)
      border.width: 1
      border.color: Qt.rgba(greeter.colFg.r, greeter.colFg.g, greeter.colFg.b, 0.14)

      Column {
        id: cardColumn
        anchors {
          left: parent.left
          right: parent.right
          top: parent.top
          topMargin: 24
          leftMargin: 24
          rightMargin: 24
        }
        spacing: 14

        Row {
          spacing: 10

          Rectangle {
            width: 38
            height: 38
            radius: 19
            color: greeter.colAccent

            Text {
              anchors.centerIn: parent
              text: "auto_awesome"
              font.family: "Material Symbols Rounded"
              font.pixelSize: 20
              color: greeter.colBg
            }
          }

          Column {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 1

            Text {
              text: "Kaleido-Shell"
              color: greeter.colFg
              font.family: "Noto Sans"
              font.pixelSize: 17
              font.weight: Font.DemiBold
            }

            Text {
              text: "Sign in to Hyprland session"
              color: greeter.colDim
              font.family: "Noto Sans"
              font.pixelSize: 11
            }
          }
        }

        Item { width: 1; height: 2 }

        Text {
          text: "Username"
          color: greeter.colDim
          font.family: "Noto Sans"
          font.pixelSize: 11
        }

        Rectangle {
          width: parent.width
          height: 44
          radius: 12
          color: Qt.rgba(greeter.colBg.r, greeter.colBg.g, greeter.colBg.b, 0.55)
          border.width: 1
          border.color: usernameInput.activeFocus ? greeter.colAccent : Qt.rgba(greeter.colFg.r, greeter.colFg.g, greeter.colFg.b, 0.10)

          Text {
            anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
            text: "person"
            font.family: "Material Symbols Rounded"
            font.pixelSize: 18
            color: greeter.colAccent
          }

          TextInput {
            id: usernameInput
            anchors { left: parent.left; leftMargin: 40; right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
            text: greeter.username
            enabled: !greeter.busy && !greeter.launching && Greetd.available
            color: greeter.colFg
            font.family: "Noto Sans"
            font.pixelSize: 13
            selectionColor: greeter.colAccent
            selectedTextColor: greeter.colBg
            clip: true
            onTextChanged: {
              greeter.username = text
              if (greeter.error !== "") greeter.error = ""
            }
            onAccepted: passwordInput.forceActiveFocus()
          }

          Text {
            anchors { left: parent.left; leftMargin: 40; verticalCenter: parent.verticalCenter }
            visible: usernameInput.text.length === 0
            text: "Username"
            color: greeter.colDim
            font.family: "Noto Sans"
            font.pixelSize: 13
          }
        }

        Text {
          text: "Password"
          color: greeter.colDim
          font.family: "Noto Sans"
          font.pixelSize: 11
        }

        Rectangle {
          width: parent.width
          height: 44
          radius: 12
          color: Qt.rgba(greeter.colBg.r, greeter.colBg.g, greeter.colBg.b, 0.55)
          border.width: 1
          border.color: passwordInput.activeFocus ? greeter.colAccent : Qt.rgba(greeter.colFg.r, greeter.colFg.g, greeter.colFg.b, 0.10)

          Text {
            anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
            text: "lock"
            font.family: "Material Symbols Rounded"
            font.pixelSize: 18
            color: greeter.colAccent
          }

          TextInput {
            id: passwordInput
            anchors { left: parent.left; leftMargin: 40; right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
            text: greeter.password
            enabled: !greeter.busy && !greeter.launching && Greetd.available
            echoMode: TextInput.Password
            color: greeter.colFg
            font.family: "Noto Sans"
            font.pixelSize: 13
            selectionColor: greeter.colAccent
            selectedTextColor: greeter.colBg
            clip: true
            onTextChanged: {
              greeter.password = text
              if (greeter.error !== "") greeter.error = ""
            }
            onAccepted: greeter.submit()
          }

          Text {
            anchors { left: parent.left; leftMargin: 40; verticalCenter: parent.verticalCenter }
            visible: passwordInput.text.length === 0
            text: "Enter password"
            color: greeter.colDim
            font.family: "Noto Sans"
            font.pixelSize: 13
          }
        }

        Item {
          width: parent.width
          height: 16
          visible: greeter.error !== "" || greeter.status !== ""

          Row {
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
            spacing: 6

            Text {
              anchors.verticalCenter: parent.verticalCenter
              visible: greeter.busy || greeter.launching
              text: "progress_activity"
              font.family: "Material Symbols Rounded"
              font.pixelSize: 15
              color: greeter.colAccent

              RotationAnimator on rotation {
                from: 0
                to: 360
                duration: 900
                loops: Animation.Infinite
                running: greeter.busy || greeter.launching
              }
            }

            Text {
              width: parent.width - 24
              anchors.verticalCenter: parent.verticalCenter
              text: greeter.error !== "" ? greeter.error : greeter.status
              color: greeter.error !== "" ? "#ffb4ab" : greeter.colDim
              font.family: "Noto Sans"
              font.pixelSize: 11
              wrapMode: Text.Wrap
            }
          }
        }

        Rectangle {
          width: parent.width
          height: 42
          radius: 12
          color: greeter.busy || greeter.launching || !Greetd.available
            ? Qt.rgba(greeter.colAccent.r, greeter.colAccent.g, greeter.colAccent.b, 0.35)
            : (loginMouse.containsMouse ? "#d8c9fa" : greeter.colAccent)
          opacity: greeter.busy || greeter.launching || !Greetd.available ? 0.6 : 1

          Row {
            anchors.centerIn: parent
            spacing: 8

            Text {
              anchors.verticalCenter: parent.verticalCenter
              visible: !(greeter.busy || greeter.launching)
              text: "login"
              font.family: "Material Symbols Rounded"
              font.pixelSize: 18
              color: greeter.colBg
            }

            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: greeter.launching
                ? "Starting session..."
                : (greeter.busy ? "Checking..." : "Sign in")
              color: greeter.colBg
              font.family: "Noto Sans"
              font.pixelSize: 13
              font.weight: Font.DemiBold
            }
          }

          MouseArea {
            id: loginMouse
            anchors.fill: parent
            hoverEnabled: true
            enabled: !greeter.busy && !greeter.launching && Greetd.available
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: greeter.submit()
          }
        }

        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          text: Greetd.available ? "Hyprland (UWSM)  •  Press Enter to sign in" : "Waiting for greetd socket..."
          color: greeter.colDim
          font.family: "Noto Sans"
          font.pixelSize: 10
        }
      }
    }
  }
}
