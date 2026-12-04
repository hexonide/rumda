import Quickshell
import Quickshell.Services.Notifications
import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import qs.theme

Scope {
  id: root
  property bool hidden: false

  IpcHandler {
    target: "notifications"
    function toggle(): void {
      root.hidden = !root.hidden
    }
  }
  NotificationServer {
    id: server
    actionsSupported: true
    bodySupported: true
    imageSupported: true
    keepOnReload: true
    onNotification: n => n.tracked = true
  }

  PanelWindow {
    anchors { top: true; right: true }
    margins { top: Config.notifMarginTop; right: Config.notifMarginRight }
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: Config.notifWidth + Config.notifShadowOffsetX
    implicitHeight: Math.max(1, col.implicitHeight)
    visible: !root.hidden && server.trackedNotifications.values.length > 0
    color: "transparent"

    ColumnLayout {
      id: col
      width: parent.width
      spacing: Config.notifSpacing

      Repeater {
        model: server.trackedNotifications

        delegate: Item {
          id: slot
          required property Notification modelData
          required property int index

          readonly property bool critical: modelData.urgency === NotificationUrgency.Critical
          readonly property bool isShot: modelData.appName === "screenshot"
          readonly property real timeoutMs: modelData.expireTimeout > 0
            ? modelData.expireTimeout * 1000
            : Config.notifTimeout
          readonly property real offscreen: Config.notifWidth + Config.notifShadowOffsetX
          property real shakeX: 0
          property real progress: 1.0
          property real slideX: offscreen
          property bool closing: false
          property bool dismissOnEnd: false

          function close(dismiss) {
            if (closing) return
            closing = true
            dismissOnEnd = dismiss
            slideOut.start()
          }
          function rich(s) {
            const esc = s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
                         .replace(/\n/g, "<br>")
            return esc.replace(/[\u0600-\u06FF\u0750-\u077F](?:[\u0600-\u06FF\u0750-\u077F\s]*[\u0600-\u06FF\u0750-\u077F])?/g,
                               m => '<span style="font-family:\'' + Config.notifArabicFont + '\'">' + m + '</span>')
          }
          Layout.fillWidth: true
          implicitHeight: card.height + Config.notifShadowOffsetY

          NumberAnimation on slideX {
            from: slot.offscreen
            to: 0
            duration: Config.notifSlideDuration
            easing.type: Easing.OutCubic
            running: true
          }

          NumberAnimation on progress {
            from: 1.0
            to: 0.0
            duration: slot.timeoutMs
            running: !slot.critical
            paused: cardHover.hovered || slot.closing || root.hidden
            onFinished: slot.close(false)
          }

          NumberAnimation {
            id: slideOut
            target: slot
            property: "slideX"
            to: slot.offscreen
            duration: Config.notifSlideDuration
            easing.type: Easing.InCubic
            onFinished: {
              if (slot.dismissOnEnd) slot.modelData.dismiss()
              else slot.modelData.expire()
            }
          }
          Timer {
            interval: Config.notifShakeInterval
            repeat: true
            running: slot.critical && !slot.closing
            onTriggered: shake.restart()
          }

          SequentialAnimation {
            id: shake
            NumberAnimation { target: slot; property: "shakeX"; to: -Config.notifShakeAmount; duration: 45 }
            NumberAnimation { target: slot; property: "shakeX"; to: Config.notifShakeAmount; duration: 70 }
            NumberAnimation { target: slot; property: "shakeX"; to: -Config.notifShakeAmount * 0.6; duration: 70 }
            NumberAnimation { target: slot; property: "shakeX"; to: Config.notifShakeAmount * 0.6; duration: 60 }
            NumberAnimation { target: slot; property: "shakeX"; to: 0; duration: 45 }
          }
          Rectangle {
            x: card.x + Config.notifShadowOffsetX
            y: Config.notifShadowOffsetY
            width: card.width
            height: card.height
            radius: Config.notifRadius
            color: Colors.shadowColor
            z: 0
          }

          Rectangle {
            id: card
            x: slot.slideX + slot.shakeX
            y: 0
            z: 1
            width: slot.width - Config.notifShadowOffsetX
            height: innerCol.implicitHeight + Config.notifPadding * 2
              + Config.notifBarTopMargin + Config.notifBarHeight
            color: Colors.dashBGColor
            border.color: slot.critical ? Colors.notifBorderCritical : Colors.notifBorderNormal
            border.width: Config.notifBorderWidth
            radius: Config.notifRadius

            HoverHandler { id: cardHover }

            MouseArea {
              anchors.fill: parent
              z: -1
              onClicked: slot.close(true)
            }

            ColumnLayout {
              id: innerCol
              x: Config.notifPadding
              y: Config.notifPadding
              width: parent.width - Config.notifPadding * 2
              spacing: 6

              RowLayout {
                Layout.fillWidth: true
                spacing: Config.notifPadding

                Item {
                  id: iconItem
                  width: Config.notifIconSize
                  height: Config.notifIconSize
                  Layout.alignment: Qt.AlignTop
                  visible: !slot.isShot

                  readonly property string src: {
                    const n = slot.modelData
                    if (n.image && n.image.length > 0) return n.image
                    if (n.appIcon && n.appIcon.length > 0) {
                      if (n.appIcon.startsWith("/")) return "file://" + n.appIcon
                      if (n.appIcon.indexOf("://") >= 0) return n.appIcon
                      return Quickshell.iconPath(n.appIcon, true)
                    }
                    return ""
                  }

                  Image {
                    id: appImg
                    anchors.fill: parent
                    source: iconItem.src
                    asynchronous: true
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    visible: status === Image.Ready
                  }

                  Rectangle {
                    anchors.fill: parent
                    visible: appImg.status !== Image.Ready
                    color: Colors.dashModulesColor
                    radius: Config.notifRadius

                    Text {
                      anchors.centerIn: parent
                      text: (slot.modelData.appName || slot.modelData.summary || "?")
                        .charAt(0).toUpperCase()
                      color: Colors.accentColor
                      font.family: Config.notifFont
                      font.pixelSize: Math.round(Config.notifIconSize * 0.5)
                      font.bold: true
                    }
                  }
                }

                ColumnLayout {
                  Layout.fillWidth: true
                  spacing: 4

                  Text {
                    Layout.fillWidth: true
                    text: slot.rich(slot.modelData.summary)
										textFormat: Text.RichText
                    color: Colors.notifText1
                    font.family: Config.notifFont
                    font.pixelSize: 16
                    font.bold: true
                    elide: Text.ElideRight
                  }

                  Text {
                    Layout.fillWidth: true
                    text: slot.rich(slot.modelData.body)
										textFormat: Text.RichText
                    color: Colors.accentColor
                    font.family: Config.notifFont
                    font.pixelSize: 14
                    wrapMode: Text.Wrap
                    visible: text.length > 0
                  }
                }
              }

              Image {
                id: preview
                Layout.fillWidth: true
                Layout.preferredHeight: visible ? Config.notifShotHeight : 0
                source: {
                  if (!slot.isShot) return ""
                  const icon = slot.modelData.appIcon
                  if (!icon || icon.length === 0) return ""
                  if (icon.startsWith("/")) return "file://" + icon
                  if (icon.startsWith("file://")) return icon
                  return ""
                }
                sourceSize.width: 1200
                asynchronous: true
                fillMode: Image.PreserveAspectCrop
                clip: true
                smooth: true
                visible: slot.isShot && status === Image.Ready
              }

              Repeater {
                model: slot.modelData.actions
                delegate: Rectangle {
                  required property NotificationAction modelData
                  Layout.preferredWidth: Config.notifIconSize
                  height: Config.notifButtonHeight
                  color: Colors.moduleBG
                  radius: Config.notifRadius

                  Text {
                    anchors.centerIn: parent
                    width: parent.width - 8
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: parent.modelData.text
                    color: Colors.notifText1
                    font.family: Config.notifFont
                    font.pixelSize: 13
                  }

                  MouseArea {
                    anchors.fill: parent
                    onClicked: parent.modelData.invoke()
                  }
                }
              }
            }

            Rectangle {
              x: Config.notifPadding
              y: card.height - Config.notifPadding - Config.notifBarHeight
              width: (card.width - Config.notifPadding * 2) * slot.progress
              height: Config.notifBarHeight
              color: slot.critical ? Colors.notifTimeBarCritical : Colors.notifTimeBarNormal

            }
          }
        }
      }
    }
  }
}
