import assert from "node:assert/strict"
import fs from "node:fs"
import path from "node:path"
import vm from "node:vm"
import { fileURLToPath } from "node:url"

const __dirname = path.dirname(fileURLToPath(import.meta.url))
const modelPath = path.join(__dirname, "..", "RingLightModel.js")

// Strip Qt's `.pragma library` directive so the exact QML JS module runs in Node.
const source = fs.readFileSync(modelPath, "utf8").replace(/^\s*\.pragma\s+library\s*\n/, "")
const ctx = vm.createContext({})
vm.runInContext(source, ctx)

// 1. Kelvin to RGB bounds and warmth ordering
const warm = ctx.kelvinToRgb(2800)
const neutral = ctx.kelvinToRgb(4500)
const cool = ctx.kelvinToRgb(6500)

assert.match(warm.hex, /^#[0-9a-f]{6}$/)
assert.match(neutral.hex, /^#[0-9a-f]{6}$/)
assert.match(cool.hex, /^#[0-9a-f]{6}$/)
assert.ok(warm.r >= warm.b, "warm light should have more red than blue")
assert.ok(cool.b >= warm.b, "cool light should have more blue than warm light")
assert.deepEqual(ctx.kelvinToRgb(100), ctx.kelvinToRgb(ctx.MIN_KELVIN))
assert.deepEqual(ctx.kelvinToRgb(99999), ctx.kelvinToRgb(ctx.MAX_KELVIN))

// 2. State sanitization & clamping
const badState = ctx.sanitizeState({
  enabled: "yes",
  mode: "INVALID_MODE",
  kelvin: -5000,
  intensity: 99,
  thickness: 5,
  targetScreen: "DP-1\n<script>alert(1)</script>",
  spotCount: 99
})

assert.equal(badState.enabled, true)
assert.equal(badState.mode, "frame")
assert.equal(badState.kelvin, ctx.MIN_KELVIN)
assert.equal(badState.intensity, ctx.MAX_INTENSITY)
assert.equal(badState.thickness, ctx.MIN_THICKNESS)
assert.equal(badState.spotCount, ctx.MAX_SPOTS)
assert.ok(!badState.targetScreen.includes("\n"), "control chars must be stripped")
assert.ok(badState.targetScreen.length <= ctx.MAX_SCREEN_NAME_LEN)

// 3. Markup neutralization regression test (required by Omarchy Plugin UI Safety)
const trackerPayload = '<img src="https://example.invalid/tracker"> <b>Ring</b> & "Light"'
const safeTooltip = ctx.sanitizeText(trackerPayload, 120)
assert.ok(!safeTooltip.includes("<"), "raw '<' must be neutralized")
assert.ok(!safeTooltip.includes(">"), "raw '>' must be neutralized")
assert.ok(safeTooltip.includes("&lt;img"), "markup tag must be escaped")
assert.ok(safeTooltip.includes("&amp;"), "ampersand must be escaped")

const longPayload = "A".repeat(500)
assert.equal(ctx.sanitizeText(longPayload, 64).length, 64)

// 4. Screen matching
assert.equal(ctx.screenMatches("DP-1", "all", "HDMI-A-1"), true)
assert.equal(ctx.screenMatches("DP-1", "focused", "DP-1"), true)
assert.equal(ctx.screenMatches("DP-1", "focused", "HDMI-A-1"), false)
assert.equal(ctx.screenMatches("DP-1", "DP-1", "HDMI-A-1"), true)
assert.equal(ctx.screenMatches("DP-1", "HDMI-A-1", "DP-1"), false)

// 5. Floating spot window count & IDs
assert.equal(ctx.MAX_THICKNESS, 500)
assert.deepEqual(Array.from(ctx.spotIdsForCount(0)), [1])
assert.deepEqual(Array.from(ctx.spotIdsForCount(2)), [1, 2])
assert.deepEqual(Array.from(ctx.spotIdsForCount(10)), [1, 2, 3, 4])

console.log("All RingLightModel tests passed!")
