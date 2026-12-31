import Quickshell
import QtQuick
import "services"
import "bar"
import "windows"

ShellRoot {
  Lock { }
  PolkitDialog { }
  LayoutPadding { }

  Component.onCompleted: FontManager.start()

  // Wallpaper & System dipindah ke SettingsWindow (WallpaperPanel / SystemPanel)

  Variants {
    model: Quickshell.screens

    Scope {
      id: scope
      required property var modelData

      ScreenPalette { id: screenPalette; screenName: scope.modelData.name }

      Bar { screen: scope.modelData; pal: screenPalette }
      DesktopClock { screen: scope.modelData; pal: screenPalette }
      VolumeOsd { screen: scope.modelData; pal: screenPalette }
      BrightnessOsd { screen: scope.modelData; pal: screenPalette }
      KeyboardOsd { screen: scope.modelData; pal: screenPalette }
      DimOverlay { screen: scope.modelData }
      NotificationPopups { screen: scope.modelData; pal: screenPalette }
    }
  }
}


