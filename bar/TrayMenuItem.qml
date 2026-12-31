import Quickshell
import QtQuick
import "../services"

// Satu baris item menu tray; submenu dirender inline lewat Loader agar bisa rekursif
Item {
  id: root
  property var pal: Theme.resolvePalette(parent)
  property var entry
  property var menuRoot
  property bool expanded: false
  property int depth: 0

  readonly property bool isSeparator: entry ? entry.isSeparator : true
  readonly property bool hasSub: entry ? entry.hasChildren : false
  readonly property bool hasCheck: entry ? entry.buttonType !== QsMenuButtonType.None : false
  readonly property int labelWidth: Math.min(metrics.width + 12, 280)
  readonly property int baseWidth: isSeparator ? 0 : 24 + 18 + 8 + labelWidth + (hasSub ? 22 : 0)
  implicitWidth: isSeparator ? 0 : Math.max(baseWidth, expanded && hasSub ? subColumn.implicitWidth + 12 : 0)
  implicitHeight: isSeparator ? 9 : 28 + (expanded && hasSub ? subColumn.implicitHeight : 0)
  height: implicitHeight

  Rectangle {
    visible: root.isSeparator
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.verticalCenter: parent.verticalCenter
    height: 1
    color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.10)
  }

  Rectangle {
    visible: !root.isSeparator
    anchors.left: parent.left
    anchors.right: parent.right
    height: 28
    radius: 8
    color: rowMouse.containsMouse && root.entry?.enabled ? Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.08) : "transparent"

    Row {
      id: rowContent
      anchors.left: parent.left
      anchors.leftMargin: 6
      anchors.right: root.hasSub ? chevron.left : parent.right
      anchors.rightMargin: root.hasSub ? 4 : 6
      anchors.verticalCenter: parent.verticalCenter
      spacing: 8

      // Slot ikon / checkbox / radio
      Item {
        width: 18
        height: 18

        Image {
          id: menuIcon
          anchors.centerIn: parent
          width: 16
          height: 16
          source: root.entry?.icon ?? ""
          sourceSize { width: 32; height: 32 }
          fillMode: Image.PreserveAspectFit
          smooth: true
          visible: status === Image.Ready
        }

        Text {
          anchors.centerIn: parent
          visible: menuIcon.status !== Image.Ready && root.hasCheck
          text: {
            if (!root.entry) return ""
            if (root.entry.buttonType === QsMenuButtonType.RadioButton)
              return root.entry.checkState === Qt.Checked ? "radio_button_checked" : "radio_button_unchecked"
            return root.entry.checkState === Qt.Checked ? "check_box" : "check_box_outline_blank"
          }
          font.family: "Material Symbols Rounded"
          font.pixelSize: 17
          color: root.entry?.checkState === Qt.Checked ? pal.accent : pal.dim
        }
      }

      TextMetrics {
        id: metrics
        font.pixelSize: 13
        text: label.text
      }

      Text {
        id: label
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(root.labelWidth, Math.max(60, rowContent.width - 26))
        text: root.entry?.text ?? ""
        elide: Text.ElideRight
        color: root.entry?.enabled ? pal.fg : pal.dim
        font.pixelSize: 13
      }
    }

    // Chevron di ujung kanan; berputar saat submenu dibuka/ditutup
    Text {
      id: chevron
      visible: root.hasSub
      anchors.right: parent.right
      anchors.rightMargin: 8
      anchors.verticalCenter: parent.verticalCenter
      text: "chevron_right"
      font.family: "Material Symbols Rounded"
      font.pixelSize: 18
      color: pal.dim
      rotation: root.expanded ? 90 : 0
      transformOrigin: Item.Center
      Behavior on rotation { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
    }

    MouseArea {
      id: rowMouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: root.entry?.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor

      onClicked: {
        if (!root.entry || !root.entry.enabled || root.entry.isSeparator) return
        if (root.hasSub) {
          root.expanded = !root.expanded
        } else {
          root.entry.triggered()
          if (root.menuRoot) root.menuRoot.visible = false
        }
      }
    }
  }

  // Submenu inline
  QsMenuOpener {
    id: subOpener
    menu: root.hasSub ? root.entry : null
  }

  Column {
    id: subColumn
    visible: root.expanded && root.hasSub
    anchors.left: parent.left
    anchors.leftMargin: 12
    anchors.right: parent.right
    y: 28
    spacing: 1

    Repeater {
      model: root.expanded && root.hasSub ? subOpener.children.values : []

      Item {
        id: subWrap
        required property var modelData
        width: subColumn.width
        implicitWidth: childLoader.item ? childLoader.item.implicitWidth : 0
        implicitHeight: childLoader.item ? childLoader.item.implicitHeight : 0
        height: implicitHeight

        Loader {
          id: childLoader
          width: parent.width
          height: subWrap.height
          source: "TrayMenuItem.qml"

          onLoaded: {
            item.entry = subWrap.modelData
            item.menuRoot = root.menuRoot
            item.depth = root.depth + 1
            item.width = Qt.binding(() => subWrap.width)
          }
        }
      }
    }
  }
}
