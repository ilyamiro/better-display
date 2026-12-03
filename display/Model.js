var SCALE_PRESETS = ["1", "1.25", "1.6", "2", "3", "4"]
var TEXT_SIZE_STOPS = [9, 10, 11, 12, 14, 16, 20]
var RESOLUTION_LIMIT = 8
var RESOLUTION_MIN_HEIGHT = 720
var REFRESH_MIN = 23.5

function safeName(name) {
  return typeof name === "string" && /^[A-Za-z0-9._-]{1,64}$/.test(name)
}

function isBuiltIn(name) {
  return /^(eDP|LVDS|DSI)-/.test(String(name || ""))
}

function clampBrightness(value) {
  var n = Number(value)
  if (!isFinite(n)) return 1
  return Math.max(1, Math.min(100, Math.round(n)))
}

function parseBrightness(text) {
  var match = /^\s*(\d{1,3})\s*%?\s*$/.exec(String(text || "").split("\n")[0])
  if (!match) return -1
  var n = Number(match[1])
  return n >= 0 && n <= 100 ? n : -1
}

function normalizeScale(scale) {
  var n = parseFloat(String(scale || ""))
  if (!isFinite(n)) return ""
  return String(Math.round(n * 100) / 100)
}

function gcd(a, b) {
  while (b) {
    var remainder = a % b
    a = b
    b = remainder
  }
  return a
}

function cleanScale(scale, width, height) {
  var requested = Number(scale)
  var w = Number(width)
  var h = Number(height)
  if (!isFinite(requested) || !isFinite(w) || !isFinite(h) || requested <= 0 || w <= 0 || h <= 0) return ""
  var divisor = gcd(Math.round(w * 120), Math.round(h * 120))
  var units = Math.round(requested * 120)
  if (units > divisor) units = divisor
  while (divisor % units !== 0) units++
  return normalizeScale(units / 120)
}

function availableScales(width, height) {
  if (!(Number(width) > 0 && Number(height) > 0)) return SCALE_PRESETS.slice()
  var best = {}
  for (var i = 0; i < SCALE_PRESETS.length; i++) {
    var requested = Number(SCALE_PRESETS[i])
    var key = cleanScale(requested, width, height)
    if (!key) continue
    var distance = Math.abs(requested - Number(key))
    if (!best[key] || distance < best[key].distance)
      best[key] = { value: SCALE_PRESETS[i], index: i, distance: distance }
  }
  return Object.keys(best)
    .map(function(key) { return best[key] })
    .sort(function(a, b) { return a.index - b.index })
    .map(function(entry) { return entry.value })
}

function matchingScaleIndex(scales, current, width, height) {
  var target = normalizeScale(current)
  var bestIndex = -1
  var bestDistance = Infinity
  for (var i = 0; scales && i < scales.length; i++) {
    if (cleanScale(scales[i], width, height) !== target) continue
    var distance = Math.abs(Number(scales[i]) - Number(current))
    if (distance < bestDistance) {
      bestIndex = i
      bestDistance = distance
    }
  }
  return bestIndex
}

function parseModes(availableModes) {
  var modes = []
  if (!Array.isArray(availableModes)) return modes
  for (var i = 0; i < availableModes.length && i < 256; i++) {
    var match = /^(\d{2,5})x(\d{2,5})@(\d{1,3}(?:\.\d+)?)Hz$/.exec(String(availableModes[i]))
    if (!match) continue
    modes.push({ w: Number(match[1]), h: Number(match[2]), rate: Number(match[3]) })
  }
  return modes
}

function parseDisplays(raw) {
  var list = []
  try {
    list = JSON.parse(String(raw || "[]"))
  } catch (e) {
    list = []
  }
  if (!Array.isArray(list)) return []

  var displays = []
  for (var i = 0; i < list.length && displays.length < 16; i++) {
    var d = list[i]
    if (!d || !safeName(d.name)) continue
    displays.push({
      name: d.name,
      make: String(d.make || "").slice(0, 64),
      model: String(d.model || "").slice(0, 64),
      enabled: d.disabled !== true,
      awake: d.dpmsStatus !== false,
      focused: d.focused === true,
      width: Math.max(0, Math.round(Number(d.width) || 0)),
      height: Math.max(0, Math.round(Number(d.height) || 0)),
      refreshRate: Number(d.refreshRate) || 0,
      x: Math.round(Number(d.x) || 0),
      y: Math.round(Number(d.y) || 0),
      scale: Number(d.scale) || 1,
      transform: Math.max(0, Math.min(7, Math.round(Number(d.transform) || 0))),
      mirrorOf: String(d.mirrorOf || "none"),
      physicalWidth: Number(d.physicalWidth) || 0,
      physicalHeight: Number(d.physicalHeight) || 0,
      modes: parseModes(d.availableModes),
      builtIn: isBuiltIn(d.name)
    })
  }
  return displays
}

var RESOLUTION_NAMES = {
  "7680x4320": "8K", "5120x2880": "5K", "5120x2160": "5K2K", "4096x2160": "DCI 4K",
  "3840x2400": "WQUXGA", "3840x2160": "4K", "3840x1600": "UW4K", "3440x1440": "UWQHD",
  "3200x1800": "QHD+", "2880x1800": "3K", "2560x1600": "WQXGA", "2560x1440": "QHD",
  "2560x1080": "UWFHD", "2048x1152": "QWXGA", "1920x1440": "1440p", "1920x1200": "WUXGA",
  "1920x1080": "FHD", "1680x1050": "WSXGA+", "1600x1200": "UXGA", "1600x900": "HD+",
  "1440x900": "WXGA+", "1400x1050": "SXGA+", "1366x768": "FWXGA", "1360x768": "FWXGA",
  "1280x1024": "SXGA", "1280x960": "SXGA-", "1280x800": "WXGA", "1280x768": "WXGA",
  "1280x720": "HD", "1024x768": "XGA", "800x600": "SVGA", "640x480": "VGA"
}

function resolutionLabel(w, h) {
  return RESOLUTION_NAMES[w + "x" + h] || (h + "p")
}

function resolutionOptions(modes, currentW, currentH) {
  var sizes = {}
  var order = []
  for (var i = 0; modes && i < modes.length; i++) {
    var key = modes[i].w + "x" + modes[i].h
    if (!sizes[key]) {
      sizes[key] = { w: modes[i].w, h: modes[i].h }
      order.push(key)
    }
  }
  if (order.length === 0) return []

  var all = order.map(function(key) { return sizes[key] })
  all.sort(function(a, b) { return b.w * b.h - a.w * a.h || b.w - a.w })
  var native = all[0]
  var aspect = native.w / native.h
  var sameShape = function(size) { return Math.abs(size.w / size.h - aspect) < 0.02 }

  var picked = all.filter(function(size) { return size.h >= RESOLUTION_MIN_HEIGHT && sameShape(size) })
  var known = function(size) { return RESOLUTION_NAMES[size.w + "x" + size.h] ? 0 : 1 }
  var others = all.filter(function(size) { return size.h >= RESOLUTION_MIN_HEIGHT && !sameShape(size) })
  others.sort(function(a, b) { return known(a) - known(b) || b.w * b.h - a.w * a.h })
  picked = picked.concat(others).slice(0, RESOLUTION_LIMIT)

  var currentKey = Number(currentW) + "x" + Number(currentH)
  var hasCurrent = picked.some(function(size) { return size.w + "x" + size.h === currentKey })
  if (!hasCurrent && sizes[currentKey]) {
    if (picked.length >= RESOLUTION_LIMIT) picked.pop()
    picked.push(sizes[currentKey])
  }

  picked.sort(function(a, b) { return b.w * b.h - a.w * a.h || b.w - a.w })
  return picked.map(function(size) {
    return { w: size.w, h: size.h, key: size.w + "x" + size.h, label: resolutionLabel(size.w, size.h) }
  })
}

function refreshOptions(modes, w, h) {
  var rates = {}
  for (var i = 0; modes && i < modes.length; i++) {
    var m = modes[i]
    if (m.w !== Number(w) || m.h !== Number(h) || !(m.rate >= REFRESH_MIN)) continue
    var whole = Math.round(m.rate)
    if (!rates[whole] || m.rate > rates[whole]) rates[whole] = m.rate
  }
  return Object.keys(rates).map(Number).sort(function(a, b) { return a - b }).map(function(whole) {
    return { whole: whole, rate: Math.round(rates[whole] * 100) / 100 }
  })
}

function nearestIndex(values, target) {
  var best = -1
  var bestDistance = Infinity
  for (var i = 0; values && i < values.length; i++) {
    var distance = Math.abs(Number(values[i]) - Number(target))
    if (distance < bestDistance) {
      best = i
      bestDistance = distance
    }
  }
  return best
}

function bestRateFor(modes, w, h, preferred) {
  var options = refreshOptions(modes, w, h)
  if (options.length === 0) return 0
  var index = nearestIndex(options.map(function(o) { return o.whole }), Math.round(preferred))
  return options[index < 0 ? options.length - 1 : index].rate
}

function displayTitle(display, builtInLabel) {
  if (!display) return ""
  if (display.builtIn) return builtInLabel || display.name
  var model = String(display.model || "").trim()
  if (model && !/^(0x)?[0-9a-f]+$/i.test(model)) return model
  return String(display.make || "").trim() || display.name
}

function pixelDensity(width, height, physicalWidth, physicalHeight) {
  if (!(width > 0 && height > 0 && physicalWidth > 0 && physicalHeight > 0)) return 0
  var across = width / (physicalWidth / 25.4)
  var down = height / (physicalHeight / 25.4)
  if (Math.abs(across - down) / Math.max(across, down) > 0.1) return 0
  var ppi = Math.round((across + down) / 2)
  return ppi >= 50 && ppi <= 600 ? ppi : 0
}

function logicalSize(width, height, scale, transform) {
  var s = Number(scale) || 1
  var w = Math.round(Number(width) / s)
  var h = Math.round(Number(height) / s)
  if (Number(transform) % 2 === 1) return { w: h, h: w }
  return { w: w, h: h }
}

function copyRects(rects) {
  var list = []
  for (var i = 0; rects && i < rects.length; i++)
    list.push({ name: rects[i].name, x: rects[i].x, y: rects[i].y, w: rects[i].w, h: rects[i].h })
  return list
}

function overlaps(a, b) {
  return a.x < b.x + b.w && b.x < a.x + a.w && a.y < b.y + b.h && b.y < a.y + a.h
}

function layoutBounds(rects) {
  var bounds = { x: Infinity, y: Infinity, right: -Infinity, bottom: -Infinity }
  for (var i = 0; i < rects.length; i++) {
    bounds.x = Math.min(bounds.x, rects[i].x)
    bounds.y = Math.min(bounds.y, rects[i].y)
    bounds.right = Math.max(bounds.right, rects[i].x + rects[i].w)
    bounds.bottom = Math.max(bounds.bottom, rects[i].y + rects[i].h)
  }
  if (rects.length === 0) bounds = { x: 0, y: 0, right: 0, bottom: 0 }
  bounds.w = bounds.right - bounds.x
  bounds.h = bounds.bottom - bounds.y
  return bounds
}

function normalizeLayout(rects) {
  var bounds = layoutBounds(rects)
  return rects.map(function(rect) {
    return { name: rect.name, x: rect.x - bounds.x, y: rect.y - bounds.y, w: rect.w, h: rect.h }
  })
}

function alignAlong(pos, size, start, length, snap) {
  var aligned = Math.round(Math.max(start - size + 1, Math.min(start + length - 1, pos)))
  var targets = [start, start + (length - size) / 2, start + length - size]
  var best = aligned
  var bestDistance = snap
  for (var i = 0; i < targets.length; i++) {
    var distance = Math.abs(aligned - targets[i])
    if (distance <= bestDistance) {
      best = Math.round(targets[i])
      bestDistance = distance
    }
  }
  return best
}

function dropDisplay(rects, name, x, y, snap) {
  var all = copyRects(rects)
  var moving = null
  var others = []
  for (var i = 0; i < all.length; i++) {
    if (all[i].name === name) moving = all[i]
    else others.push(all[i])
  }
  if (!moving) return null
  if (others.length === 0) return normalizeLayout(all)

  var best = null
  var bestDistance = Infinity
  for (var j = 0; j < others.length; j++) {
    var other = others[j]
    var alongY = alignAlong(y, moving.h, other.y, other.h, snap)
    var alongX = alignAlong(x, moving.w, other.x, other.w, snap)
    var candidates = [
      { x: other.x - moving.w, y: alongY },
      { x: other.x + other.w, y: alongY },
      { x: alongX, y: other.y - moving.h },
      { x: alongX, y: other.y + other.h }
    ]
    for (var c = 0; c < candidates.length; c++) {
      var placed = { name: name, x: candidates[c].x, y: candidates[c].y, w: moving.w, h: moving.h }
      var clash = false
      for (var k = 0; k < others.length; k++) if (overlaps(placed, others[k])) clash = true
      if (clash) continue
      var distance = Math.hypot(placed.x - x, placed.y - y)
      if (distance < bestDistance) {
        best = placed
        bestDistance = distance
      }
    }
  }
  if (!best) return null
  return normalizeLayout(all.map(function(rect) { return rect.name === name ? best : rect }))
}

function sameLayout(a, b) {
  if (!a || !b || a.length !== b.length) return false
  for (var i = 0; i < a.length; i++) {
    var match = null
    for (var j = 0; j < b.length; j++) if (b[j].name === a[i].name) match = b[j]
    if (!match || match.x !== a[i].x || match.y !== a[i].y) return false
  }
  return true
}

function hasOverlap(rects) {
  for (var i = 0; i < rects.length; i++)
    for (var j = i + 1; j < rects.length; j++)
      if (overlaps(rects[i], rects[j])) return true
  return false
}

function settleLayout(rects, changed) {
  var list = copyRects(rects)
  if (!hasOverlap(list)) return normalizeLayout(list)
  for (var i = 0; changed && i < changed.length; i++) {
    for (var j = 0; j < list.length; j++) {
      if (list[j].name !== changed[i]) continue
      var dropped = dropDisplay(list, changed[i], list[j].x, list[j].y, 0)
      if (dropped) list = dropped
    }
  }
  return normalizeLayout(list)
}

function modeString(w, h, rate) {
  var r = Math.round(Number(rate) * 100) / 100
  return Number(w) + "x" + Number(h) + (r > 0 ? "@" + r : "")
}

function canPowerOff(displays, name, turnedOff) {
  var target = null
  var others = 0
  for (var i = 0; i < (displays || []).length; i++) {
    var d = displays[i]
    if (d.name === name) target = d
    else if (d.enabled && d.awake !== false && !(turnedOff && turnedOff[d.name])) others++
  }
  return !!target && target.enabled && !(turnedOff && turnedOff[name]) && others > 0
}

function monitorExpr(rule) {
  if (!rule || !safeName(rule.name)) return ""
  var parts = ["output = \"" + rule.name + "\""]
  if (rule.mode !== undefined) {
    if (!/^\d{2,5}x\d{2,5}(@\d{1,3}(\.\d{1,2})?)?$/.test(rule.mode)) return ""
    parts.push("mode = \"" + rule.mode + "\"")
  }
  if (rule.position !== undefined) {
    if (!/^(auto|-?\d{1,6}x-?\d{1,6})$/.test(rule.position)) return ""
    parts.push("position = \"" + rule.position + "\"")
  }
  if (rule.scale !== undefined) {
    if (!/^\d{1,2}(\.\d{1,4})?$/.test(String(rule.scale))) return ""
    parts.push("scale = " + rule.scale)
  }
  if (rule.transform !== undefined) {
    if (!/^[0-7]$/.test(String(rule.transform))) return ""
    parts.push("transform = " + rule.transform)
  }
  if (rule.disabled !== undefined) parts.push("disabled = " + (rule.disabled ? "true" : "false"))
  return "hl.monitor({ " + parts.join(", ") + " })"
}

function nearestTextStop(px) {
  return Math.max(0, nearestIndex(TEXT_SIZE_STOPS, px))
}

function pendingOff(displays, turnedOff) {
  var pending = {}
  for (var name in turnedOff || {}) {
    if (!turnedOff[name]) continue
    if (!(displays || []).length) {
      pending[name] = true
      continue
    }
    for (var i = 0; i < displays.length; i++) {
      if (displays[i].name === name && displays[i].enabled) pending[name] = true
    }
  }
  return pending
}

if (typeof module !== "undefined") {
  module.exports = {
    SCALE_PRESETS: SCALE_PRESETS,
    TEXT_SIZE_STOPS: TEXT_SIZE_STOPS,
    safeName: safeName,
    clampBrightness: clampBrightness,
    parseBrightness: parseBrightness,
    normalizeScale: normalizeScale,
    cleanScale: cleanScale,
    availableScales: availableScales,
    matchingScaleIndex: matchingScaleIndex,
    parseModes: parseModes,
    parseDisplays: parseDisplays,
    resolutionLabel: resolutionLabel,
    resolutionOptions: resolutionOptions,
    refreshOptions: refreshOptions,
    bestRateFor: bestRateFor,
    nearestIndex: nearestIndex,
    displayTitle: displayTitle,
    pixelDensity: pixelDensity,
    logicalSize: logicalSize,
    dropDisplay: dropDisplay,
    normalizeLayout: normalizeLayout,
    sameLayout: sameLayout,
    settleLayout: settleLayout,
    canPowerOff: canPowerOff,
    pendingOff: pendingOff,
    hasOverlap: hasOverlap,
    modeString: modeString,
    monitorExpr: monitorExpr,
    nearestTextStop: nearestTextStop
  }
}
