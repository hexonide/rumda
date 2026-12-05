pragma ComponentBehavior: Bound
import QtQuick.Shapes
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Qt5Compat.GraphicalEffects
import Quickshell.Widgets
import Quickshell.Wayland
import QtQuick.Window
import Quickshell.Services.UPower
import Quickshell.Services.SystemTray
import Quickshell.Services.Pipewire
import Quickshell.Services.Mpris
import qs.shared
import qs.theme
import qs.shared.widgets.zoom
import qs.shared.bar

ShellRoot {
  id: root
  signal themeChangedAnimateCat
  signal barLoaded

  Component.onCompleted: barLoaded()

  //==============================================================
  // The current animation isn't great, I plan on improving
  // its smoothness soon. I shall keep it like this for now
  // as a placeholder
  CatAnimation {
    shellRoot: root
  }

  Zoom {
    id: zoom
  }

  Bar {
    id: bar
    shellRoot: root
  }

  Connections {
    target: bar
    function onBarSignalTheme() {
      // Qt.callLater( root.themeChangedAnimateCat() () => {});
      delayTimer.start();
    }
  }

  Timer {
    id: delayTimer
    interval: 950
    repeat: false
    onTriggered: Qt.callLater(() => {
      Config.showLightBar = !Config.showLightBar;
      bar.enterFromBottom();
    })
  }
}
