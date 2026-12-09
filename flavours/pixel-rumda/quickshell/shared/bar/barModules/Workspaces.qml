import QtQuick
import QtQuick.Layouts
import qs.theme
import qs.shared.bar.barModules.helpers.workspaces

Rectangle {
  id: root
  readonly property url pillSource: Config.workspaceLook === "rect" ? "helpers/workspaces/WorkspaceRect.qml" : "helpers/workspaces/WorkspaceSlanted.qml"

  Loader {
    id: switcherLoader
    source: Config.workspaceBackend === "sway" ? "helpers/workspaces/SwayWorkspaceSwitcher.qml" : "helpers/workspaces/HyprWorkspaceSwitcher.qml"
  }

  readonly property var switcher: switcherLoader.item
  Loader {
    id: pillSpec
    source: root.pillSource
    visible: false
  }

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
  readonly property int moduleWidth: 30

  Layout.alignment: Qt.AlignHCenter
  implicitHeight: childrenRect.height + 19
  width: moduleWidth
  radius: Config.innerBModulesRadius
  color: Colors.moduleBG
  border.width: Config.innerBMBorderWidth
  border.color: Colors.shadowColorBM

  ColumnLayout {
    spacing: pillSpec.item ? pillSpec.item.innerSpacing : 0
    anchors.centerIn: parent

    Repeater {
      model: root.switcher ? root.switcher.model : null

      delegate: Item {
        id: workspaceItem
        required property var model
        property bool hovered: false
        readonly property bool active: root.switcher ? root.switcher.isActive(workspaceItem.model) : false

        width: pillSpec.item.cellWidth
        Layout.preferredHeight: active ? pillSpec.item.activeHeight : pillSpec.item.inactiveHeight
        Layout.alignment: Qt.AlignHCenter

        Behavior on Layout.preferredHeight {
          NumberAnimation {
            duration: pillSpec.item.layoutAnimDuration
            easing.type: pillSpec.item.layoutAnimEasing
          }
        }

        Loader {
          anchors.centerIn: parent
          source: root.pillSource
          onLoaded: {
            item.height = Qt.binding(() => workspaceItem.height);
            item.active = Qt.binding(() => workspaceItem.active);
            item.hovered = Qt.binding(() => workspaceItem.hovered);
          }
        }

        MouseArea {
          anchors.fill: parent
          hoverEnabled: root.switcher ? root.switcher.hoverEnabled : false
          onEntered: workspaceItem.hovered = true
          onExited: workspaceItem.hovered = false
          onWheel: wheel => root.switcher.scroll(wheel.angleDelta.y > 0)
        }
      }
    }
  }
}
