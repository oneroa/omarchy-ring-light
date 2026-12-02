import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons
import "RingLightModel.js" as Model

Item {
  id: root

  property var shell: null

  property bool enabled: Model.DEFAULTS.enabled
  property string mode: Model.DEFAULTS.mode
  property int kelvin: Model.DEFAULTS.kelvin
  property real intensity: Model.DEFAULTS.intensity
  property int thickness: Model.DEFAULTS.thickness
  property string targetScreen: Model.DEFAULTS.targetScreen
  property int spotCount: Model.DEFAULTS.spotCount
  property var spotIds: Model.spotIdsForCount(Model.DEFAULTS.spotCount)
  property int _nextSpotId: Model.DEFAULTS.spotCount + 1

  readonly property var rgb: Model.kelvinToRgb(kelvin)
  readonly property color lightColor: rgb.hex
  readonly property string activePreset: Model.presetForKelvin(kelvin)
  readonly property string focusedScreenName: Hyprland.focusedMonitor ? String(Hyprland.focusedMonitor.name || "") : ""

  readonly property string statePath: {
    var base = Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")
    return base + "/omarchy/ringlight.json"
  }

  property bool _hydrated: false

  function scheduleSave() {
    if (!_hydrated) return
    saveTimer.restart()
  }

  function snapshot() {
    return {
      mode: root.mode,
      kelvin: root.kelvin,
      intensity: root.intensity,
      thickness: root.thickness,
      targetScreen: root.targetScreen,
      spotCount: root.spotCount
    }
  }

  function toggle() {
    enabled = !enabled
    return enabled ? "on" : "off"
  }

  function setEnabled(value) {
    enabled = !!value
    return enabled ? "on" : "off"
  }

  function setMode(nextMode) {
    var clean = Model.sanitizeMode(nextMode)
    if (mode !== clean) {
      mode = clean
      scheduleSave()
    }
    return mode
  }

  function setKelvin(nextKelvin) {
    var clean = Math.round(Model.clamp(nextKelvin, Model.MIN_KELVIN, Model.MAX_KELVIN))
    if (kelvin !== clean) {
      kelvin = clean
      scheduleSave()
    }
    return String(kelvin)
  }

  function setPreset(preset) {
    var key = String(preset || "").toLowerCase().trim()
    if (Model.PRESETS[key] !== undefined) return setKelvin(Model.PRESETS[key])
    return String(kelvin)
  }

  function setIntensity(nextIntensity) {
    var clean = Math.round(Model.clamp(nextIntensity, Model.MIN_INTENSITY, Model.MAX_INTENSITY) * 100) / 100
    if (intensity !== clean) {
      intensity = clean
      scheduleSave()
    }
    return String(intensity)
  }

  function setThickness(nextThickness) {
    var clean = Math.round(Model.clamp(nextThickness, Model.MIN_THICKNESS, Model.MAX_THICKNESS))
    if (thickness !== clean) {
      thickness = clean
      scheduleSave()
    }
    return String(thickness)
  }

  function setTargetScreen(nextScreen) {
    var clean = Model.sanitizeScreenTarget(nextScreen)
    if (targetScreen !== clean) {
      targetScreen = clean
      scheduleSave()
    }
    return targetScreen
  }

  function addSpot() {
    if (spotIds.length >= Model.MAX_SPOTS) return String(spotIds.length)
    var next = spotIds.slice()
    next.push(_nextSpotId)
    _nextSpotId += 1
    spotIds = next
    spotCount = next.length
    scheduleSave()
    return String(spotCount)
  }

  function removeSpot() {
    if (spotIds.length <= Model.MIN_SPOTS) return String(spotIds.length)
    var next = spotIds.slice(0, spotIds.length - 1)
    spotIds = next
    spotCount = next.length
    scheduleSave()
    return String(spotCount)
  }

  function onSpotClosedByUser(closedId) {
    if (!enabled || mode !== "spots") return
    var next = []
    for (var i = 0; i < spotIds.length; i++) {
      if (spotIds[i] !== closedId) next.push(spotIds[i])
    }
    if (next.length === spotIds.length) return
    if (next.length === 0) {
      enabled = false
      spotIds = [_nextSpotId]
      _nextSpotId += 1
      spotCount = 1
    } else {
      spotIds = next
      spotCount = next.length
    }
    scheduleSave()
  }

  Timer {
    id: saveTimer
    interval: 250
    repeat: false
    onTriggered: stateFile.setText(JSON.stringify(root.snapshot(), null, 2) + "\n")
  }

  FileView {
    id: stateFile
    path: root.statePath
    watchChanges: false
    atomicWrites: true
    printErrors: false
    onLoaded: {
      var parsed = {}
      try { parsed = JSON.parse(text()) } catch (e) { parsed = {} }
      var clean = Model.sanitizeState(parsed)
      root.mode = clean.mode
      root.kelvin = clean.kelvin
      root.intensity = clean.intensity
      root.thickness = clean.thickness
      root.targetScreen = clean.targetScreen
      root.spotCount = clean.spotCount
      root.spotIds = Model.spotIdsForCount(clean.spotCount)
      root._nextSpotId = clean.spotCount + 1
      root._hydrated = true
    }
    onLoadFailed: {
      root._hydrated = true
    }
  }

  ShellIpc {
    target: "neroa.ringlight"

    function toggle(): string { return root.toggle() }
    function on(): string { return root.setEnabled(true) }
    function off(): string { return root.setEnabled(false) }
    function state(): string {
      var snap = root.snapshot()
      snap.enabled = root.enabled
      snap.color = root.rgb.hex
      return JSON.stringify(snap)
    }
    function setMode(mode: string): string { return root.setMode(mode) }
    function setKelvin(kelvin: string): string { return root.setKelvin(Number(kelvin)) }
    function setPreset(preset: string): string { return root.setPreset(preset) }
    function setIntensity(intensity: string): string { return root.setIntensity(Number(intensity)) }
    function setThickness(thickness: string): string { return root.setThickness(Number(thickness)) }
    function setScreen(screen: string): string { return root.setTargetScreen(screen) }
    function addSpot(): string { return root.addSpot() }
    function removeSpot(): string { return root.removeSpot() }
  }

  // Click-through edge lighting overlays for "frame", "top", and "sides" modes.
  Variants {
    model: Quickshell.screens

    PanelWindow {
      id: overlayWin
      required property var modelData

      readonly property bool activeForScreen: root.enabled
        && root.mode !== "spots"
        && Model.screenMatches(modelData ? modelData.name : "", root.targetScreen, root.focusedScreenName)

      screen: modelData
      visible: activeForScreen || lightLayer.opacity > 0.001
      anchors {
        top: true
        left: true
        bottom: true
        right: true
      }
      color: "transparent"
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
      WlrLayershell.namespace: "omarchy-ringlight"

      // Visual-only surface: empty input mask keeps clicks, scrolls, and hover
      // passing straight through to every window underneath.
      mask: Region {}

      Item {
        id: lightLayer
        anchors.fill: parent
        opacity: overlayWin.activeForScreen ? root.intensity : 0

        Behavior on opacity {
          NumberAnimation {
            duration: Style.duration(overlayWin.activeForScreen ? 180 : 120)
            easing.type: Easing.OutCubic
          }
        }

        Canvas {
          id: canvas
          anchors.fill: parent
          renderStrategy: Canvas.Cooperative

          readonly property string paintKey: [
            root.mode,
            root.rgb.hex,
            root.thickness,
            Math.round(width),
            Math.round(height)
          ].join("|")

          onPaintKeyChanged: if (overlayWin.visible) requestPaint()
          onVisibleChanged: if (visible) requestPaint()

          onPaint: {
            var ctx = getContext("2d")
            var w = width
            var h = height
            if (w <= 0 || h <= 0) return

            ctx.clearRect(0, 0, w, h)
            if (root.mode === "spots") return

            var c = root.rgb
            var rgba = function(a) {
              return "rgba(" + c.r + "," + c.g + "," + c.b + "," + a.toFixed(4) + ")"
            }

            // Robust studio gradient: holds strong core illumination for the
            // outer half of the band before feathering smoothly to transparent.
            var addRobustStops = function(grad) {
              grad.addColorStop(0.0, rgba(1.0))
              grad.addColorStop(0.46, rgba(0.95))
              grad.addColorStop(0.76, rgba(0.42))
              grad.addColorStop(1.0, rgba(0.0))
            }

            var maxEdge = Math.floor(Math.min(w, h) * 0.45)

            if (root.mode === "top") {
              var reach = Math.min(Math.floor(h * 0.65), Math.round(root.thickness * 1.85))
              var topOnlyGrad = ctx.createLinearGradient(0, 0, 0, reach)
              addRobustStops(topOnlyGrad)
              ctx.fillStyle = topOnlyGrad
              ctx.fillRect(0, 0, w, reach)
              return
            }

            if (root.mode === "sides") {
              var sideReach = Math.min(Math.floor(w * 0.45), Math.round(root.thickness * 1.5))

              var leftSideGrad = ctx.createLinearGradient(0, 0, sideReach, 0)
              addRobustStops(leftSideGrad)
              ctx.fillStyle = leftSideGrad
              ctx.fillRect(0, 0, sideReach, h)

              var rightSideGrad = ctx.createLinearGradient(w, 0, w - sideReach, 0)
              addRobustStops(rightSideGrad)
              ctx.fillStyle = rightSideGrad
              ctx.fillRect(w - sideReach, 0, sideReach, h)
              return
            }

            // Default: "frame" — 4 axis-aligned edge strips + 4 radial corner
            // quadrants. Axis-aligned fillRects avoid diagonal anti-aliasing
            // seams, and matching reversed radial stops create smooth rounded
            // inner corners with a 100% clear center.
            var edge = Math.min(maxEdge, Math.round(root.thickness * 1.35))
            var innerW = Math.max(0, w - 2 * edge)
            var innerH = Math.max(0, h - 2 * edge)

            var addRadialCornerStops = function(grad) {
              grad.addColorStop(0.0, rgba(0.0))
              grad.addColorStop(0.24, rgba(0.42))
              grad.addColorStop(0.54, rgba(0.95))
              grad.addColorStop(1.0, rgba(1.0))
            }

            // Edge strips (between corners)
            if (innerW > 0) {
              var topGrad = ctx.createLinearGradient(0, 0, 0, edge)
              addRobustStops(topGrad)
              ctx.fillStyle = topGrad
              ctx.fillRect(edge, 0, innerW, edge)

              var bottomGrad = ctx.createLinearGradient(0, h, 0, h - edge)
              addRobustStops(bottomGrad)
              ctx.fillStyle = bottomGrad
              ctx.fillRect(edge, h - edge, innerW, edge)
            }

            if (innerH > 0) {
              var leftGrad = ctx.createLinearGradient(0, 0, edge, 0)
              addRobustStops(leftGrad)
              ctx.fillStyle = leftGrad
              ctx.fillRect(0, edge, edge, innerH)

              var rightGrad = ctx.createLinearGradient(w, 0, w - edge, 0)
              addRobustStops(rightGrad)
              ctx.fillStyle = rightGrad
              ctx.fillRect(w - edge, edge, edge, innerH)
            }

            // 4 corner quadrants with radial gradients centered on inner corners
            var corners = [
              { x: 0,        y: 0,        cx: edge,     cy: edge },
              { x: w - edge, y: 0,        cx: w - edge, cy: edge },
              { x: 0,        y: h - edge, cx: edge,     cy: h - edge },
              { x: w - edge, y: h - edge, cx: w - edge, cy: h - edge }
            ]
            for (var i = 0; i < corners.length; i++) {
              var corner = corners[i]
              var radGrad = ctx.createRadialGradient(corner.cx, corner.cy, 0, corner.cx, corner.cy, edge)
              addRadialCornerStops(radGrad)
              ctx.fillStyle = radGrad
              ctx.fillRect(corner.x, corner.y, edge, edge)
            }
          }
        }
      }
    }
  }

  // Native floating Omarchy windows for "spots" mode: solid blank light
  // squares that can be dragged and resized natively by Hyprland while all
  // share the plugin's color temperature and intensity in real time.
  Variants {
    model: root.spotIds

    FloatingWindow {
      id: spotWin
      required property int modelData
      property bool _openedOnce: false

      visible: root.enabled && root.mode === "spots"
      title: "Ring Light Spot " + modelData
      color: "transparent"
      implicitWidth: root.thickness
      implicitHeight: root.thickness
      minimumSize: Qt.size(80, 80)

      onVisibleChanged: {
        if (visible) {
          _openedOnce = true
        } else if (_openedOnce && root.enabled && root.mode === "spots") {
          _openedOnce = false
          Qt.callLater(function() { root.onSpotClosedByUser(spotWin.modelData) })
        }
      }

      Rectangle {
        anchors.fill: parent
        color: root.lightColor
        opacity: root.intensity
        radius: Style.cornerRadius

        Behavior on color {
          ColorAnimation { duration: Style.duration(120) }
        }
        Behavior on opacity {
          NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic }
        }
      }

      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.SizeAllCursor
        onPressed: spotWin.startSystemMove()
      }
    }
  }
}
