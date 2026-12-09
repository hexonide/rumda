import QtQuick
import QtQuick.Shapes
import qs.theme

Shape {
  id: workspaceShape
  property bool active: false
  property bool hovered: false

  readonly property int cellWidth: 12
  readonly property int activeHeight: 34
  readonly property int inactiveHeight: 19
  readonly property int innerSpacing: -3
  readonly property int layoutAnimDuration: 0
  readonly property int layoutAnimEasing: Easing.Linear

  width: 8
  antialiasing: true
  smooth: true
  layer.enabled: true
  layer.samples: 8

  ShapePath {
    fillColor: (workspaceShape.active || workspaceShape.hovered) ? Colors.accent2Color :
                                                                   Colors.indicatorBGColor
    strokeColor: "transparent"
    strokeWidth: 0

    startX: 1
    startY: 8

    PathLine {
      x: 7
      y: 2
    }
    PathArc {
      x: 8
      y: 3
      radiusX: 2
      radiusY: 2
    }

    PathLine {
      x: 8
      y: workspaceShape.height - 10
    }
    PathArc {
      x: 7
      y: workspaceShape.height - 8
      radiusX: 2
      radiusY: 2
    }

    PathLine {
      x: 1
      y: workspaceShape.height - 2
    }
    PathArc {
      x: 0
      y: workspaceShape.height - 3
      radiusX: 2
      radiusY: 2
    }

    PathLine {
      x: 0
      y: 10
    }
    PathArc {
      x: 1
      y: 8
      radiusX: 2
      radiusY: 2
    }
  }

  Behavior on height {
    NumberAnimation {
      duration: 200
      easing.type: Easing.OutQuart
    }
  }
}
