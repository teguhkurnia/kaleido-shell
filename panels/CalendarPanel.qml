import Quickshell
import QtQuick
import "../services"
import "../components"

// Panel Calendar (halaman SettingsWindow): subscription ICS + interval sync
Item {
  id: panel
  property var pal: Theme.resolvePalette(parent)
  property string newName: ""
  property string newUrl: ""
  property string error: ""

  readonly property var intervalChoices: [
    { label: "15 min", value: 15 },
    { label: "30 min", value: 30 },
    { label: "1 hour", value: 60 },
    { label: "2 hours", value: 120 }
  ]
  readonly property bool intervalCustom: {
    const v = CalendarSync.intervalMinutes
    return v !== 15 && v !== 30 && v !== 60 && v !== 120
  }

  function addFromUi() {
    const url = String(newUrl).trim()
    if (url === "") {
      error = "Enter an ICS URL or file path"
      return
    }
    if (!CalendarSync.addCalendar(newName, url)) {
      error = "Calendar already added"
      return
    }
    newName = ""
    newUrl = ""
    error = ""
  }

  Flickable {
    anchors.fill: parent
    contentWidth: width
    contentHeight: col.implicitHeight
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    Column {
      id: col
      width: parent.width
      spacing: 12

      // ===== STATUS =====
      Rectangle {
        width: parent.width
        height: statusCol.implicitHeight + 28
        radius: 16
        color: panel.pal.card
        border.width: 1
        border.color: Qt.rgba(panel.pal.fg.r, panel.pal.fg.g, panel.pal.fg.b, 0.06)

        Column {
          id: statusCol
          x: 14; y: 12
          width: parent.width - 28
          spacing: 8

          Row {
            width: parent.width
            spacing: 8

            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: "event"
              font.family: "Material Symbols Rounded"
              font.pixelSize: 18
              color: panel.pal.accent
            }
            Column {
              width: parent.width - 36 - syncBtn.width - 8
              anchors.verticalCenter: parent.verticalCenter
              spacing: 2
              Text {
                text: "Calendar Sync"
                color: panel.pal.fg
                font.pixelSize: 12
                font.weight: Font.DemiBold
              }
              Text {
                width: parent.width
                text: CalendarSync.statusText
                color: CalendarSync.error !== "" ? "#ffb4ab" : panel.pal.dim
                font.pixelSize: 10
                elide: Text.ElideRight
              }
            }
            PanelChip {
              id: syncBtn
              anchors.verticalCenter: parent.verticalCenter
              text: CalendarSync.loading ? "Syncing..." : "Sync now"
              icon: "sync"
              onClicked: CalendarSync.syncNow()
            }
          }

          Text {
            width: parent.width
            text: "Subscribed ICS calendars are fetched periodically and cached for offline use."
            color: panel.pal.dim
            font.pixelSize: 9
            wrapMode: Text.Wrap
          }
          Text {
            width: parent.width
            text: "Config: ~/.config/kaleido-calendars.json • cache: ~/.local/state/quickshell/calendar-cache.json"
            color: panel.pal.dim
            font.pixelSize: 9
            wrapMode: Text.Wrap
          }
        }
      }

      // ===== SUBSCRIPTIONS =====
      Rectangle {
        width: parent.width
        height: subsCol.implicitHeight + 28
        radius: 16
        color: panel.pal.card
        border.width: 1
        border.color: Qt.rgba(panel.pal.fg.r, panel.pal.fg.g, panel.pal.fg.b, 0.06)

        Column {
          id: subsCol
          x: 14; y: 12
          width: parent.width - 28
          spacing: 8

          Row {
            width: parent.width
            spacing: 8

            Text {
              text: "Subscriptions"
              color: panel.pal.fg
              font.pixelSize: 12
              font.weight: Font.DemiBold
            }
            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: "(" + CalendarSync.configs.length + ")"
              color: panel.pal.dim
              font.pixelSize: 10
            }
          }

          Text {
            visible: CalendarSync.configs.length === 0
            width: parent.width
            text: "No calendars yet. Add a Google Calendar secret iCal URL, Nextcloud export, or local .ics path below."
            color: panel.pal.dim
            font.pixelSize: 10
            wrapMode: Text.Wrap
          }

          Repeater {
            model: CalendarSync.configs

            Rectangle {
              required property var modelData
              required property int index
              width: parent.width
              height: 44
              radius: 11
              color: Qt.rgba(panel.pal.bg.r, panel.pal.bg.g, panel.pal.bg.b, 0.45)
              border.width: 1
              border.color: Qt.rgba(panel.pal.fg.r, panel.pal.fg.g, panel.pal.fg.b, 0.06)

              Row {
                anchors { left: parent.left; leftMargin: 12; right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
                spacing: 8

                Text {
                  anchors.verticalCenter: parent.verticalCenter
                  text: "calendar_month"
                  font.family: "Material Symbols Rounded"
                  font.pixelSize: 18
                  color: panel.pal.accent
                }
                Column {
                  width: parent.width - 24 - deleteChip.width - 16
                  anchors.verticalCenter: parent.verticalCenter
                  spacing: 1
                  Text {
                    width: parent.width
                    text: String(modelData.name ?? "")
                    color: panel.pal.fg
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    elide: Text.ElideRight
                  }
                  Text {
                    width: parent.width
                    text: String(modelData.url ?? "")
                    color: panel.pal.dim
                    font.pixelSize: 9
                    elide: Text.ElideRight
                  }
                }
                IconChip {
                  id: deleteChip
                  anchors.verticalCenter: parent.verticalCenter
                  icon: "delete"
                  buttonSize: 26
                  tooltip: "Remove calendar"
                  onClicked: CalendarSync.removeCalendar(index)
                }
              }
            }
          }
        }
      }

      // ===== ADD CALENDAR =====
      Rectangle {
        width: parent.width
        height: addCol.implicitHeight + 28
        radius: 16
        color: panel.pal.card
        border.width: 1
        border.color: Qt.rgba(panel.pal.fg.r, panel.pal.fg.g, panel.pal.fg.b, 0.06)

        Column {
          id: addCol
          x: 14; y: 12
          width: parent.width - 28
          spacing: 8

          Text {
            text: "Add Calendar"
            color: panel.pal.fg
            font.pixelSize: 12
            font.weight: Font.DemiBold
          }

          Rectangle {
            width: parent.width
            height: 36
            radius: 11
            color: Qt.rgba(panel.pal.bg.r, panel.pal.bg.g, panel.pal.bg.b, 0.45)
            border.width: 1
            border.color: nameInput.activeFocus ? panel.pal.accent : Qt.rgba(panel.pal.fg.r, panel.pal.fg.g, panel.pal.fg.b, 0.08)

            TextInput {
              id: nameInput
              anchors { left: parent.left; leftMargin: 12; right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
              color: panel.pal.fg
              font.pixelSize: 11
              selectionColor: panel.pal.accent
              selectedTextColor: panel.pal.bg
              clip: true
              onTextChanged: panel.newName = text
              onAccepted: urlInput.forceActiveFocus()

              Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: nameInput.text.length === 0
                text: "Name (optional), e.g. Google"
                color: panel.pal.dim
                font.pixelSize: 11
              }
            }
          }

          Rectangle {
            width: parent.width
            height: 36
            radius: 11
            color: Qt.rgba(panel.pal.bg.r, panel.pal.bg.g, panel.pal.bg.b, 0.45)
            border.width: 1
            border.color: urlInput.activeFocus ? panel.pal.accent : Qt.rgba(panel.pal.fg.r, panel.pal.fg.g, panel.pal.fg.b, 0.08)

            TextInput {
              id: urlInput
              anchors { left: parent.left; leftMargin: 12; right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
              color: panel.pal.fg
              font.pixelSize: 11
              selectionColor: panel.pal.accent
              selectedTextColor: panel.pal.bg
              clip: true
              onTextChanged: {
                panel.newUrl = text
                if (panel.error !== "") panel.error = ""
              }
              onAccepted: panel.addFromUi()

              Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: urlInput.text.length === 0
                text: "ICS URL (https://... or webcal://...) or local file path"
                color: panel.pal.dim
                font.pixelSize: 11
                elide: Text.ElideRight
                width: parent.width
              }
            }
          }

          Row {
            width: parent.width
            spacing: 8

            PanelChip {
              text: "Add calendar"
              icon: "add"
              onClicked: panel.addFromUi()
            }
            Text {
              anchors.verticalCenter: parent.verticalCenter
              visible: panel.error !== ""
              text: panel.error
              color: "#ffb4ab"
              font.pixelSize: 10
            }
          }
        }
      }

      // ===== SYNC INTERVAL =====
      Rectangle {
        width: parent.width
        height: intervalCol.implicitHeight + 28
        radius: 16
        color: panel.pal.card
        border.width: 1
        border.color: Qt.rgba(panel.pal.fg.r, panel.pal.fg.g, panel.pal.fg.b, 0.06)

        Column {
          id: intervalCol
          x: 14; y: 12
          width: parent.width - 28
          spacing: 8

          Text {
            text: "Automatic Sync"
            color: panel.pal.fg
            font.pixelSize: 12
            font.weight: Font.DemiBold
          }
          Text {
            text: "How often subscribed calendars are refreshed in the background."
            color: panel.pal.dim
            font.pixelSize: 9
            wrapMode: Text.Wrap
          }
          Row {
            spacing: 6

            Repeater {
              model: panel.intervalChoices
              PanelChip {
                required property var modelData
                text: modelData.label
                active: CalendarSync.intervalMinutes === modelData.value
                onClicked: CalendarSync.setIntervalMinutes(modelData.value)
              }
            }
            PanelChip {
              visible: panel.intervalCustom
              text: CalendarSync.intervalMinutes + " min"
              active: true
              onClicked: {}
            }
          }
        }
      }
    }
  }
}
