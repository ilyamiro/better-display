const test = require("node:test")
const assert = require("node:assert/strict")
const Model = require("../display/Model.js")

const vmModes = ["950x1027@75.00Hz", "5120x2160@50.00Hz", "3840x2160@60.00Hz", "3840x2160@59.94Hz",
  "1920x1440@60.00Hz", "2560x1080@50.00Hz", "1920x1200@59.88Hz", "1920x1080@60.00Hz", "1920x1080@50.00Hz",
  "1280x1024@60.02Hz", "1024x768@60.00Hz", "640x480@60.00Hz"]

test("parseDisplays keeps only plain connector names", () => {
  const raw = JSON.stringify([
    { name: "eDP-1", width: 2880, height: 1800, scale: 2, availableModes: ["2880x1800@120.00Hz"] },
    { name: "DP-1\"}) os.execute(\"x\") --", width: 1920, height: 1080 },
    { name: "<img src=x>", width: 1920, height: 1080 },
    { name: "HDMI-A-1", disabled: true, width: 1920, height: 1080 }
  ])
  const displays = Model.parseDisplays(raw)
  assert.deepEqual(displays.map(d => d.name), ["eDP-1", "HDMI-A-1"])
  assert.equal(displays[0].builtIn, true)
  assert.equal(displays[1].enabled, false)
  assert.deepEqual(displays[0].modes, [{ w: 2880, h: 1800, rate: 120 }])
})

test("parseDisplays survives garbage", () => {
  assert.deepEqual(Model.parseDisplays("not json"), [])
  assert.deepEqual(Model.parseDisplays("{\"a\":1}"), [])
  assert.deepEqual(Model.parseDisplays(""), [])
})

test("monitorExpr refuses anything but plain values", () => {
  assert.equal(Model.monitorExpr({ name: "DP-1", mode: "1920x1080@60", position: "0x0", scale: "1", transform: 1 }),
    "hl.monitor({ output = \"DP-1\", mode = \"1920x1080@60\", position = \"0x0\", scale = 1, transform = 1 })")
  assert.equal(Model.monitorExpr({ name: "DP-1\" })", disabled: true }), "")
  assert.equal(Model.monitorExpr({ name: "DP-1", mode: "1920x1080\"" }), "")
  assert.equal(Model.monitorExpr({ name: "DP-1", scale: "1); os.exit(" }), "")
  assert.equal(Model.monitorExpr({ name: "DP-1", position: "auto; x" }), "")
  assert.equal(Model.monitorExpr({ name: "DP-1", transform: 9 }), "")
  assert.equal(Model.monitorExpr({ name: "DP-1", disabled: true }), "hl.monitor({ output = \"DP-1\", disabled = true })")
})

test("resolutionOptions prefers the native shape and keeps the current one", () => {
  const modes = Model.parseDisplays(JSON.stringify([{ name: "Virtual-1", availableModes: vmModes }]))[0].modes
  const options = Model.resolutionOptions(modes, 950, 1027)
  assert.ok(options.length <= 8)
  assert.equal(options[0].key, "5120x2160")
  assert.ok(options.some(o => o.key === "950x1027"))
  assert.ok(options.some(o => o.key === "3840x2160"))
  assert.ok(!options.some(o => o.key === "640x480"))
})

test("refreshOptions merges 59.94 into 60 and keeps the exact rate", () => {
  const modes = Model.parseDisplays(JSON.stringify([{ name: "V", availableModes: vmModes }]))[0].modes
  assert.deepEqual(Model.refreshOptions(modes, 3840, 2160), [{ whole: 60, rate: 60 }])
  assert.deepEqual(Model.refreshOptions(modes, 1920, 1080), [{ whole: 50, rate: 50 }, { whole: 60, rate: 60 }])
  assert.equal(Model.bestRateFor(modes, 1920, 1080, 75), 60)
})

test("labels", () => {
  assert.equal(Model.resolutionLabel(3840, 2160), "4K")
  assert.equal(Model.resolutionLabel(1920, 1080), "FHD")
  assert.equal(Model.resolutionLabel(950, 1027), "1027p")
})

test("scales round to clean values", () => {
  assert.equal(Model.cleanScale(1.6, 1920, 1080), "1.6")
  assert.deepEqual(Model.availableScales(1920, 1080), ["1", "1.25", "1.6", "2", "3", "4"])
  assert.equal(Model.matchingScaleIndex(["1", "1.25", "1.6", "2"], 2, 1920, 1080), 3)
})

test("brightness parsing", () => {
  assert.equal(Model.parseBrightness("42\n"), 42)
  assert.equal(Model.parseBrightness("100%"), 100)
  assert.equal(Model.parseBrightness(""), -1)
  assert.equal(Model.parseBrightness("unavailable"), -1)
  assert.equal(Model.parseBrightness("250"), -1)
})

test("dropDisplay snaps beside the other display without overlap", () => {
  const rects = [{ name: "A", x: 0, y: 0, w: 1920, h: 1080 }, { name: "B", x: 1920, y: 0, w: 1280, h: 720 }]
  const left = Model.dropDisplay(rects, "B", -1300, 10, 40)
  assert.deepEqual(left.find(r => r.name === "B"), { name: "B", x: 0, y: 0, w: 1280, h: 720 })
  assert.deepEqual(left.find(r => r.name === "A"), { name: "A", x: 1280, y: 0, w: 1920, h: 1080 })
  assert.equal(Model.hasOverlap(left), false)
})

test("settleLayout pushes a grown display out of its neighbour", () => {
  const rects = [{ name: "A", x: 0, y: 0, w: 2560, h: 1440 }, { name: "B", x: 1920, y: 0, w: 1920, h: 1080 }]
  const settled = Model.settleLayout(rects, ["A"])
  assert.equal(Model.hasOverlap(settled), false)
})

test("logical size follows scale and quarter turns", () => {
  assert.deepEqual(Model.logicalSize(3840, 2160, 2, 0), { w: 1920, h: 1080 })
  assert.deepEqual(Model.logicalSize(1920, 1080, 1, 1), { w: 1080, h: 1920 })
})

test("resolutionOptions fills spare slots with well-known sizes", () => {
  const raw = ["950x1027@75.00Hz", "5120x2160@50.00Hz", "4096x2160@50.00Hz", "3840x2160@60.00Hz", "1920x1440@60.00Hz", "2560x1080@50.00Hz", "1856x1392@59.99Hz", "1792x1344@60.00Hz", "2048x1152@60.00Hz", "1920x1200@59.88Hz", "1920x1080@60.00Hz", "1280x1024@60.02Hz"]
  const keys = Model.resolutionOptions(Model.parseModes(raw), 950, 1027).map(o => o.key)
  assert.equal(keys.length, 8)
  assert.ok(keys.includes("950x1027"))
  assert.ok(!keys.includes("1856x1392"))
  assert.ok(!keys.includes("1792x1344"))
})

test("canPowerOff keeps one display on across queued turn-offs", () => {
  const live = [{ name: "eDP-1", enabled: true }, { name: "HDMI-A-1", enabled: true }, { name: "DP-1", enabled: false }]
  assert.equal(Model.canPowerOff(live, "eDP-1", {}), true)
  assert.equal(Model.canPowerOff(live, "HDMI-A-1", { "eDP-1": true }), false)
  assert.equal(Model.canPowerOff(live, "eDP-1", { "eDP-1": true }), false)
  assert.equal(Model.canPowerOff(live, "DP-1", {}), false)
  assert.equal(Model.canPowerOff(live, "missing", {}), false)
  assert.equal(Model.canPowerOff([], "eDP-1", {}), false)
  assert.equal(Model.canPowerOff([{ name: "eDP-1", enabled: true }], "eDP-1", {}), false)
  assert.equal(Model.canPowerOff([{ name: "eDP-1", enabled: true }, { name: "HDMI-A-1", enabled: true, awake: false }], "eDP-1", {}), false)
  assert.equal(Model.parseDisplays('[{"name":"eDP-1","dpmsStatus":false}]')[0].awake, false)
})

test("pendingOff keeps turn-offs until Hyprland reports them", () => {
  const live = [{ name: "eDP-1", enabled: true }, { name: "HDMI-A-1", enabled: false }]
  assert.deepEqual(Model.pendingOff(live, { "eDP-1": true, "HDMI-A-1": true, "DP-1": true }), { "eDP-1": true })
  assert.deepEqual(Model.pendingOff([], { "eDP-1": true }), { "eDP-1": true })
  assert.deepEqual(Model.pendingOff(live, {}), {})
  assert.equal(Model.canPowerOff(live.concat([{ name: "DP-1", enabled: true }]), "DP-1", Model.pendingOff(live, { "eDP-1": true })), false)
})
