import Quickshell
import Quickshell.Wayland
import QtQuick

Item {
  id: root
  required property var barWindow

  property bool open: false
  property int viewYear: clock.date.getFullYear()
  property int viewMonth: clock.date.getMonth()

  readonly property var hari: ["Min", "Sen", "Sel", "Rab", "Kam", "Jum", "Sab"]
  readonly property var bulan: ["Januari", "Februari", "Maret", "April", "Mei", "Juni",
    "Juli", "Agustus", "September", "Oktober", "November", "Desember"]
  readonly property var cells: root.buildCells(root.viewYear, root.viewMonth)
  readonly property real cellW: 304 / 7

  width: clockPill.width
  height: clockPill.height

  SystemClock { id: clock; precision: SystemClock.Minutes }

  Pill {
    id: clockPill

    BarIcon { text: "schedule" }
    BarLabel {
      text: root.hari[clock.date.getDay()] + ", " + Qt.formatDateTime(clock.date, "dd/MM • HH:mm")
    }
  }

  MouseArea {
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: {
      if (root.open) root.closeCalendar()
      else root.openCalendar()
    }
  }

  function buildCells(y, m) {
    const first = new Date(y, m, 1).getDay()
    const today = clock.date
    const out = []
    for (let i = 0; i < 42; i++) {
      const d = new Date(y, m, i - first + 1)
      out.push({
        day: d.getDate(),
        inMonth: d.getMonth() === m && d.getFullYear() === y,
        isToday: d.getFullYear() === today.getFullYear()
          && d.getMonth() === today.getMonth()
          && d.getDate() === today.getDate()
      })
    }
    return out
  }

  function openCalendar() {
    const now = clock.date
    root.viewYear = now.getFullYear()
    root.viewMonth = now.getMonth()
    root.open = true
  }

  function closeCalendar() {
    root.open = false
  }

  function shiftMonth(delta) {
    let m = root.viewMonth + delta
    let y = root.viewYear
    if (m < 0) { m = 11; y -= 1 }
    else if (m > 11) { m = 0; y += 1 }
    root.viewMonth = m
    root.viewYear = y
  }

  function goToday() {
    const now = clock.date
    root.viewYear = now.getFullYear()
    root.viewMonth = now.getMonth()
  }

  // Popup kalender di bawah topbar pada layer Overlay
  PanelWindow {
    id: modal
    screen: root.barWindow.screen
    visible: root.open
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusiveZone: -1
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"

    onVisibleChanged: {
      if (visible) backdrop.forceActiveFocus()
    }

    Rectangle {
      id: backdrop
      anchors.fill: parent
      color: Qt.rgba(0, 0, 0, 0.25)
      focus: true
      Keys.onEscapePressed: root.closeCalendar()
      Keys.onLeftPressed: root.shiftMonth(-1)
      Keys.onRightPressed: root.shiftMonth(1)

      MouseArea {
        anchors.fill: parent
        onClicked: root.closeCalendar()
      }

      Rectangle {
        id: card
        anchors { top: parent.top; horizontalCenter: parent.horizontalCenter; topMargin: Theme.barHeight + 10 }
        width: 336
        height: contentCol.implicitHeight + 28
        radius: 18
        color: Theme.bg
        border.width: 1
        border.color: Theme.card

        // Cegah klik pada kartu menutup kalender
        MouseArea { anchors.fill: parent }

        Column {
          id: contentCol
          anchors { top: parent.top; left: parent.left; right: parent.right; leftMargin: 16; rightMargin: 16; topMargin: 14 }
          spacing: 8

          Row {
            width: parent.width
            height: 30
            spacing: 6

            Rectangle {
              width: 28; height: 28; radius: 14
              anchors.verticalCenter: parent.verticalCenter
              color: prevMouse.containsMouse ? Theme.accent : Theme.card

              Text {
                anchors.centerIn: parent
                text: "chevron_left"
                font.family: "Material Symbols Rounded"
                font.pixelSize: 18
                color: prevMouse.containsMouse ? Theme.bg : Theme.accent
              }
              MouseArea {
                id: prevMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.shiftMonth(-1)
              }
            }

            Item {
              width: parent.width - 28 - 28 - 12
              height: 30

              Text {
                anchors.centerIn: parent
                text: root.bulan[root.viewMonth] + " " + root.viewYear
                color: Theme.fg
                font.pixelSize: 14
                font.weight: Font.DemiBold
              }
            }

            Rectangle {
              width: 28; height: 28; radius: 14
              anchors.verticalCenter: parent.verticalCenter
              color: nextMouse.containsMouse ? Theme.accent : Theme.card

              Text {
                anchors.centerIn: parent
                text: "chevron_right"
                font.family: "Material Symbols Rounded"
                font.pixelSize: 18
                color: nextMouse.containsMouse ? Theme.bg : Theme.accent
              }
              MouseArea {
                id: nextMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.shiftMonth(1)
              }
            }
          }

          Row {
            width: parent.width

            Repeater {
              model: root.hari

              Item {
                required property var modelData
                width: root.cellW
                height: 18

                Text {
                  anchors.centerIn: parent
                  text: modelData
                  color: Theme.dim
                  font.pixelSize: 10
                }
              }
            }
          }

          Grid {
            id: dayGrid
            width: parent.width
            columns: 7
            rowSpacing: 2
            columnSpacing: 0

            Repeater {
              model: root.cells

              Item {
                id: dayCell
                required property var modelData
                width: root.cellW
                height: 32

                Rectangle {
                  anchors.centerIn: parent
                  width: root.cellW - 6
                  height: 28
                  radius: 10
                  color: dayCell.modelData.isToday ? Theme.accent : "transparent"

                  Text {
                    anchors.centerIn: parent
                    text: dayCell.modelData.day
                    color: dayCell.modelData.isToday
                      ? Theme.bg
                      : (dayCell.modelData.inMonth ? Theme.fg : Theme.dim)
                    font.pixelSize: 12
                    font.weight: dayCell.modelData.isToday ? Font.DemiBold : Font.Normal
                  }
                }
              }
            }
          }

          Item {
            width: parent.width
            height: 18

            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: "Hari ini: " + Qt.formatDateTime(clock.date, "dd/MM/yyyy")
              color: Theme.dim
              font.pixelSize: 10
            }

            Text {
              anchors { right: parent.right; verticalCenter: parent.verticalCenter }
              text: "Bulan ini"
              color: todayMouse.containsMouse ? Theme.accent : Theme.dim
              font.pixelSize: 10

              MouseArea {
                id: todayMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.goToday()
              }
            }
          }
        }
      }
    }
  }
}
