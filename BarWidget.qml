import QtQuick
import Quickshell
import Quickshell.Io
import qs.Ui
import qs.Commons
import qs.Commons as Commons
import "display"
import "display/Model.js" as Model
import "display/Power.js" as Power

Panel {
  id: root
  moduleName: "ilyamiro.better-display"
  ipcTarget: "ilyamiro.better-display"

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  function tr(key) { return strings.t(key) }
  function num(value, decimals) { return Commons.I18n.formatNumber(value, decimals) }

  readonly property string font: bar ? bar.fontFamily : Style.font.family
  readonly property color fg: Commons.Color.popups.text
  readonly property color bg: Commons.Color.popups.background
  readonly property color accent: Commons.Color.accent
  readonly property color crust: tint(bg, fg, 0.03)
  readonly property color surface0: tint(bg, fg, 0.07)
  readonly property color surface1: tint(bg, fg, 0.13)
  readonly property color surface2: tint(bg, fg, 0.24)
  readonly property color subtext: tint(fg, bg, 0.3)
  readonly property color overlay: tint(fg, bg, 0.52)
  readonly property real controlRadius: Math.max(Style.cornerRadius, Style.space(7))

  function tint(a, b, amount) {
    return Qt.rgba(a.r + (b.r - a.r) * amount, a.g + (b.g - a.g) * amount, a.b + (b.b - a.b) * amount, 1)
  }
  function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }

  property var displays: []
  property string displaysJson: ""
  property string selectedName: ""
  property bool modern: false
  property var edits: ({})
  property var layoutEdit: null
  property int brightness: -1
  property string brightnessFor: ""
  property int textPreviewIndex: -1
  property real wheelAccumulator: 0
  property var queue: []
  property bool busy: false

  property string focusSection: ""
  property int selectedIndex: 0
  property bool cursorActive: false

  readonly property var enabledDisplays: displays.filter(function(d) { return d.enabled })
  readonly property var current: {
    var fallback = null
    for (var i = 0; i < displays.length; i++) {
      if (displays[i].name === selectedName) return displays[i]
      if (!fallback && displays[i].enabled && displays[i].focused) fallback = displays[i]
    }
    return fallback || enabledDisplays[0] || displays[0] || null
  }
  readonly property var focusedDisplay: {
    for (var i = 0; i < displays.length; i++) if (displays[i].focused && displays[i].enabled) return displays[i]
    return enabledDisplays[0] || null
  }
  readonly property bool currentOn: !!current && current.enabled
  readonly property var edit: current && edits[current.name] ? edits[current.name] : null
  readonly property int curW: edit ? edit.w : (current ? current.width : 0)
  readonly property int curH: edit ? edit.h : (current ? current.height : 0)
  readonly property real curRate: edit ? edit.rate : (current ? current.refreshRate : 0)
  readonly property int curTransform: edit ? edit.transform : (current ? current.transform % 4 : 0)

  readonly property var resolutions: current ? Model.resolutionOptions(current.modes, current.width, current.height) : []
  readonly property int resolutionIndex: {
    for (var i = 0; i < resolutions.length; i++) if (resolutions[i].w === curW && resolutions[i].h === curH) return i
    return -1
  }
  readonly property var refreshes: current ? Model.refreshOptions(current.modes, curW, curH) : []
  readonly property int refreshIndex: Model.nearestIndex(refreshes.map(function(r) { return r.whole }), Math.round(curRate))
  readonly property var scales: current ? Model.availableScales(current.width, current.height) : []
  readonly property int scaleIndex: current ? Model.matchingScaleIndex(scales, current.scale, current.width, current.height) : -1
  readonly property int textIndex: textPreviewIndex >= 0 ? textPreviewIndex : Model.nearestTextStop(Style.font.baseSize)
  readonly property bool pending: Object.keys(edits).length > 0 || layoutChanged
  readonly property bool multi: displays.length > 1

  readonly property var titles: {
    var map = {}
    for (var i = 0; i < displays.length; i++) map[displays[i].name] = Model.displayTitle(displays[i], tr("builtInDisplay"))
    return map
  }
  readonly property var shortTitles: {
    var map = {}
    for (var i = 0; i < displays.length; i++) map[displays[i].name] = displays[i].builtIn ? tr("builtIn") : displays[i].name
    return map
  }

  function scaleFor(display, e) {
    if (e && (e.w !== display.width || e.h !== display.height)) return Number(Model.cleanScale(display.scale, e.w, e.h)) || display.scale
    return display.scale
  }

  function rectsFrom(useEdits) {
    var list = []
    var changed = []
    for (var i = 0; i < displays.length; i++) {
      var d = displays[i]
      if (!d.enabled || d.mirrorOf !== "none" || !(d.width > 0)) continue
      var e = useEdits ? edits[d.name] : null
      var size = Model.logicalSize(e ? e.w : d.width, e ? e.h : d.height, scaleFor(d, e), e ? e.transform : d.transform)
      var x = d.x
      var y = d.y
      if (useEdits && layoutEdit) {
        for (var j = 0; j < layoutEdit.length; j++) {
          if (layoutEdit[j].name !== d.name) continue
          x = layoutEdit[j].x
          y = layoutEdit[j].y
        }
      }
      list.push({ name: d.name, x: x, y: y, w: size.w, h: size.h })
      if (e) changed.push(d.name)
    }
    return Model.settleLayout(list, changed)
  }

  readonly property var actualRects: rectsFrom(false)
  readonly property var layoutRects: rectsFrom(true)
  readonly property bool layoutChanged: layoutEdit !== null && !Model.sameLayout(layoutRects, actualRects)

  readonly property string currentSpecs: {
    if (!current) return ""
    var parts = [num(curW) + "×" + num(curH)]
    if (curRate > 0) parts.push(num(Math.round(curRate)) + " Hz")
    var ppi = Model.pixelDensity(curW, curH, current.physicalWidth, current.physicalHeight)
    if (ppi > 0) parts.push(num(ppi) + " ppi")
    return parts.join(" · ")
  }

  readonly property var sections: {
    var list = []
    if (multi) list.push("displays")
    if (currentOn) {
      if (resolutions.length > 1) list.push("resolution")
      if (refreshes.length > 1) list.push("refresh")
      list.push("rotation")
      if (pending) list.push("apply")
      if (brightness >= 0 && brightnessFor === current.name) list.push("brightness")
    }
    list.push("textsize")
    if (currentOn && scales.length > 1) list.push("scale")
    return list
  }

  function landing(section, fromBelow) {
    if (section === "displays") return Math.max(0, displays.indexOf(current))
    if (section === "resolution") {
      if (!fromBelow) return Math.max(0, resolutionIndex)
      return Math.max(0, resolutions.length - 1)
    }
    if (section === "scale") return Math.max(0, scaleIndex)
    return 0
  }

  function focusOn(section, index) {
    cursorActive = true
    focusSection = section
    selectedIndex = index === undefined ? landing(section, false) : index
  }

  function clampCursor() {
    if (sections.indexOf(focusSection) < 0) {
      focusSection = sections.length > 0 ? sections[0] : ""
      selectedIndex = landing(focusSection, false)
    } else if (focusSection === "resolution" && selectedIndex >= resolutions.length) {
      selectedIndex = Math.max(0, resolutions.length - 1)
    } else if (focusSection === "scale" && selectedIndex >= scales.length) {
      selectedIndex = Math.max(0, scales.length - 1)
    }
  }

  function moveVertical(dy) {
    if (focusSection === "resolution") {
      var next = selectedIndex + dy * 2
      if (next >= 0 && next < resolutions.length) {
        selectedIndex = next
        return
      }
    }
    var at = sections.indexOf(focusSection)
    var target = at + dy
    if (at < 0) target = 0
    if (target < 0 || target >= sections.length) return
    focusSection = sections[target]
    selectedIndex = landing(focusSection, dy < 0)
  }

  function moveHorizontal(dx) {
    if (focusSection === "displays") {
      var i = displays.indexOf(current) + dx
      if (i >= 0 && i < displays.length) selectDisplay(displays[i].name)
      selectedIndex = displays.indexOf(current)
    } else if (focusSection === "resolution") {
      var next = selectedIndex + dx
      if (next >= 0 && next < resolutions.length && Math.floor(next / 2) === Math.floor(selectedIndex / 2)) selectedIndex = next
    } else if (focusSection === "refresh") {
      pickRefresh(Math.max(0, Math.min(refreshes.length - 1, refreshIndex + dx)))
    } else if (focusSection === "rotation") {
      pickTransform((curTransform + dx + 4) % 4)
    } else if (focusSection === "brightness") {
      setBrightness(brightness + dx * 5)
    } else if (focusSection === "textsize") {
      pickTextSize(textIndex + dx)
    } else if (focusSection === "scale") {
      selectedIndex = Math.max(0, Math.min(scales.length - 1, selectedIndex + dx))
    }
  }

  function activate() {
    if (focusSection === "displays") togglePower(current)
    else if (focusSection === "resolution") pickResolution(selectedIndex)
    else if (focusSection === "apply") applyEdits()
    else if (focusSection === "scale" && selectedIndex < scales.length) setScale(scales[selectedIndex])
  }

  function selectDisplay(name) {
    if (name === selectedName && current && current.name === name) return
    selectedName = name
    readBrightness()
  }

  function setEdit(patch) {
    var d = current
    if (!d) return
    var base = edits[d.name] || { w: d.width, h: d.height, rate: d.refreshRate, transform: d.transform % 4 }
    var next = { w: base.w, h: base.h, rate: base.rate, transform: base.transform }
    for (var key in patch) next[key] = patch[key]
    var copy = {}
    for (var name in edits) if (name !== d.name) copy[name] = edits[name]
    var same = next.w === d.width && next.h === d.height
      && Math.round(next.rate) === Math.round(d.refreshRate) && next.transform === d.transform % 4
    if (!same) copy[d.name] = next
    edits = copy
  }

  function pickResolution(index) {
    var r = resolutions[index]
    if (!r || !current) return
    setEdit({ w: r.w, h: r.h, rate: Model.bestRateFor(current.modes, r.w, r.h, curRate) })
  }

  function pickRefresh(index) {
    var r = refreshes[index]
    if (r) setEdit({ rate: r.rate })
  }

  function pickTransform(t) {
    setEdit({ transform: t })
  }

  function dropDisplay(name, x, y) {
    var placed = Model.dropDisplay(layoutRects, name, Math.round(x), Math.round(y), Style.space(12) / Math.max(0.001, mapScale()))
    if (placed) layoutEdit = placed
  }

  function mapScale() {
    var map = panel.loadedContent ? panel.loadedContent.layoutMap : null
    return map ? map.k : 0.1
  }

  function resetEdits() {
    edits = ({})
    layoutEdit = null
  }

  function applyEdits() {
    if (!pending) return
    var rects = layoutRects
    var commands = []
    if (modern) {
      for (var name in edits) {
        var d = byName(name)
        var e = edits[name]
        if (!d) continue
        if (e.w !== d.width || e.h !== d.height || Math.round(e.rate) !== Math.round(d.refreshRate))
          commands.push(["omarchy-hyprland-monitor-resolution", "--monitor", name, Model.modeString(e.w, e.h, e.rate)])
        if (e.transform !== d.transform % 4)
          commands.push(["omarchy-hyprland-monitor-rotate", "--monitor", name, String(e.transform * 90)])
      }
      if (rects.length > 1 && !Model.sameLayout(rects, actualRects))
        commands.push(["omarchy-hyprland-monitor-layout"].concat(rects.map(function(r) { return r.name + "=" + r.x + "x" + r.y })))
    } else {
      var exprs = []
      for (var i = 0; i < rects.length; i++) {
        var r = rects[i]
        var display = byName(r.name)
        var change = edits[r.name]
        if (!display || (!change && rects.length < 2)) continue
        var w = change ? change.w : display.width
        var h = change ? change.h : display.height
        var expr = Model.monitorExpr({
          name: r.name,
          mode: Model.modeString(w, h, change ? change.rate : display.refreshRate),
          position: rects.length > 1 ? r.x + "x" + r.y : "auto",
          scale: Model.normalizeScale(scaleFor(display, change)),
          transform: change ? change.transform : display.transform
        })
        if (expr) exprs.push(expr)
      }
      if (exprs.length > 0) commands.push(["hyprctl", "eval", exprs.join("\n")])
    }
    resetEdits()
    for (var c = 0; c < commands.length; c++) runAction(commands[c])
    if (focusSection === "apply") focusSection = sections.indexOf("rotation") >= 0 ? "rotation" : ""
  }

  function byName(name) {
    for (var i = 0; i < displays.length; i++) if (displays[i].name === name) return displays[i]
    return null
  }

  function setScale(value) {
    var d = current
    if (!d || !d.enabled) return
    if (modern) {
      runAction(["omarchy-hyprland-monitor-scaling", "--monitor", d.name, value])
    } else if (d.focused) {
      runAction(["omarchy-hyprland-monitor-scaling", value])
    } else {
      var expr = Model.monitorExpr({
        name: d.name,
        mode: Model.modeString(d.width, d.height, d.refreshRate),
        position: d.x + "x" + d.y,
        scale: Model.cleanScale(value, d.width, d.height)
      })
      if (expr) runAction(["hyprctl", "eval", expr])
    }
  }

  function togglePower(d) {
    if (!d) return
    if (d.enabled && enabledDisplays.length <= 1) return
    runAction({ power: d.name, on: !d.enabled })
  }

  function powerCommand(name, on) {
    var expr = Model.monitorExpr({ name: name, disabled: !on })
    return expr ? ["hyprctl", "eval", expr] : null
  }

  function finishPowerOff(name, raw) {
    var live = raw.length > 262144 ? [] : Model.parseDisplays(raw)
    var off = Model.pendingOff(live, Power.turnedOff())
    var command = Model.canPowerOff(live, name, off) ? powerCommand(name, false) : null
    if (command) off[name] = true
    Power.setTurnedOff(off)
    if (command) {
      startAction(command, name)
    } else {
      Power.release(root)
      runNext()
    }
  }

  function startAction(command, poweringOff) {
    actionProc.poweringOff = poweringOff || ""
    actionProc.command = command
    actionProc.running = true
  }

  function pickTextSize(index) {
    var i = Math.max(0, Math.min(Model.TEXT_SIZE_STOPS.length - 1, Math.round(index)))
    if (i === textIndex) return
    textPreviewIndex = i
    textSizeProc.pendingSize = Model.TEXT_SIZE_STOPS[i]
    if (!textSizeProc.running) textSizeProc.start()
  }

  function runAction(command) {
    queue = queue.concat([command])
    if (!busy) runNext()
  }

  function runNext() {
    if (queue.length === 0) {
      busy = false
      refresh()
      return
    }
    busy = true
    var next = queue[0]
    queue = queue.slice(1)
    if (next.power === undefined) {
      startAction(next)
    } else if (!next.on) {
      if (!Power.acquire(root)) {
        queue = [next].concat(queue)
        powerWait.restart()
        return
      }
      powerCheck.target = next.power
      powerCheck.output = ""
      powerCheck.running = true
    } else {
      var command = powerCommand(next.power, true)
      if (!command) {
        runNext()
        return
      }
      var off = Power.turnedOff()
      delete off[next.power]
      Power.setTurnedOff(off)
      startAction(command)
    }
  }

  function refresh() {
    if (stateProc.running) stateProc.again = true
    else stateProc.running = true
  }

  function readBrightness() {
    var d = opened ? current : focusedDisplay
    if (!d || !d.enabled) {
      brightness = -1
      brightnessFor = ""
      return
    }
    if (brightnessReader.running) {
      brightnessReader.again = true
      return
    }
    brightnessReader.target = d.name
    brightnessReader.command = ["omarchy-brightness-display", "--monitor", d.name]
    brightnessReader.running = true
  }

  function setBrightness(value, osd) {
    var d = opened ? current : focusedDisplay
    if (!d || brightness < 0 || brightnessFor !== d.name) return
    brightness = Model.clampBrightness(value)
    brightnessWriter.queued = { name: d.name, percent: brightness }
    if (!brightnessWriter.running) brightnessWriter.start()
    if (osd) showBrightnessOsd(brightness)
  }

  function showBrightnessOsd(percent) {
    if (!bar || !bar.shell || typeof bar.shell.summon !== "function") return
    bar.shell.summon("omarchy.osd", JSON.stringify({ icon: "brightness", value: percent }))
  }

  onOpenedChanged: {
    if (opened) {
      selectedName = ""
      resetEdits()
      textPreviewIndex = -1
      cursorActive = false
      refresh()
      readBrightness()
      focusSection = sections.indexOf("resolution") >= 0 ? "resolution" : (sections[0] || "")
      selectedIndex = landing(focusSection, false)
    } else {
      resetEdits()
    }
  }

  onSectionsChanged: clampCursor()

  Component.onCompleted: {
    capabilityProc.running = true
    refresh()
  }

  Component.onDestruction: Power.release(root)

  Connections {
    target: Quickshell
    function onScreensChanged() {
      var live = Quickshell.screens.map(function(s) { return { name: s.name, enabled: true } })
      Power.setTurnedOff(Model.pendingOff(live, Power.turnedOff()))
    }
  }

  Timer {
    id: powerWait
    interval: 100
    onTriggered: root.runNext()
  }

  Timer {
    interval: 5000
    repeat: true
    running: root.opened
    onTriggered: {
      root.refresh()
      root.readBrightness()
    }
  }

  Connections {
    target: Style
    function onFontBaseSizeChanged() {
      if (root.textPreviewIndex >= 0 && Model.nearestTextStop(Style.font.baseSize) === root.textPreviewIndex)
        root.textPreviewIndex = -1
    }
  }

  Process {
    id: capabilityProc
    command: ["bash", "-c", "command -v omarchy-hyprland-monitor-resolution >/dev/null && command -v omarchy-hyprland-monitor-rotate >/dev/null && command -v omarchy-hyprland-monitor-layout >/dev/null && echo modern || echo legacy"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.modern = String(text).trim() === "modern"
    }
  }

  Process {
    id: stateProc
    property bool again: false
    command: ["hyprctl", "monitors", "all", "-j"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var raw = String(text || "")
        if (raw.length > 262144) return
        var parsed = Model.parseDisplays(raw)
        var shape = JSON.stringify(parsed)
        if (shape === root.displaysJson) return
        root.displaysJson = shape
        root.displays = parsed
        var kept = {}
        for (var name in root.edits) if (root.byName(name)) kept[name] = root.edits[name]
        root.edits = kept
        if (root.brightnessFor === "" || !root.byName(root.brightnessFor)) root.readBrightness()
      }
    }
    onRunningChanged: if (!running && again) {
      again = false
      running = true
    }
  }

  Process {
    id: brightnessReader
    property bool again: false
    property string target: ""
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        if (brightnessWriter.running || brightnessWriter.queued) return
        root.brightness = Model.parseBrightness(text)
        root.brightnessFor = root.brightness >= 0 ? brightnessReader.target : ""
      }
    }
    onExited: function(code) {
      if (code !== 0 && !brightnessWriter.running) {
        root.brightness = -1
        root.brightnessFor = ""
      }
    }
    onRunningChanged: if (!running && again) {
      again = false
      root.readBrightness()
    }
  }

  Process {
    id: brightnessWriter
    property var queued: null
    function start() {
      if (!queued) return
      command = ["omarchy-brightness-display", "--no-osd", "--monitor", queued.name, queued.percent + "%"]
      queued = null
      running = true
    }
    onRunningChanged: if (!running && queued) start()
  }

  Process {
    id: textSizeProc
    property int pendingSize: 0
    function start() {
      if (pendingSize <= 0) return
      command = ["omarchy-display-text-size", String(pendingSize)]
      pendingSize = 0
      running = true
    }
    onRunningChanged: if (!running && pendingSize > 0) start()
  }

  Process {
    id: actionProc
    property string poweringOff: ""
    onExited: function(exitCode) {
      if (exitCode === 0 || !poweringOff) return
      var off = Power.turnedOff()
      delete off[poweringOff]
      Power.setTurnedOff(off)
    }
    onRunningChanged: {
      if (running) return
      if (poweringOff) Power.release(root)
      root.runNext()
    }
  }

  Process {
    id: powerCheck
    property string target: ""
    property string output: ""
    command: ["hyprctl", "monitors", "all", "-j"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: powerCheck.output = String(text || "")
    }
    onRunningChanged: if (!running) root.finishPowerOff(target, output)
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: Quickshell.screens.length > 1 ? "󰍺" : "󰍹"
    tooltipText: root.opened ? "" : root.tr("tooltip")
    onPressed: function(mouseButton) { root.toggle() }
    onWheelMoved: function(delta) {
      var wheel = Util.wheelSteps(root.wheelAccumulator, delta)
      root.wheelAccumulator = wheel.remainder
      if (wheel.steps === 0) return
      var target = root.opened ? root.current : root.focusedDisplay
      if (!target || root.brightnessFor !== target.name || root.brightness < 0) {
        root.readBrightness()
        return
      }
      root.setBrightness(root.brightness + wheel.steps * 5, true)
    }
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: panel.loadedContent
    contentWidth: panel.fittedContentWidth(Style.space(500))
    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight, Style.space(640))

    content: PanelKeyCatcher {
      id: keys
      property alias layoutMap: layoutMap
      implicitHeight: body.implicitHeight
      anchors.fill: parent

      onMoveRequested: function(dx, dy) {
        if (!root.cursorActive) {
          root.cursorActive = true
          return
        }
        if (dy !== 0) root.moveVertical(dy)
        else if (dx !== 0) root.moveHorizontal(dx)
      }
      onActivateRequested: if (root.cursorActive) root.activate()
      onCloseRequested: root.close()
      onTabRequested: function(direction) { root.switchPanel(direction) }
      onTextKey: function(text, modifiers) {
        if (text === "r" && root.currentOn) root.pickTransform((root.curTransform + 1) % 4)
        else if (text === "a" && root.pending) root.applyEdits()
      }

      Flickable {
        anchors.fill: parent
        contentWidth: width
        contentHeight: body.implicitHeight
        clip: true
        interactive: body.implicitHeight > height
        boundsBehavior: Flickable.StopAtBounds

        Column {
          id: body
          width: parent.width
          spacing: Style.space(12)

          Row {
            id: top
            width: parent.width
            spacing: Style.space(14)

            Column {
              id: left
              width: Style.space(206)
              spacing: Style.space(8)

              MonitorPreview {
                visible: !root.multi
                width: parent.width
                ctx: root
                modeWidth: root.curW
                modeHeight: root.curH
                orientation: root.curTransform
                glyph: root.current && root.current.builtIn ? "󰌢" : "󰍹"
                title: root.current ? root.current.name : ""
                specs: root.num(root.curW) + "×" + root.num(root.curH) + (root.curRate > 0 ? " @ " + root.num(Math.round(root.curRate)) + " Hz" : "")
              }

              LayoutMap {
                id: layoutMap
                visible: root.multi
                width: parent.width
                ctx: root
                rects: root.layoutRects
                labels: root.shortTitles
                selectedName: root.current ? root.current.name : ""
                hasCursor: root.cursorActive && root.focusSection === "displays"
                onSelected: function(name) { root.selectDisplay(name) }
                onDropped: function(name, x, y) { root.dropDisplay(name, x, y) }
                onHovered: root.focusOn("displays", root.displays.indexOf(root.current))
              }

              Item {
                width: parent.width
                height: Math.max(titleColumn.implicitHeight, powerButton.height)

                Column {
                  id: titleColumn
                  anchors.left: parent.left
                  anchors.right: powerButton.visible ? powerButton.left : parent.right
                  anchors.rightMargin: Style.space(6)
                  anchors.verticalCenter: parent.verticalCenter
                  spacing: Style.space(1)

                  Text {
                    width: parent.width
                    textFormat: Text.PlainText
                    text: root.current ? root.titles[root.current.name] : root.tr("title")
                    color: root.fg
                    font.family: root.font
                    font.pixelSize: Style.font.subtitle
                    font.bold: true
                    elide: Text.ElideRight
                  }

                  Text {
                    width: parent.width
                    textFormat: Text.PlainText
                    text: root.currentOn ? root.currentSpecs : root.tr("displayOff")
                    color: root.subtext
                    font.family: root.font
                    font.pixelSize: Style.font.caption
                    elide: Text.ElideRight
                  }
                }

                Pill {
                  id: powerButton
                  visible: root.multi
                  anchors.right: parent.right
                  anchors.verticalCenter: parent.verticalCenter
                  ctx: root
                  width: implicitWidth
                  text: root.currentOn ? root.tr("turnOff") : root.tr("turnOn")
                  enabledPill: !root.currentOn || root.enabledDisplays.length > 1
                  hasCursor: root.cursorActive && root.focusSection === "displays"
                  onClicked: root.togglePower(root.current)
                  onHovered: root.focusOn("displays", root.displays.indexOf(root.current))
                }
              }

              Text {
                visible: root.multi && root.enabledDisplays.length > 1
                width: parent.width
                textFormat: Text.PlainText
                text: root.tr("arrangeHint")
                color: root.overlay
                font.family: root.font
                font.pixelSize: Style.font.caption
                wrapMode: Text.WordWrap
              }

              Flow {
                visible: root.displays.length > root.enabledDisplays.length
                width: parent.width
                spacing: Style.space(4)

                Repeater {
                  model: root.displays.filter(function(d) { return !d.enabled })

                  Pill {
                    required property var modelData
                    ctx: root
                    width: implicitWidth
                    text: root.shortTitles[modelData.name] + " · " + root.tr("off")
                    active: root.current && root.current.name === modelData.name
                    onClicked: root.selectDisplay(modelData.name)
                  }
                }
              }
            }

            Column {
              id: right
              width: parent.width - left.width - top.spacing
              spacing: Style.space(10)

              Text {
                visible: !root.currentOn
                width: parent.width
                topPadding: Style.space(40)
                horizontalAlignment: Text.AlignHCenter
                textFormat: Text.PlainText
                text: root.tr("offHint")
                color: root.subtext
                font.family: root.font
                font.pixelSize: Style.font.body
                wrapMode: Text.WordWrap
              }

              SectionLabel {
                visible: root.currentOn && root.resolutions.length > 0
                text: root.tr("resolution")
              }

              Grid {
                id: resolutionGrid
                visible: root.currentOn && root.resolutions.length > 0
                width: parent.width
                columns: 2
                columnSpacing: Style.space(6)
                rowSpacing: Style.space(6)

                Repeater {
                  model: root.currentOn ? root.resolutions : []

                  Pill {
                    required property var modelData
                    required property int index
                    ctx: root
                    width: (resolutionGrid.width - resolutionGrid.columnSpacing) / 2
                    text: modelData.label
                    detail: root.num(modelData.w) + "×" + root.num(modelData.h)
                    active: index === root.resolutionIndex
                    hasCursor: root.cursorActive && root.focusSection === "resolution" && root.selectedIndex === index
                    onClicked: {
                      root.focusOn("resolution", index)
                      root.pickResolution(index)
                    }
                    onHovered: root.focusOn("resolution", index)
                  }
                }
              }

              Row {
                visible: root.currentOn
                width: parent.width
                spacing: Style.space(12)

                Column {
                  spacing: Style.space(3)

                  RotationDial {
                    id: dial
                    ctx: root
                    orientation: root.curTransform
                    hasCursor: root.cursorActive && root.focusSection === "rotation"
                    onPicked: function(t) {
                      root.focusOn("rotation", 0)
                      root.pickTransform(t)
                    }
                    onHovered: root.focusOn("rotation", 0)
                  }

                  Text {
                    anchors.horizontalCenter: dial.horizontalCenter
                    textFormat: Text.PlainText
                    text: root.num(root.curTransform * 90) + "°"
                    color: root.subtext
                    font.family: root.font
                    font.pixelSize: Style.font.caption
                  }
                }

                Column {
                  width: parent.width - dial.width - parent.spacing
                  anchors.verticalCenter: parent.verticalCenter
                  spacing: Style.space(6)

                  Item {
                    width: parent.width
                    height: refreshLabel.implicitHeight

                    SectionLabel {
                      id: refreshLabel
                      anchors.left: parent.left
                      anchors.right: refreshValue.left
                      anchors.rightMargin: Style.space(6)
                      text: root.tr("refreshRate")
                    }

                    Text {
                      id: refreshValue
                      anchors.right: parent.right
                      anchors.verticalCenter: parent.verticalCenter
                      textFormat: Text.PlainText
                      text: root.curRate > 0 ? root.num(Math.round(root.curRate)) + " Hz" : "—"
                      color: root.accent
                      font.family: root.font
                      font.pixelSize: Style.font.body
                      font.bold: true
                    }
                  }

                  StepSlider {
                    visible: root.refreshes.length > 1
                    width: parent.width
                    ctx: root
                    labels: root.refreshes.map(function(r) { return root.num(r.whole) })
                    value: Math.max(0, root.refreshIndex)
                    hasCursor: root.cursorActive && root.focusSection === "refresh"
                    onMoved: function(v) { root.pickRefresh(Math.round(v)) }
                    onHovered: root.focusOn("refresh", 0)
                  }
                }
              }

              Item {
                visible: root.currentOn
                width: parent.width
                height: applyButton.height

                Text {
                  anchors.left: parent.left
                  anchors.right: resetButton.visible ? resetButton.left : applyButton.left
                  anchors.rightMargin: Style.space(8)
                  anchors.verticalCenter: parent.verticalCenter
                  visible: root.pending
                  textFormat: Text.PlainText
                  text: root.modern ? root.tr("pendingHint") : root.tr("sessionHint")
                  color: root.overlay
                  font.family: root.font
                  font.pixelSize: Style.font.caption
                  wrapMode: Text.WordWrap
                  maximumLineCount: 2
                  elide: Text.ElideRight
                }

                Pill {
                  id: resetButton
                  visible: root.pending
                  anchors.right: applyButton.left
                  anchors.rightMargin: Style.space(6)
                  anchors.verticalCenter: parent.verticalCenter
                  ctx: root
                  width: implicitWidth
                  height: applyButton.height
                  text: root.tr("reset")
                  onClicked: root.resetEdits()
                }

                Rectangle {
                  id: applyButton
                  anchors.right: parent.right
                  width: applyLabel.implicitWidth + Style.space(36)
                  height: Style.space(30)
                  radius: height / 2
                  color: root.pending ? root.accent : root.surface0
                  border.width: root.cursorActive && root.focusSection === "apply" ? Math.max(2, Style.space(2)) : 0
                  border.color: root.fg
                  scale: applyMouse.pressed && root.pending ? 0.96 : 1

                  Behavior on color { ColorAnimation { duration: Style.duration(180) } }
                  Behavior on scale { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }

                  Text {
                    id: applyLabel
                    anchors.centerIn: parent
                    textFormat: Text.PlainText
                    text: root.tr("apply")
                    color: root.pending ? root.bg : root.overlay
                    font.family: root.font
                    font.pixelSize: Style.font.body
                    font.bold: true
                  }

                  MouseArea {
                    id: applyMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: root.pending ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onContainsMouseChanged: if (containsMouse && root.pending) root.focusOn("apply", 0)
                    onClicked: root.applyEdits()
                  }
                }
              }
            }
          }

          Rectangle {
            width: parent.width
            height: 1
            color: root.surface1
          }

          Column {
            width: parent.width
            spacing: Style.space(10)

            SliderRow {
              visible: root.currentOn && root.brightness >= 0 && root.current && root.brightnessFor === root.current.name
              label: root.tr("brightness")
              valueText: root.num(slider.dragging ? slider.liveValue : root.brightness) + "%"
              StepSlider {
                id: slider
                anchors.fill: parent
                ctx: root
                minimum: 1
                maximum: 100
                value: Math.max(1, root.brightness)
                hasCursor: root.cursorActive && root.focusSection === "brightness"
                onMoved: function(v) { root.setBrightness(v, false) }
                onHovered: root.focusOn("brightness", 0)
              }
            }

            SliderRow {
              label: root.tr("textSize")
              valueText: root.num(Model.TEXT_SIZE_STOPS[root.textIndex]) + " px"
              StepSlider {
                anchors.fill: parent
                ctx: root
                labels: Model.TEXT_SIZE_STOPS.map(function(px) { return root.num(px) })
                value: root.textIndex
                hasCursor: root.cursorActive && root.focusSection === "textsize"
                onReleased: function(v) { root.pickTextSize(v) }
                onHovered: root.focusOn("textsize", 0)
              }
            }

            Row {
              visible: root.currentOn && root.scales.length > 1
              width: parent.width
              spacing: Style.space(10)

              SectionLabel {
                width: Style.space(86)
                anchors.verticalCenter: parent.verticalCenter
                text: root.tr("scale")
              }

              Row {
                id: scaleRow
                width: parent.width - Style.space(96)
                spacing: Style.space(5)

                Repeater {
                  model: root.currentOn ? root.scales : []

                  Pill {
                    required property string modelData
                    required property int index
                    ctx: root
                    width: (scaleRow.width - scaleRow.spacing * (root.scales.length - 1)) / root.scales.length
                    text: root.num(Number(Model.cleanScale(modelData, root.current.width, root.current.height))) + "×"
                    active: index === root.scaleIndex
                    hasCursor: root.cursorActive && root.focusSection === "scale" && root.selectedIndex === index
                    onClicked: {
                      root.focusOn("scale", index)
                      root.setScale(modelData)
                    }
                    onHovered: root.focusOn("scale", index)
                  }
                }
              }
            }
          }
        }
      }
    }
  }

  component SectionLabel: Text {
    textFormat: Text.PlainText
    color: root.subtext
    font.family: root.font
    font.pixelSize: Style.font.caption
    font.bold: true
    font.letterSpacing: 0.4
    elide: Text.ElideRight
  }

  component SliderRow: Row {
    id: sliderRow
    property string label: ""
    property string valueText: ""
    default property alias control: holder.data
    width: parent ? parent.width : 0
    spacing: Style.space(10)

    SectionLabel {
      width: Style.space(86)
      y: Style.space(1)
      text: sliderRow.label
    }

    Item {
      id: holder
      width: sliderRow.width - Style.space(86) - Style.space(52) - sliderRow.spacing * 2
      height: children.length > 0 ? children[0].implicitHeight : 0
    }

    Text {
      width: Style.space(52)
      horizontalAlignment: Text.AlignRight
      textFormat: Text.PlainText
      text: sliderRow.valueText
      color: root.fg
      font.family: root.font
      font.pixelSize: Style.font.caption
      font.bold: true
    }
  }
}
