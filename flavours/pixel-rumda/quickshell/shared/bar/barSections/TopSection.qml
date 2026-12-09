import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.theme
import qs.shared.bar.barModules

Rectangle {
  Layout.alignment: Qt.AlignHCenter
  Layout.fillWidth: true
  Layout.preferredHeight: innerLayout.height + Config.innerBMgaps + Config.innerBMMargTop
  color: Colors.devCol1

  Behavior on Layout.preferredHeight {
    NumberAnimation { duration: 1000; easing.type: Easing.InOutQuart }
  }

  ColumnLayout {
    id: innerLayout
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.horizontalCenterOffset: -Config.hCenterOffsetInnerBM
    anchors.top: parent.top
    anchors.topMargin: Config.innerBMMargTop
    spacing: Config.innerBMgaps

    ClockModule {}
    VolumeControl {}
    CpuRamIndicator {}
  }
}
