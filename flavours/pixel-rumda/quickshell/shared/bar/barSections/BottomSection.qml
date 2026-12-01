import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.UPower
import Quickshell.Services.SystemTray
import Quickshell.Services.Pipewire
import Quickshell.Services.Mpris
import Qt5Compat.GraphicalEffects
import qs.shared.bar.barModules
import qs.theme

Rectangle {
  id: root
  Layout.fillWidth: true
  Layout.preferredHeight: innerLayout.height + Config.innerBMgaps + Config.innerBMMargBottom
  color: Colors.devCol1
  signal barAnimate
  function themeClicked() {
    barAnimate();
  }

  property string currentTime: Qt.formatDateTime(new Date(), "hh:mm")
  property string currentHours: Qt.formatDateTime(new Date(), "hh")
  property string currentMinutes: Qt.formatDateTime(new Date(), "mm")

  property string username: ""

  Process {
    command: ["whoami"]
    running: true
    stdout: SplitParser {
      onRead: name => username = name
    }
  }

  Timer {
    interval: 1000
    running: true
    repeat: true
    onTriggered: {
      currentTime = Qt.formatDateTime(new Date(), "hh:mm");
      currentHours = Qt.formatDateTime(new Date(), "hh");
      currentMinutes = Qt.formatDateTime(new Date(), "mm");
    }
  }

  Behavior on height {
    NumberAnimation {
      duration: 1000
      easing.type: Easing.InOutQuart
    }
  }

  ColumnLayout {
    id: innerLayout
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.horizontalCenterOffset: -Config.hCenterOffsetInnerBM
    anchors.bottom: parent.bottom
    anchors.bottomMargin: Config.innerBMMargBottom
    spacing: Config.innerBMgaps

    ThemeSwitch {
      onThemeChanged: themeClicked()
    }
    WeatherStatus {}
    InternetConnection {}
    Power {}
  }
}
