import QtQuick
import qs.Commons

Rectangle {
  id: root

  property var ctx
  property int orientation: 0
  property bool hasCursor: false

  signal picked(int orientation)
  signal hovered()

  implicitWidth: Style.space(54)
  implicitHeight: implicitWidth
  radius: width / 2
  color: ctx.surface0
  border.color: hasCursor ? ctx.fg : (mouse.containsMouse ? ctx.surface2 : ctx.surface1)
  border.width: Math.max(1, Style.space(2) - 1)

  Repeater {
    model: 12

    Item {
      required property int index
      anchors.fill: parent
      rotation: index * 30

      Rectangle {
        anchors.top: parent.top
        anchors.topMargin: Style.space(4)
        anchors.horizontalCenter: parent.horizontalCenter
        width: index % 3 === 0 ? Math.max(2, Style.space(2)) : 1
        height: index % 3 === 0 ? Style.space(6) : Style.space(3)
        radius: width / 2
        color: index % 3 === 0 ? root.ctx.subtext : root.ctx.surface2
      }
    }
  }

  Item {
    anchors.fill: parent
    rotation: (root.orientation % 4) * 90

    Behavior on rotation {
      RotationAnimation { duration: Style.duration(240); easing.type: Easing.OutCubic; direction: RotationAnimation.Shortest }
    }

    Rectangle {
      anchors.bottom: parent.verticalCenter
      anchors.horizontalCenter: parent.horizontalCenter
      width: Math.max(2, Style.space(3))
      height: parent.height / 2 - Style.space(12)
      radius: width / 2
      color: root.ctx.accent
    }
  }

  Rectangle {
    anchors.centerIn: parent
    width: Style.space(12)
    height: width
    radius: width / 2
    color: root.ctx.bg
    border.color: root.ctx.accent
    border.width: Math.max(2, Style.space(3))
  }

  MouseArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor

    function pick(x, y) {
      var dx = x - width / 2
      var dy = y - height / 2
      if (Math.hypot(dx, dy) < Style.space(8)) return
      var next = Math.abs(dx) > Math.abs(dy) ? (dx > 0 ? 1 : 3) : (dy > 0 ? 2 : 0)
      if (next !== root.orientation % 4) root.picked(next)
    }

    onContainsMouseChanged: if (containsMouse) root.hovered()
    onPressed: function(event) { pick(event.x, event.y) }
    onPositionChanged: function(event) { if (pressed) pick(event.x, event.y) }
  }
}
