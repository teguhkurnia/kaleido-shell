import Quickshell
import Quickshell.Services.Polkit
import Quickshell.Wayland
import QtQuick
import "../services"

// Dialog autentikasi polkit bergaya Kaleido-Shell
PanelWindow {
  id: dialog

  readonly property var flow: agent.flow
  readonly property bool hasFlow: flow !== null && flow !== undefined
  readonly property string iconSource: {
    const name = String(flow?.iconName ?? "")
    if (name !== "") return Quickshell.iconPath(name, "")
    return ""
  }

  visible: agent.isActive
  screen: Quickshell.screens[0]
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
  WlrLayershell.namespace: "kaleido-polkit"
  exclusiveZone: -1
  anchors { top: true; bottom: true; left: true; right: true }
  color: "transparent"

  onVisibleChanged: {
    if (visible) backdrop.forceActiveFocus()
  }

  PolkitAgent {
    id: agent
  }

  function submit() {
    if (!dialog.hasFlow) return
    if (!flow.isResponseRequired) return
    const value = passwordInput.text
    flow.submit(value)
    passwordInput.text = ""
    passwordInput.forceActiveFocus()
  }

  function cancel() {
    if (dialog.hasFlow) dialog.flow.cancelAuthenticationRequest()
    passwordInput.text = ""
  }

  Connections {
    target: dialog.flow

    function onIsResponseRequiredChanged() {
      passwordInput.text = ""
      if (dialog.flow?.isResponseRequired) passwordInput.forceActiveFocus()
    }
  }

  Rectangle {
    id: backdrop
    anchors.fill: parent
    color: Qt.rgba(0, 0, 0, 0.5)
    focus: true
    Keys.onEscapePressed: dialog.cancel()

    MouseArea {
      anchors.fill: parent
      onClicked: dialog.cancel()
    }

    Rectangle {
      id: card
      anchors.centerIn: parent
      width: Math.min(390, parent.width - 48)
      height: content.implicitHeight + 44
      radius: 18
      color: Theme.bg
      border.width: 1
      border.color: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.10)

      MouseArea { anchors.fill: parent }

      Column {
        id: content
        anchors { top: parent.top; left: parent.left; right: parent.right; topMargin: 22; leftMargin: 22; rightMargin: 22 }
        spacing: 12

        Row {
          width: parent.width
          spacing: 12

          Rectangle {
            width: 42; height: 42; radius: 21
            color: Theme.card

            Image {
              id: iconImg
              anchors.centerIn: parent
              width: 24; height: 24
              source: dialog.iconSource
              sourceSize { width: 48; height: 48 }
              fillMode: Image.PreserveAspectFit
              visible: status === Image.Ready
            }

            Text {
              anchors.centerIn: parent
              visible: !iconImg.visible
              text: "admin_panel_settings"
              font.family: "Material Symbols Rounded"
              font.pixelSize: 22
              color: Theme.accent
            }
          }

          Column {
            width: parent.width - 42 - 12
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2

            Text {
              text: "Authentication required"
              color: Theme.fg
              font.pixelSize: 15
              font.weight: Font.DemiBold
            }

            Text {
              width: parent.width
              text: String(dialog.flow?.message ?? "")
              color: Theme.dim
              font.pixelSize: 11
              wrapMode: Text.Wrap
            }
          }
        }

        Text {
          width: parent.width
          visible: text !== ""
          text: String(dialog.flow?.supplementaryMessage ?? "")
          color: dialog.flow?.supplementaryIsError ? "#ffb4ab" : Theme.dim
          font.pixelSize: 11
          wrapMode: Text.Wrap
        }

        Text {
          width: parent.width
          visible: !!dialog.flow?.failed
          text: "Authentication failed, please try again."
          color: "#ffb4ab"
          font.pixelSize: 11
        }

        Text {
          visible: dialog.flow?.isResponseRequired ?? false
          text: String(dialog.flow?.inputPrompt ?? "Password")
          color: Theme.fg
          font.pixelSize: 11
        }

        Rectangle {
          width: parent.width
          height: 40
          radius: 12
          color: Qt.rgba(Theme.card.r, Theme.card.g, Theme.card.b, 0.75)
          border.width: 1
          border.color: passwordInput.activeFocus ? Theme.accent : Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.08)
          visible: dialog.flow?.isResponseRequired ?? false

          Text {
            anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
            text: "lock"
            font.family: "Material Symbols Rounded"
            font.pixelSize: 18
            color: Theme.accent
          }

          TextInput {
            id: passwordInput
            anchors { left: parent.left; leftMargin: 40; right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
            color: Theme.fg
            font.pixelSize: 13
            echoMode: (dialog.flow?.responseVisible ?? false) ? TextInput.Normal : TextInput.Password
            selectionColor: Theme.accent
            selectedTextColor: Theme.bg
            clip: true
            onAccepted: dialog.submit()
            Keys.onEscapePressed: dialog.cancel()

            Text {
              anchors { left: parent.left; verticalCenter: parent.verticalCenter }
              visible: passwordInput.text.length === 0
              text: dialog.flow?.inputPrompt ?? "Password"
              color: Theme.dim
              font.pixelSize: 12
            }
          }
        }

        Row {
          width: parent.width
          spacing: 8

          Rectangle {
            width: (parent.width - 8) / 2
            height: 34
            radius: 17
            color: cancelMouse.containsMouse
              ? Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.16)
              : Theme.card

            Text {
              anchors.centerIn: parent
              text: "Cancel"
              color: Theme.fg
              font.pixelSize: 12
            }

            MouseArea {
              id: cancelMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: dialog.cancel()
            }
          }

          Rectangle {
            width: (parent.width - 8) / 2
            height: 34
            radius: 17
            color: submitMouse.containsMouse
              ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.85)
              : Theme.accent
            enabled: dialog.flow?.isResponseRequired ?? false
            opacity: enabled ? 1 : 0.5

            Text {
              anchors.centerIn: parent
              text: "Authenticate"
              color: Theme.bg
              font.pixelSize: 12
              font.weight: Font.DemiBold
            }

            MouseArea {
              id: submitMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: parent.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
              onClicked: dialog.submit()
            }
          }
        }
      }
    }
  }
}
