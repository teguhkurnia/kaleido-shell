pragma Singleton
import Quickshell

// State global untuk memicu OSD (dipakai per layar)
Singleton {
  property int brightness: 0
  property int brightnessSeq: 0

  function showBrightness(percent) {
    brightness = Math.max(0, Math.min(100, Math.round(percent)))
    brightnessSeq++
  }
}
