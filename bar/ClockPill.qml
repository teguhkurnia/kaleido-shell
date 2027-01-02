import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import "../services"
import "../components"

Item {
  id: root
  property var pal: Theme.resolvePalette(parent)
  required property var barWindow

  property bool open: false
  property int viewYear: clock.date.getFullYear()
  property int viewMonth: clock.date.getMonth()

  readonly property var hari: ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
  readonly property var bulan: ["January", "February", "March", "April", "May", "June",
    "July", "August", "September", "October", "November", "December"]
  readonly property var cells: root.buildCells(root.viewYear, root.viewMonth)
  readonly property real cellW: 328 / 7
  property string selectedDate: ""
  property string remError: ""
  property string remRepeat: "none"
  readonly property var sortedReminders: (Settings.reminders ?? []).slice().sort((a, b) =>
    String((a.date ?? "") + " " + (a.time ?? "")).localeCompare(String((b.date ?? "") + " " + (b.time ?? ""))))
  readonly property var selectedEvents: CalendarSync.eventsForDate(root.selectedDate !== "" ? root.selectedDate : root.isoDate(clock.date))

  width: clockPill.width
  height: clockPill.height

  SystemClock { id: clock; precision: SystemClock.Minutes }

  Process {
    id: icsPickProc
    command: [
      "sh", "-c",
      'zenity --file-selection --title="Select ICS file" --filename="$HOME/" 2>/dev/null || ' +
      'yad --file --title="Select ICS file" 2>/dev/null'
    ]
    stdout: StdioCollector {
      onStreamFinished: {
        const p = text.trim()
        if (p !== "") Settings.importICS(p)
      }
    }
  }

  Connections {
    target: Settings
    function onIcsMessageChanged() {
      if (Settings.icsMessage !== "") root.remError = Settings.icsMessage
    }
  }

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

  function isoDate(d) {
    const yy = d.getFullYear()
    const mm = d.getMonth() + 1
    const dd = d.getDate()
    return yy + "-" + (mm < 10 ? "0" + mm : mm) + "-" + (dd < 10 ? "0" + dd : dd)
  }

  function buildCells(y, m) {
    const first = new Date(y, m, 1).getDay()
    const today = clock.date
    const out = []
    for (let i = 0; i < 42; i++) {
      const d = new Date(y, m, i - first + 1)
      const iso = root.isoDate(d)
      out.push({
        day: d.getDate(),
        iso: iso,
        inMonth: d.getMonth() === m && d.getFullYear() === y,
        isToday: iso === root.isoDate(today),
        isSelected: iso === root.selectedDate
      })
    }
    return out
  }

  function addReminderFromUI() {
    const time = String(remTimeInput.text ?? "").trim()
    const title = String(remTitleInput.text ?? "").trim()
    if (!/^\d{2}:\d{2}$/.test(time)) {
      root.remError = "Time must be in HH:MM format"
      return
    }
    if (title === "") {
      root.remError = "Enter a reminder name"
      return
    }
    const date = root.selectedDate !== "" ? root.selectedDate : root.isoDate(clock.date)
    if (Settings.addReminder(date, time, title, root.remRepeat)) {
      remTimeInput.text = ""
      remTitleInput.text = ""
      root.remError = ""
    } else {
      root.remError = "Failed to add reminder"
    }
  }

  function pickICS() {
    if (icsPickProc.running) return
    root.remError = ""
    icsPickProc.running = true
  }

  function openCalendar() {
    const now = clock.date
    root.viewYear = now.getFullYear()
    root.viewMonth = now.getMonth()
    root.selectedDate = root.isoDate(now)
    root.remError = ""
    root.remRepeat = "none"
    root.open = true
    Weather.refresh()
    CalendarSync.ensureFresh()
    remTimeInput.text = ""
    remTitleInput.text = ""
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
        property var pal: root.pal
        anchors { top: parent.top; horizontalCenter: parent.horizontalCenter; topMargin: pal.barHeight + 10 }
        width: 360
        height: contentCol.implicitHeight + 28
        radius: 18
        color: pal.bg
        border.width: 1
        border.color: pal.card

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
              color: prevMouse.containsMouse ? pal.accent : pal.card

              Text {
                anchors.centerIn: parent
                text: "chevron_left"
                font.family: "Material Symbols Rounded"
                font.pixelSize: 18
                color: prevMouse.containsMouse ? pal.bg : pal.accent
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
                color: pal.fg
                font.pixelSize: 14
                font.weight: Font.DemiBold
              }
            }

            Rectangle {
              width: 28; height: 28; radius: 14
              anchors.verticalCenter: parent.verticalCenter
              color: nextMouse.containsMouse ? pal.accent : pal.card

              Text {
                anchors.centerIn: parent
                text: "chevron_right"
                font.family: "Material Symbols Rounded"
                font.pixelSize: 18
                color: nextMouse.containsMouse ? pal.bg : pal.accent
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
            visible: Weather.text !== ""
            width: parent.width
            spacing: 6

            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: "cloud"
              font.family: "Material Symbols Rounded"
              font.pixelSize: 16
              color: pal.accent
            }

            Text {
              width: parent.width - 22
              anchors.verticalCenter: parent.verticalCenter
              text: Weather.text
              color: pal.dim
              font.pixelSize: 10
              elide: Text.ElideRight
            }
          }

          Row {
            visible: Weather.forecast !== ""
            width: parent.width
            spacing: 6

            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: "calendar_month"
              font.family: "Material Symbols Rounded"
              font.pixelSize: 15
              color: pal.accent
            }

            Text {
              width: parent.width - 22
              anchors.verticalCenter: parent.verticalCenter
              text: Weather.forecast
              color: pal.dim
              font.pixelSize: 10
              elide: Text.ElideRight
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
                  color: pal.dim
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
                  color: dayCell.modelData.isToday
                    ? pal.accent
                    : (dayCell.modelData.isSelected
                      ? Qt.rgba(pal.accent.r, pal.accent.g, pal.accent.b, 0.24)
                      : "transparent")
                  border.width: dayCell.modelData.isSelected && !dayCell.modelData.isToday ? 1 : 0
                  border.color: pal.accent

                  Text {
                    anchors.centerIn: parent
                    text: dayCell.modelData.day
                    color: dayCell.modelData.isToday
                      ? pal.bg
                      : (dayCell.modelData.inMonth ? pal.fg : pal.dim)
                    font.pixelSize: 12
                    font.weight: dayCell.modelData.isToday || dayCell.modelData.isSelected ? Font.DemiBold : Font.Normal
                  }
                }

                MouseArea {
                  anchors.fill: parent
                  cursorShape: Qt.PointingHandCursor
                  onClicked: root.selectedDate = dayCell.modelData.iso
                }

                Rectangle {
                  visible: CalendarSync.eventsForDate(dayCell.modelData.iso).length > 0
                  anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 2 }
                  width: 4; height: 4; radius: 2
                  color: dayCell.modelData.isToday ? pal.bg : pal.accent
                }
              }
            }
          }

          Item {
            width: parent.width
            height: 18

            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: "Today: " + Qt.formatDateTime(clock.date, "dd/MM/yyyy")
              color: pal.dim
              font.pixelSize: 10
            }

            Text {
              anchors { right: parent.right; verticalCenter: parent.verticalCenter }
              text: "This month"
              color: todayMouse.containsMouse ? pal.accent : pal.dim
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

          Rectangle { width: parent.width; height: 1; color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.08) }

          Item {
            width: parent.width
            height: 22

            Row {
              anchors { left: parent.left; verticalCenter: parent.verticalCenter }
              spacing: 6

              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "Agenda"
                color: pal.fg
                font.pixelSize: 11
                font.weight: Font.DemiBold
              }
              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: CalendarSync.statusText
                color: CalendarSync.error !== "" ? "#ffb4ab" : pal.dim
                font.pixelSize: 9
              }
            }

            IconChip {
              anchors { right: parent.right; verticalCenter: parent.verticalCenter }
              icon: "sync"
              buttonSize: 24
              tooltip: "Sync calendars now"
              onClicked: CalendarSync.syncNow()
            }
          }

          Column {
            visible: root.selectedEvents.length > 0
            width: parent.width
            spacing: 4

            Repeater {
              model: root.selectedEvents.slice(0, 5)

              Row {
                required property var modelData
                width: parent.width
                spacing: 6

                Text {
                  anchors.verticalCenter: parent.verticalCenter
                  width: 78
                  text: modelData.allDay
                    ? "All day"
                    : (String(modelData.startTime ?? "") + (String(modelData.endTime ?? "") !== "" && String(modelData.endTime) !== String(modelData.startTime) ? "–" + String(modelData.endTime) : ""))
                  color: pal.accent
                  font.pixelSize: 10
                  elide: Text.ElideRight
                }

                Column {
                  width: parent.width - 78 - 6
                  spacing: 1

                  Text {
                    width: parent.width
                    text: String(modelData.title ?? "")
                    color: pal.fg
                    font.pixelSize: 11
                    elide: Text.ElideRight
                  }
                  Text {
                    width: parent.width
                    visible: text !== ""
                    text: [String(modelData.calendar ?? ""), String(modelData.location ?? "")].filter(s => s !== "").join(" • ")
                    color: pal.dim
                    font.pixelSize: 9
                    elide: Text.ElideRight
                  }
                }
              }
            }

            Text {
              visible: root.selectedEvents.length > 5
              text: "+" + (root.selectedEvents.length - 5) + " more event" + (root.selectedEvents.length - 5 === 1 ? "" : "s")
              color: pal.dim
              font.pixelSize: 9
            }
          }

          Text {
            visible: root.selectedEvents.length === 0 && CalendarSync.configs.length > 0
            width: parent.width
            text: CalendarSync.loading ? "Syncing calendars..." : "No events"
            color: pal.dim
            font.pixelSize: 10
          }

          Text {
            visible: CalendarSync.configs.length === 0
            width: parent.width
            text: "Add ICS URLs in ~/.config/kaleido-calendars.json"
            color: pal.dim
            font.pixelSize: 9
            elide: Text.ElideRight
          }

          Text {
            text: "Reminders • " + (root.selectedDate !== "" ? root.selectedDate.split("-").reverse().join("/") : Qt.formatDateTime(clock.date, "dd/MM/yyyy"))
            color: pal.fg
            font.pixelSize: 11
            font.weight: Font.DemiBold
          }

          Row {
            width: parent.width
            spacing: 6

            Rectangle {
              width: 58
              height: 30
              radius: 10
              color: Qt.rgba(pal.card.r, pal.card.g, pal.card.b, 0.7)
              border.width: 1
              border.color: remTimeInput.activeFocus ? pal.accent : Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.08)

              TextInput {
                id: remTimeInput
                anchors.fill: parent
                horizontalAlignment: TextInput.AlignHCenter
                verticalAlignment: TextInput.AlignVCenter
                color: pal.fg
                font.pixelSize: 11
                maximumLength: 5
                selectionColor: pal.accent
                selectedTextColor: pal.bg
                onTextChanged: if (root.remError !== "") root.remError = ""
                onAccepted: remTitleInput.forceActiveFocus()

                Text {
                  anchors.centerIn: parent
                  visible: remTimeInput.text.length === 0
                  text: "HH:MM"
                  color: pal.dim
                  font.pixelSize: 11
                }
              }
            }

            Rectangle {
              width: parent.width - 58 - 30 - 12
              height: 30
              radius: 10
              color: Qt.rgba(pal.card.r, pal.card.g, pal.card.b, 0.7)
              border.width: 1
              border.color: remTitleInput.activeFocus ? pal.accent : Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.08)

              TextInput {
                id: remTitleInput
                anchors { left: parent.left; leftMargin: 10; right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                color: pal.fg
                font.pixelSize: 11
                selectionColor: pal.accent
                selectedTextColor: pal.bg
                clip: true
                onTextChanged: if (root.remError !== "") root.remError = ""
                onAccepted: root.addReminderFromUI()

                Text {
                  anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                  visible: remTitleInput.text.length === 0
                  text: "Reminder name..."
                  color: pal.dim
                  font.pixelSize: 11
                }
              }
            }

            IconChip {
              icon: "add_alert"
              buttonSize: 28
              tooltip: "Add reminder"
              onClicked: root.addReminderFromUI()
            }
          }

          Row {
            width: parent.width
            spacing: 6

            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: "Repeat"
              color: pal.dim
              font.pixelSize: 10
            }
            PanelChip {
              text: "Once"
              active: root.remRepeat === "none"
              onClicked: root.remRepeat = "none"
            }
            PanelChip {
              text: "Daily"
              active: root.remRepeat === "daily"
              onClicked: root.remRepeat = "daily"
            }
            PanelChip {
              text: "Weekly"
              active: root.remRepeat === "weekly"
              onClicked: root.remRepeat = "weekly"
            }
            IconChip {
              icon: "upload_file"
              buttonSize: 24
              tooltip: "Import reminders from .ics file"
              onClicked: root.pickICS()
            }
          }

          Text {
            visible: root.remError !== ""
            text: root.remError
            color: "#ffb4ab"
            font.pixelSize: 10
          }

          Column {
            visible: (Settings.reminders ?? []).length > 0
            width: parent.width
            spacing: 4

            Repeater {
              model: root.sortedReminders

              Row {
                required property var modelData
                width: parent.width
                spacing: 6

                Text {
                  anchors.verticalCenter: parent.verticalCenter
                  width: 84
                  text: String(modelData.date ?? "").slice(5).replace("-", "/") + " " + String(modelData.time ?? "")
                    + (modelData.repeat === "daily" ? " ↻" : (modelData.repeat === "weekly" ? " ↻7" : ""))
                  color: pal.accent
                  font.pixelSize: 10
                }

                Text {
                  anchors.verticalCenter: parent.verticalCenter
                  width: parent.width - 84 - 24 - 12
                  text: String(modelData.title ?? "")
                  color: pal.fg
                  font.pixelSize: 11
                  elide: Text.ElideRight
                }

                IconChip {
                  icon: "delete"
                  buttonSize: 22
                  tooltip: "Delete reminder"
                  onClicked: Settings.removeReminder(modelData.id)
                }
              }
            }
          }

          Row {
            width: parent.width
            spacing: 6

            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: "Timer"
              color: pal.dim
              font.pixelSize: 10
            }

            PanelChip {
              visible: !Reminders.timerActive
              text: "5m"
              onClicked: Reminders.startTimer(5)
            }
            PanelChip {
              visible: !Reminders.timerActive
              text: "15m"
              onClicked: Reminders.startTimer(15)
            }
            PanelChip {
              visible: !Reminders.timerActive
              text: "30m"
              onClicked: Reminders.startTimer(30)
            }

            Text {
              visible: Reminders.timerActive
              anchors.verticalCenter: parent.verticalCenter
              text: Reminders.remainingText
              color: pal.accent
              font.pixelSize: 12
              font.weight: Font.DemiBold
            }

            IconChip {
              visible: Reminders.timerActive
              icon: "cancel"
              buttonSize: 24
              tooltip: "Cancel timer"
              onClicked: Reminders.cancelTimer()
            }
          }
        }
      }
    }
  }
}
