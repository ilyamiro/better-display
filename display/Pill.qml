import QtQuick
import qs.Commons

Rectangle {
  id: root

  property var ctx
  property string text: ""
  property string detail: ""
  property bool active: false
  property bool hasCursor: false
  property bool enabledPill: true

  signal clicked()
  signal hovered()

  implicitHeight: Style.space(26)
  implicitWidth: label.implicitWidth + (detail ? detailLabel.implicitWidth + Style.space(10) : 0) + Style.space(16)
  radius: ctx.controlRadius
  opacity: enabledPill ? 1 : 0.45
  color: active ? ctx.alpha(ctx.accent, 0.16) : (mouse.containsMouse && enabledPill ? ctx.surface1 : ctx.surface0)
  border.width: active || hasCursor ? Math.max(1, Style.space(2) - 1) : 1
  border.color: active ? ctx.accent : (hasCursor ? ctx.fg : (mouse.containsMouse ? ctx.surface2 : ctx.surface0))
  scale: mouse.pressed && enabledPill ? 0.96 : 1

  Behavior on color { ColorAnimation { duration: Style.duration(160) } }
  Behavior on border.color { ColorAnimation { duration: Style.duration(160) } }
  Behavior on scale { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }

  Text {
    id: label
    anchors.verticalCenter: parent.verticalCenter
    anchors.left: root.detail ? parent.left : undefined
    anchors.leftMargin: Style.space(8)
    anchors.horizontalCenter: root.detail ? undefined : parent.horizontalCenter
    textFormat: Text.PlainText
    text: root.text
    color: root.active ? root.ctx.accent : root.ctx.fg
    font.family: root.ctx.font
    font.pixelSize: Style.font.bodySmall
    font.bold: true
    elide: Text.ElideRight
    width: root.detail ? Math.min(implicitWidth, root.width - detailLabel.implicitWidth - Style.space(22)) : Math.min(implicitWidth, root.width - Style.space(8))
  }

  Text {
    id: detailLabel
    visible: root.detail !== ""
    anchors.verticalCenter: parent.verticalCenter
    anchors.right: parent.right
    anchors.rightMargin: Style.space(8)
    textFormat: Text.PlainText
    text: root.detail
    color: root.active ? root.ctx.fg : root.ctx.overlay
    font.family: root.ctx.font
    font.pixelSize: Style.font.caption
  }

  MouseArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: root.enabledPill ? Qt.PointingHandCursor : Qt.ArrowCursor
    onContainsMouseChanged: if (containsMouse) root.hovered()
    onClicked: if (root.enabledPill) root.clicked()
  }
}
