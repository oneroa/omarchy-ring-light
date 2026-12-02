.pragma library

var MODES = ["frame", "top", "sides", "spots"]

var MIN_KELVIN = 2500
var MAX_KELVIN = 7500
var MIN_INTENSITY = 0.1
var MAX_INTENSITY = 1.0
var MIN_THICKNESS = 40
var MAX_THICKNESS = 500
var MIN_SPOTS = 1
var MAX_SPOTS = 4
var MAX_SCREEN_NAME_LEN = 64

var PRESETS = {
  warm: 2800,
  neutral: 4500,
  cool: 6500
}

var DEFAULTS = {
  enabled: false,
  mode: "frame",
  kelvin: 4500,
  intensity: 0.85,
  thickness: 220,
  targetScreen: "focused",
  spotCount: 2
}

function clamp(value, min, max) {
  var n = Number(value)
  if (!isFinite(n)) return min
  if (n < min) return min
  if (n > max) return max
  return n
}

function sanitizeText(value, maxLen) {
  var limit = maxLen && maxLen > 0 ? maxLen : 120
  var s = value === undefined || value === null ? "" : String(value)
  s = s.replace(/[\r\n\t]+/g, " ").replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").trim()
  if (s.length > limit) s = s.slice(0, limit)
  return s
}

function sanitizeScreenTarget(value) {
  if (value === undefined || value === null) return DEFAULTS.targetScreen
  var raw = String(value).replace(/[\r\n\t\x00-\x1f]/g, "").trim()
  if (!raw) return DEFAULTS.targetScreen
  if (raw === "all" || raw === "focused") return raw
  return raw.slice(0, MAX_SCREEN_NAME_LEN)
}

function sanitizeMode(value) {
  var s = String(value || "").toLowerCase().trim()
  return MODES.indexOf(s) !== -1 ? s : DEFAULTS.mode
}

function sanitizeSpotCount(value) {
  return Math.round(clamp(value !== undefined ? value : DEFAULTS.spotCount, MIN_SPOTS, MAX_SPOTS))
}

function spotIdsForCount(count) {
  var n = sanitizeSpotCount(count)
  var ids = []
  for (var i = 1; i <= n; i++) ids.push(i)
  return ids
}

function sanitizeState(raw) {
  var src = (raw && typeof raw === "object") ? raw : {}
  var count = src.spotCount !== undefined
    ? src.spotCount
    : (Array.isArray(src.spots) ? src.spots.length : DEFAULTS.spotCount)
  return {
    enabled: !!src.enabled,
    mode: sanitizeMode(src.mode),
    kelvin: Math.round(clamp(src.kelvin !== undefined ? src.kelvin : DEFAULTS.kelvin, MIN_KELVIN, MAX_KELVIN)),
    intensity: Math.round(clamp(src.intensity !== undefined ? src.intensity : DEFAULTS.intensity, MIN_INTENSITY, MAX_INTENSITY) * 100) / 100,
    thickness: Math.round(clamp(src.thickness !== undefined ? src.thickness : DEFAULTS.thickness, MIN_THICKNESS, MAX_THICKNESS)),
    targetScreen: sanitizeScreenTarget(src.targetScreen),
    spotCount: sanitizeSpotCount(count)
  }
}

function toHexByte(n) {
  var v = Math.round(clamp(n, 0, 255))
  var h = v.toString(16)
  return h.length < 2 ? "0" + h : h
}

// Tanner Helland blackbody color temperature approximation (2500K..7500K).
function kelvinToRgb(kelvin) {
  var k = clamp(kelvin, MIN_KELVIN, MAX_KELVIN) / 100.0
  var r, g, b

  if (k <= 66) {
    r = 255
    g = 99.4708025861 * Math.log(k) - 161.1195681661
    if (k <= 19) {
      b = 0
    } else {
      b = 138.5177312231 * Math.log(k - 10) - 305.0447927307
    }
  } else {
    r = 329.698727446 * Math.pow(k - 60, -0.1332047592)
    g = 288.1221695283 * Math.pow(k - 60, -0.0755148492)
    b = 255
  }

  r = Math.round(clamp(r, 0, 255))
  g = Math.round(clamp(g, 0, 255))
  b = Math.round(clamp(b, 0, 255))

  return {
    r: r,
    g: g,
    b: b,
    hex: "#" + toHexByte(r) + toHexByte(g) + toHexByte(b)
  }
}

function presetForKelvin(kelvin) {
  var k = clamp(kelvin, MIN_KELVIN, MAX_KELVIN)
  if (Math.abs(k - PRESETS.warm) <= 250) return "warm"
  if (Math.abs(k - PRESETS.neutral) <= 250) return "neutral"
  if (Math.abs(k - PRESETS.cool) <= 250) return "cool"
  return ""
}

function screenMatches(screenName, targetScreen, focusedName) {
  var name = String(screenName || "")
  if (!name) return false
  if (targetScreen === "all") return true
  if (targetScreen === "focused") {
    return focusedName ? name === String(focusedName) : true
  }
  return name === String(targetScreen)
}
