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
import qs.theme

Rectangle {
  id: root
  Rectangle {
    id: shadowpowerRect
    anchors.top: root.top
    anchors.bottom: root.bottom
    anchors.left: root.left
    anchors.rightMargin: Config.innerBMSoffsetX
    anchors.bottomMargin: -Config.innerBMSoffsetY
    implicitWidth: root.implicitWidth + Config.innerBMSoffsetX
    z: -99
    color: Colors.shadowColorBM
    radius: Config.innerBMSRadius
  }

  property string iconName: "power"
  property int moduleSize: 30
  property int iconSize: 20

  Layout.alignment: Qt.AlignHCenter

  height: moduleSize
  width: moduleSize
  radius: Config.innerBModulesRadius
  color: Colors.moduleBG
  border.width: Config.innerBMBorderWidth
  border.color: Colors.shadowColorBM

  Process {
    id: openDashboard
    command: ["bash", "-c", "echo 'toggle' > /tmp/qs-dashboard.fifo",]
  }

  Image {
    id: icon
    anchors.centerIn: parent
    width: root.iconSize
    height: root.iconSize
    source: `file://${Config.configPath}/light/icons/${root.iconName}.svg`
    fillMode: Image.PreserveAspectFit
    antialiasing: true
    smooth: true
    mipmap: true
    rotation: 0

    Behavior on rotation {
      NumberAnimation {
        duration: 800
        easing.type: Easing.OutBack
      }
    }
  }
  MouseArea {
    anchors.fill: parent
    cursorShape: Qt.PointingHandCursor

    onClicked: {
      openDashboard.running = true;
      icon.rotation = icon.rotation + 360;
    }
  }
}
