import QtQuick
import qs.Commons

Canvas {
  id: root

  property color color: "white"
  readonly property real step: Style.space(14)
  readonly property real dot: Math.max(1, Style.space(2))

  onColorChanged: requestPaint()
  onWidthChanged: requestPaint()
  onHeightChanged: requestPaint()

  onPaint: {
    var ctx = getContext("2d")
    ctx.reset()
    ctx.fillStyle = root.color
    var columns = Math.floor(width / step)
    var rows = Math.floor(height / step)
    var left = (width - (columns - 1) * step) / 2
    var top = (height - (rows - 1) * step) / 2
    for (var c = 0; c < columns; c++) {
      for (var r = 0; r < rows; r++) {
        ctx.beginPath()
        ctx.arc(left + c * step, top + r * step, dot / 2, 0, Math.PI * 2)
        ctx.fill()
      }
    }
  }
}
