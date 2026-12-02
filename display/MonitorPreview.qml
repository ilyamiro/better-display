import QtQuick
import qs.Commons

Item {
  id: root

  property var ctx
  property real modeWidth: 1920
  property real modeHeight: 1080
  property int orientation: 0
  property string glyph: "󰍹"
  property string title: ""
  property string specs: ""

  readonly property bool portrait: orientation % 2 === 1
  readonly property real aspect: {
    var w = Math.max(1, portrait ? modeHeight : modeWidth)
    var h = Math.max(1, portrait ? modeWidth : modeHeight)
    return Math.max(0.4, Math.min(3, w / h))
  }
  readonly property real standHeight: Style.space(30)
  readonly property real maxBezelWidth: width * 0.9
  readonly property real maxBezelHeight: height - standHeight + Style.space(6)
  readonly property real bezelWidth: Math.min(maxBezelWidth, maxBezelHeight * aspect)
  readonly property real bezelHeight: bezelWidth / aspect

  implicitHeight: Style.space(150)

  Rectangle {
    id: base
    anchors.bottom: parent.bottom
    anchors.horizontalCenter: parent.horizontalCenter
    width: Style.space(64)
    height: Style.space(5)
    radius: height / 2
    color: root.ctx.surface2
  }

  Rectangle {
    id: neck
    anchors.bottom: base.top
    anchors.horizontalCenter: parent.horizontalCenter
    width: Style.space(18)
    height: root.standHeight - base.height
    color: root.ctx.surface1

    Rectangle {
      anchors.centerIn: parent
      width: Style.space(5)
      height: parent.height * 0.45
      radius: width / 2
      color: root.ctx.bg
    }
  }

  Rectangle {
    id: bezel
    anchors.bottom: neck.top
    anchors.bottomMargin: -Style.space(6)
    anchors.horizontalCenter: parent.horizontalCenter
    width: root.bezelWidth
    height: root.bezelHeight
    radius: root.ctx.controlRadius + Style.space(2)
    color: root.ctx.crust
    border.color: root.ctx.surface2
    border.width: Math.max(1, Style.space(2) - 1)

    Behavior on width { NumberAnimation { duration: Style.duration(240); easing.type: Easing.OutCubic } }
    Behavior on height { NumberAnimation { duration: Style.duration(240); easing.type: Easing.OutCubic } }

    Rectangle {
      id: screen
      anchors.fill: parent
      anchors.margins: Style.space(6)
      radius: root.ctx.controlRadius
      clip: true
      gradient: Gradient {
        GradientStop { position: 0; color: root.ctx.tint(root.ctx.surface0, root.ctx.accent, 0.18) }
        GradientStop { position: 1; color: root.ctx.tint(root.ctx.surface0, root.ctx.accent, 0.06) }
      }

      DotGrid {
        anchors.fill: parent
        color: root.ctx.alpha(root.ctx.fg, 0.08)
      }

      Column {
        id: info
        anchors.centerIn: parent
        spacing: Style.space(2)
        rotation: (root.orientation % 4) * 90
        scale: Math.min(1, (root.portrait ? screen.height : screen.width) * 0.92 / Math.max(1, width),
                           (root.portrait ? screen.width : screen.height) * 0.92 / Math.max(1, height))

        Behavior on rotation {
          RotationAnimation { duration: Style.duration(240); easing.type: Easing.OutCubic; direction: RotationAnimation.Shortest }
        }

        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          textFormat: Text.PlainText
          text: root.glyph
          color: root.ctx.accent
          font.family: root.ctx.font
          font.pixelSize: Style.font.display
        }

        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          textFormat: Text.PlainText
          text: root.title
          color: root.ctx.fg
          font.family: root.ctx.font
          font.pixelSize: Style.font.body
          font.bold: true
        }

        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          textFormat: Text.PlainText
          text: root.specs
          color: root.ctx.subtext
          font.family: root.ctx.font
          font.pixelSize: Style.font.caption
        }
      }
    }
  }
}
