import QtQuick
import qs.theme

Rectangle {
  property bool active: false
  property bool hovered: false

  readonly property int cellWidth: 5
  readonly property int activeHeight: 25
  readonly property int inactiveHeight: 15
  readonly property int innerSpacing: 5
  readonly property int layoutAnimDuration: 200
  readonly property int layoutAnimEasing: Easing.OutCubic

  width: cellWidth
  radius: 1
  color: (active || hovered) ? Colors.accent2Color : Colors.indicatorBGColor

  Behavior on color {
    ColorAnimation {
      duration: 200
      easing.type: Easing.OutQuart
    }
  }
}
