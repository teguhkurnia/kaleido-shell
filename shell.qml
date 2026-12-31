import Quickshell
import QtQuick
import "services"
import "bar"
import "windows"

ShellRoot {
  Lock { }
  PolkitDialog { }
  LayoutPadding { }

  Variants {
    model: Quickshell.screens

    Scope {
      id: scope
      required property var modelData

      ScreenPalette { id: screenPalette; screenName: scope.modelData.name }

      MinimalBackdrop { screen: scope.modelData; pal: screenPalette }
      MinimalFrame { screen: scope.modelData; pal: screenPalette }
      Bar { screen: scope.modelData; pal: screenPalette }
      DesktopClock { screen: scope.modelData; pal: screenPalette }
      VolumeOsd { screen: scope.modelData; pal: screenPalette }
      BrightnessOsd { screen: scope.modelData; pal: screenPalette }
      KeyboardOsd { screen: scope.modelData; pal: screenPalette }
      DimOverlay { screen: scope.modelData }
      NotificationPopups { screen: scope.modelData; pal: screenPalette }
      Launcher { screen: scope.modelData; pal: screenPalette }
    }
  }
}


