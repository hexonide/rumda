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
import qs.shared.bar.barModules
import qs.shared.bar.barSections
import qs.shared.widgets.dashboard
import qs.shared.widgets.notifications
import qs.theme

Scope {
  id: barScope
  property var shellRoot
  property int margint: Config.barMarginTop
  property int marginb: Config.barMarginBottom
  property bool snapping: false
  property int moduleWrapperGap: 3
  readonly property bool sideLeft: Config.barSide === "left"
  readonly property int edgeMargin: sideLeft ? Config.barMarginLeft : Config.barMarginRight
  readonly property int hiddenMargin: -(bar.implicitWidth + 2)
  property bool barVisible: true
  property real edgeOffset: barVisible ? edgeMargin : hiddenMargin

  Behavior on edgeOffset {
    NumberAnimation {
      duration: 100
      easing.type: Easing.InOutQuint
    }
  }

  IpcHandler {
    target: "bar"
    function toggle(): void {
      barScope.barVisible = !barScope.barVisible;
    }
    function show(): void {
      barScope.barVisible = true;
    }
    function hide(): void {
      barScope.barVisible = false;
    }
  }

  Dashboard {}
  Notifications {}

  IpcHandler {
    target: "bar"
    function toggle(): void {
      barScope.toggleBar();
    }
  }

  signal barLoaded
  function initialiseBar() {
    barRectangle.anchors.topMargin = barScope.margint;
    barRectangle.anchors.bottomMargin = barScope.marginb;
  }

  function enterFromBottom() {
    snapping = true;
    barRectangle.anchors.topMargin = -Config.syncTbar;
    barRectangle.anchors.bottomMargin = -Config.syncBbar;
    snapping = false;
    // initialiseBar();
    Qt.callLater(initialiseBar)
  }

  Connections {
    target: shellRoot
    function onBarLoaded() {
      initialiseBar();
    }
  }

  signal barAnimate
  signal barSignalTheme
  function animationTrig() {
    barRectangle.anchors.topMargin = Config.syncTbar;
    barRectangle.anchors.bottomMargin = Config.syncBbar;
    barSignalTheme();
  }
  
  function toggleBar() {
    barVisible = !barVisible;
  }

  PopoutVolume {}
  WlrLayershell {
    id: bar
    layer: WlrLayer.Top
    implicitWidth: Config.barWidth + Config.barBorderWidth + Config.shadowOffsetX
    color: Colors.devCol2
    visible: barScope.barVisible || barScope.edgeOffset > barScope.hiddenMargin
    anchors {
      top: true
      bottom: true
      left: barScope.sideLeft
      right: !barScope.sideLeft
    }
    margins {
      left: barScope.sideLeft ? barScope.edgeOffset : Config.barMarginLeft
      right: barScope.sideLeft ? Config.barMarginRight : barScope.edgeOffset
      top: 0
      bottom: 0
    }

    MouseArea {
      anchors.fill: parent
      onWheel: wheel => {
        // Mpris.players.values.forEach((player, idx) => player.pause())
        // this ^ pauses on wspace switch, which i dont like
      }
    }

    Rectangle {
      id: shadowRect
      visible: Config.enableBarShadow
      anchors.top: barRectangle.top
      anchors.bottom: barRectangle.bottom
      anchors.left: barRectangle.left
      anchors.bottomMargin: -Config.shadowOffsetY
      anchors.rightMargin: -Config.shadowOffsetX
      implicitWidth: barRectangle.implicitWidth + Config.shadowOffsetX
      color: Colors.shadowColor
      radius: Config.barRadius
      Behavior on anchors.topMargin {
        NumberAnimation {
          duration: 600
          easing.type: Easing.InOutCubic
        }
      }
      Behavior on anchors.bottomMargin {
        NumberAnimation {
          duration: 600
          easing.type: Easing.InOutCubic
        }
      }
    }

    Rectangle {
      id: barRectangle
      anchors.top: parent.top
      anchors.bottom: parent.bottom
      anchors.left: parent.left
      color: Colors.backgroundColor
      radius: Config.barRadius
      border.width: Config.barBorderWidth
      border.color: Colors.barBorderColor
      implicitWidth: Config.barWidth + Config.barBorderWidth
      anchors.topMargin: -Config.syncTbar
      anchors.bottomMargin: -Config.syncBbar

      Behavior on anchors.topMargin {
        enabled: !barScope.snapping
        NumberAnimation {
          duration: 600
          easing.type: Easing.InOutCubic
        }
      }
      Behavior on anchors.bottomMargin {
        enabled: !barScope.snapping
        NumberAnimation {
          duration: 600
          easing.type: Easing.InOutCubic
        }
      }

      ColumnLayout {
        anchors {
          fill: parent
          margins: barScope.moduleWrapperGap
        }
        spacing: barScope.moduleWrapperGap
        TopSection {}
        CenterSection {}
        BottomSection {
          onBarAnimate: animationTrig()
        }
      }
    }
  }
}
