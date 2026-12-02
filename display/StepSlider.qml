import QtQuick
import qs.Commons

Item {
  id: root

  property var ctx
  property real value: 0
  property real minimum: 0
  property real maximum: 100
  property var labels: []
  property bool hasCursor: false
  property bool dragging: false
  property real liveValue: value

  readonly property bool stepped: labels && labels.length > 0
  readonly property real lo: stepped ? 0 : minimum
  readonly property real hi: stepped ? Math.max(1, labels.length - 1) : maximum
  readonly property real progress: Math.max(0, Math.min(1, (liveValue - lo) / Math.max(0.0001, hi - lo)))
  readonly property int liveIndex: Math.round(liveValue)
  readonly property bool mirrored: LayoutMirroring.enabled
  readonly property real knobSize: Style.space(13)
  readonly property real trackHeight: Math.max(3, Style.space(5))
  readonly property real inset: knobSize / 2
  readonly property real trackWidth: Math.max(1, width - inset * 2)

  signal moved(real value)
  signal released(real value)
  signal hovered()

  function xFor(fraction) {
    return inset + trackWidth * (mirrored ? 1 - fraction : fraction)
  }

  function valueAt(x) {
    var fraction = Math.max(0, Math.min(1, (x - inset) / trackWidth))
    if (mirrored) fraction = 1 - fraction
    var raw = lo + fraction * (hi - lo)
    return Math.round(raw)
  }

  onValueChanged: if (!dragging) liveValue = value

  implicitWidth: Style.space(200)
  implicitHeight: knobSize + (stepped ? Style.space(3) + tickLabels.implicitHeight : 0)

  Rectangle {
    id: track
    x: root.inset
    y: (root.knobSize - height) / 2
    width: root.trackWidth
    height: root.trackHeight
    radius: height / 2
    color: root.ctx.surface0
    border.color: root.ctx.surface1
    border.width: 1
  }

  Rectangle {
    x: root.mirrored ? root.xFor(root.progress) : root.inset
    y: track.y
    width: root.trackWidth * root.progress
    height: track.height
    radius: track.radius
    color: root.ctx.accent

    Behavior on width {
      enabled: !root.dragging
      NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic }
    }
  }

  Item {
    id: tickLabels
    visible: root.stepped
    y: root.knobSize + Style.space(3)
    width: parent.width
    implicitHeight: tickMetrics.height + Style.space(3)

    FontMetrics {
      id: tickMetrics
      font.family: root.ctx.font
      font.pixelSize: Style.font.caption
    }

    Repeater {
      model: root.stepped ? root.labels.length : 0

      Item {
        required property int index
        readonly property bool current: index === root.liveIndex
        x: root.xFor(root.labels.length > 1 ? index / (root.labels.length - 1) : 0)
        width: 0
        height: tickLabels.implicitHeight

        Rectangle {
          anchors.horizontalCenter: parent.horizontalCenter
          width: 1
          height: Style.space(3)
          color: parent.current ? root.ctx.accent : root.ctx.overlay
        }

        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          y: Style.space(3)
          textFormat: Text.PlainText
          text: String(root.labels[index])
          color: parent.current ? root.ctx.accent : root.ctx.overlay
          font.family: root.ctx.font
          font.pixelSize: Style.font.caption
          font.bold: parent.current
        }
      }
    }
  }

  Rectangle {
    id: knob
    width: root.knobSize
    height: root.knobSize
    radius: width / 2
    x: root.xFor(root.progress) - width / 2
    y: 0
    color: mouse.pressed ? root.ctx.accent : root.ctx.fg
    border.color: root.ctx.accent
    border.width: root.hasCursor ? Math.max(2, Style.space(2)) : 0
    scale: mouse.containsMouse || root.dragging ? 1.12 : 1

    Behavior on x {
      enabled: !root.dragging
      NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic }
    }
    Behavior on scale {
      NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic }
    }
  }

  MouseArea {
    id: mouse
    anchors.fill: parent
    anchors.topMargin: -Style.space(4)
    anchors.bottomMargin: -Style.space(4)
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor

    onContainsMouseChanged: if (containsMouse) root.hovered()
    onPressed: function(event) {
      root.dragging = true
      root.liveValue = root.valueAt(event.x)
      root.moved(root.liveValue)
    }
    onPositionChanged: function(event) {
      if (!root.dragging) return
      var next = root.valueAt(event.x)
      if (next === root.liveValue) return
      root.liveValue = next
      root.moved(next)
    }
    onReleased: {
      root.dragging = false
      root.released(root.liveValue)
      root.liveValue = Qt.binding(function() { return root.value })
    }
    onWheel: function(event) {
      var step = root.stepped ? 1 : 5
      var next = Math.max(root.lo, Math.min(root.hi, Math.round(root.liveValue) + (event.angleDelta.y > 0 ? step : -step)))
      root.moved(next)
      root.released(next)
    }
  }
}
