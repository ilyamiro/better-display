import QtQuick
import qs.Commons

Item {
  id: root

  property var ctx
  property var rects: []
  property var labels: ({})
  property string selectedName: ""
  property bool hasCursor: false

  signal selected(string name)
  signal dropped(string name, real x, real y)
  signal hovered()

  readonly property real pad: Style.space(14)
  readonly property var bounds: {
    var b = { x: 0, y: 0, w: 1, h: 1 }
    if (!rects || rects.length === 0) return b
    var minX = Infinity, minY = Infinity, maxX = -Infinity, maxY = -Infinity
    for (var i = 0; i < rects.length; i++) {
      minX = Math.min(minX, rects[i].x)
      minY = Math.min(minY, rects[i].y)
      maxX = Math.max(maxX, rects[i].x + rects[i].w)
      maxY = Math.max(maxY, rects[i].y + rects[i].h)
    }
    return { x: minX, y: minY, w: Math.max(1, maxX - minX), h: Math.max(1, maxY - minY) }
  }
  readonly property real k: Math.max(0.001, Math.min((width - pad * 2) / bounds.w, (height - pad * 2) / bounds.h))
  readonly property real originX: (width - bounds.w * k) / 2
  readonly property real originY: (height - bounds.h * k) / 2

  function toLayoutX(x) { return (x - originX) / k + bounds.x }
  function toLayoutY(y) { return (y - originY) / k + bounds.y }

  implicitHeight: Style.space(150)

  Rectangle {
    anchors.fill: parent
    radius: root.ctx.controlRadius + Style.space(2)
    color: root.ctx.crust
    border.color: root.hasCursor ? root.ctx.fg : root.ctx.surface1
    border.width: 1
    clip: true

    DotGrid {
      anchors.fill: parent
      color: root.ctx.alpha(root.ctx.fg, 0.07)
    }
  }

  Repeater {
    model: root.rects

    Item {
      id: slot
      required property var modelData
      readonly property bool isSelected: modelData.name === root.selectedName
      readonly property real homeX: root.originX + (modelData.x - root.bounds.x) * root.k
      readonly property real homeY: root.originY + (modelData.y - root.bounds.y) * root.k

      x: homeX
      y: homeY
      width: modelData.w * root.k
      height: modelData.h * root.k
      z: drag.active ? 10 : (isSelected ? 5 : 1)

      Behavior on x { enabled: !drag.active; NumberAnimation { duration: Style.duration(220); easing.type: Easing.OutCubic } }
      Behavior on y { enabled: !drag.active; NumberAnimation { duration: Style.duration(220); easing.type: Easing.OutCubic } }
      Behavior on width { NumberAnimation { duration: Style.duration(220); easing.type: Easing.OutCubic } }
      Behavior on height { NumberAnimation { duration: Style.duration(220); easing.type: Easing.OutCubic } }

      Rectangle {
        anchors.fill: parent
        anchors.margins: 1
        radius: Math.min(root.ctx.controlRadius, Math.min(width, height) / 4)
        color: slot.isSelected ? root.ctx.tint(root.ctx.surface1, root.ctx.accent, 0.12) : root.ctx.surface0
        border.color: slot.isSelected ? root.ctx.accent : root.ctx.surface2
        border.width: slot.isSelected ? Math.max(1, Style.space(2) - 1) : 1
        opacity: drag.active ? 0.85 : 1

        Behavior on color { ColorAnimation { duration: Style.duration(160) } }

        Column {
          anchors.centerIn: parent
          width: parent.width - Style.space(4)
          spacing: 0

          Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            textFormat: Text.PlainText
            text: slot.modelData.name.indexOf("eDP") === 0 ? "󰌢" : "󰍹"
            color: slot.isSelected ? root.ctx.accent : root.ctx.subtext
            font.family: root.ctx.font
            font.pixelSize: Style.font.subtitle
            visible: slot.height > Style.space(34)
          }

          Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            textFormat: Text.PlainText
            text: root.labels[slot.modelData.name] || slot.modelData.name
            color: root.ctx.fg
            font.family: root.ctx.font
            font.pixelSize: Style.font.caption
            font.bold: slot.isSelected
            elide: Text.ElideRight
          }
        }
      }

      HoverHandler {
        cursorShape: root.rects.length > 1 ? Qt.SizeAllCursor : Qt.PointingHandCursor
        onHoveredChanged: if (hovered) root.hovered()
      }

      TapHandler {
        onTapped: root.selected(slot.modelData.name)
      }

      DragHandler {
        id: drag
        enabled: root.rects.length > 1
        target: slot
        onActiveChanged: {
          if (active) {
            root.selected(slot.modelData.name)
            return
          }
          root.dropped(slot.modelData.name, root.toLayoutX(slot.x), root.toLayoutY(slot.y))
          slot.x = Qt.binding(function() { return slot.homeX })
          slot.y = Qt.binding(function() { return slot.homeY })
        }
      }
    }
  }
}
