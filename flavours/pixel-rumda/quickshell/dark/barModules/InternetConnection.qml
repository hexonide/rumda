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

// The cat above the power button frowns if you're disconnected, and smiles when you're connected. :)
Rectangle {
  id: root
  Layout.alignment: Qt.AlignHCenter
  width: 30
  height: 35
  color: Colors.moduleBG
  radius: Config.innerBModulesRadius
  border.width: Config.innerBMBorderWidth
  border.color: Colors.shadowColorBM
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

  MouseArea {
    anchors.fill: parent
    cursorShape: Qt.PointingHandCursor
    onClicked: {
      warm.running = true;
    }
  }

  Process {
    id: warm
    command: ["bash", "-c", "(nohup " + Quickshell.env("HOME") + "/.config/rumda/scripts/warmtheme.sh > /dev/null 2>&1 &) &"]
  }
  ColumnLayout {
    anchors.centerIn: parent
    spacing: 0
    QtObject {
      id: internetModule
      property bool internetConnected: false
    }
    Item {
      Layout.alignment: Qt.AlignHCenter
      width: 30
      height: 29
      Process {
        id: internetProcess
        running: true
        command: ["ping", "-c1", "1.0.0.1"]
        property string fullOutput: ""
        stdout: SplitParser {
          onRead: out => {
            internetProcess.fullOutput += out + "\n";
            if (out.includes("0% packet loss"))
              internetModule.internetConnected = true;
          }
        }
        onExited: {
          internetModule.internetConnected = fullOutput.includes("0% packet loss");
          fullOutput = "";
          updateTimer.restart();
        }
      }
      Timer {
        id: updateTimer
        interval: 5000
        running: true
        repeat: true
        onTriggered: {
          internetModule.internetConnected = false;
          internetProcess.running = true;
        }
      }
      Image {
        id: connectionImage
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        width: 32
        height: 32
        source: `file://${Config.configPath}/light/icons/${internetModule.internetConnected ? 'connected' : 'disconnected'}.svg`
        antialiasing: true
        smooth: true
        mipmap: true
      }
    }
  }
}
