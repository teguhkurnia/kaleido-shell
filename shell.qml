import Quickshell
import QtQuick

ShellRoot {
  Lock { }
  PolkitDialog { }

  Variants {
    model: Quickshell.screens

    Scope {
      id: scope
      required property var modelData

      Bar { screen: scope.modelData }
      DesktopClock { screen: scope.modelData }
      VolumeOsd { screen: scope.modelData }
      BrightnessOsd { screen: scope.modelData }
      DimOverlay { screen: scope.modelData }
      NotificationPopups { screen: scope.modelData }
      Launcher { screen: scope.modelData }
    }
  }
}
