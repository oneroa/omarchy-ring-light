import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "RingLightModel.js" as Model

Panel {
  id: root

  moduleName: "neroa.ringlight"
  manageIpc: false

  property string fixedEdge: "center"
  readonly property bool vertical: bar ? bar.vertical : false
  readonly property int barSize: bar ? bar.barSize : (vertical ? Style.bar.sizeVertical : Style.bar.sizeHorizontal)

  property bool lightEnabled: false
  property string currentMode: Model.DEFAULTS.mode
  property int currentKelvin: Model.DEFAULTS.kelvin
  property real currentIntensity: Model.DEFAULTS.intensity
  property int currentThickness: Model.DEFAULTS.thickness
  property string currentScreen: Model.DEFAULTS.targetScreen
  property color currentColor: Model.kelvinToRgb(currentKelvin).hex
  property int currentSpotCount: 2

  function callIpc(method, arg) {
    var cmd = ["omarchy-shell", "neroa.ringlight", method]
    if (arg !== undefined && arg !== null && String(arg) !== "") cmd.push(String(arg))
    ipcProc.exec({ command: cmd })
  }
  function syncState() { stateProc.exec({ command: ["omarchy-shell", "neroa.ringlight", "state"] }) }
  Process { id: ipcProc; onExited: root.syncState() }
  Process {
    id: stateProc
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          var st = JSON.parse(text.trim())
          if (st.enabled !== undefined) root.lightEnabled = !!st.enabled
          if (st.mode) root.currentMode = st.mode
          if (st.kelvin) root.currentKelvin = Number(st.kelvin)
          if (st.intensity !== undefined) root.currentIntensity = Number(st.intensity)
          if (st.thickness !== undefined) root.currentThickness = Number(st.thickness)
          if (st.targetScreen) root.currentScreen = st.targetScreen
          if (st.spotCount) root.currentSpotCount = Number(st.spotCount)
          root.currentColor = st.color ? st.color : Model.kelvinToRgb(root.currentKelvin).hex
        } catch (e) {}
      }
    }
  }
  Component.onCompleted: syncState()
  onOpenedChanged: if (opened) syncState()

  Commons.Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  readonly property string safeTooltip: {
    if (!lightEnabled) return Model.sanitizeText(strings.t("tooltip.off"), 120)
    var kText = Commons.I18n.formatNumber(currentKelvin)
    var pctText = Commons.I18n.formatNumber(Math.round(currentIntensity * 100))
    return Model.sanitizeText(strings.t("tooltip.on").arg(kText).arg(pctText), 120)
  }

  implicitWidth: root.vertical ? root.barSize : button.implicitWidth
  implicitHeight: root.vertical ? button.implicitHeight : root.barSize

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.lightEnabled ? "󰌵" : "󰌶"
    active: root.lightEnabled
    useActiveColor: true
    activeColor: root.currentColor
    tooltipText: root.safeTooltip
    onPressed: function(b) {
      if (b === Qt.RightButton) {
        { root.lightEnabled = !root.lightEnabled; root.callIpc("toggle") }
      } else {
        root.toggle()
      }
    }
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: panel.loadedContent
    contentWidth: panel.fittedContentWidth(Style.space(356))
    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight)

    content: Component {
      PanelKeyCatcher {
        id: catcher
        width: panel.contentWidth
        implicitHeight: contentCol.implicitHeight

        onCloseRequested: root.close()

        Column {
          id: contentCol
          width: parent.width
          spacing: Style.spacing.md

          // Header row: title + color preview swatch + master switch
          Row {
            width: parent.width
            spacing: Style.spacing.md

            Rectangle {
              width: Style.space(12)
              height: Style.space(12)
              radius: width / 2
              anchors.verticalCenter: parent.verticalCenter
              color: root.currentColor
              opacity: root.lightEnabled ? 1.0 : 0.35
              border.width: 1
              border.color: Util.alpha(Commons.Color.foreground, 0.35)

              Behavior on opacity {
                NumberAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic }
              }
            }

            Column {
              width: parent.width - Style.space(12) - masterToggle.implicitWidth - Style.spacing.md * 2
              anchors.verticalCenter: parent.verticalCenter
              spacing: Style.space(2)

              Text {
                textFormat: Text.PlainText
                text: strings.t("title")
                color: Commons.Color.foreground
                font.family: Style.font.family
                font.pixelSize: Style.font.heading
                font.bold: true
                elide: Text.ElideRight
                width: parent.width
              }

              Text {
                textFormat: Text.PlainText
                text: root.lightEnabled ? strings.t("status.on") : strings.t("status.off")
                color: Qt.darker(Commons.Color.foreground, 1.4)
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
                elide: Text.ElideRight
                width: parent.width
              }
            }

            ToggleSwitch {
              id: masterToggle
              anchors.verticalCenter: parent.verticalCenter
              checked: root.lightEnabled
              onToggled: { root.lightEnabled = !root.lightEnabled; root.callIpc("toggle") }
            }
          }

          PanelSeparator { width: parent.width }

          // Mode section
          Column {
            width: parent.width
            spacing: Style.spacing.sm

            PanelSectionHeader {
              text: strings.t("section.mode")
            }

            ButtonGroup {
              id: modeGroup
              value: root.currentMode
              options: [
                { value: "frame", label: strings.t("mode.frame") },
                { value: "top", label: strings.t("mode.top") },
                { value: "sides", label: strings.t("mode.sides") },
                { value: "spots", label: strings.t("mode.spots") }
              ]
              onChanged: function(v) {
                { root.currentMode = v; root.callIpc("setMode", v) }
              }
            }
          }

          // Floating spots controls (visible only in "spots" mode)
          Column {
            width: parent.width
            spacing: Style.spacing.sm
            visible: root.currentMode === "spots"

            Row {
              width: parent.width

              PanelSectionHeader {
                text: strings.t("section.spots")
                width: parent.width - spotCountReadout.implicitWidth
              }

              Text {
                id: spotCountReadout
                textFormat: Text.PlainText
                text: Commons.I18n.formatNumber(root.currentSpotCount) + "/" + Commons.I18n.formatNumber(Model.MAX_SPOTS)
                color: Qt.darker(Commons.Color.foreground, 1.3)
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
                anchors.verticalCenter: parent.verticalCenter
              }
            }

            Row {
              width: parent.width
              spacing: Style.spacing.sm

              Button {
                text: strings.t("spots.remove")
                enabled: root.currentSpotCount > Model.MIN_SPOTS
                onClicked: root.callIpc("removeSpot")
              }

              Button {
                text: strings.t("spots.add")
                enabled: root.currentSpotCount < Model.MAX_SPOTS
                onClicked: root.callIpc("addSpot")
              }
            }

            Text {
              textFormat: Text.PlainText
              text: strings.t("spots.hint")
              color: Qt.darker(Commons.Color.foreground, 1.55)
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
              width: parent.width
              elide: Text.ElideRight
            }
          }

          // Color temperature section
          Column {
            width: parent.width
            spacing: Style.spacing.sm

            Row {
              width: parent.width

              PanelSectionHeader {
                text: strings.t("section.temperature")
                width: parent.width - kelvinReadout.implicitWidth
              }

              Text {
                id: kelvinReadout
                textFormat: Text.PlainText
                text: strings.t("value.kelvin").arg(Commons.I18n.formatNumber(root.currentKelvin))
                color: Qt.darker(Commons.Color.foreground, 1.3)
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
                anchors.verticalCenter: parent.verticalCenter
              }
            }

            ButtonGroup {
              id: presetGroup
              value: Model.presetForKelvin(root.currentKelvin)
              options: [
                { value: "warm", label: strings.t("preset.warm") },
                { value: "neutral", label: strings.t("preset.neutral") },
                { value: "cool", label: strings.t("preset.cool") }
              ]
              onChanged: function(v) {
                { if (Model.PRESETS[v] !== undefined) { root.currentKelvin = Model.PRESETS[v]; root.currentColor = Model.kelvinToRgb(root.currentKelvin).hex; root.callIpc("setPreset", v) } }
              }
            }

            PanelSlider {
              width: parent.width
              bar: root.bar
              minimum: Model.MIN_KELVIN
              maximum: Model.MAX_KELVIN
              step: 100
              integer: true
              value: root.currentKelvin
              fillColor: root.currentColor
              knobColor: root.currentColor
              onMoved: function(v) { { root.currentKelvin = Math.round(v); root.currentColor = Model.kelvinToRgb(root.currentKelvin).hex; root.callIpc("setKelvin", root.currentKelvin) } }
              onReleased: function(v) { { root.currentKelvin = Math.round(v); root.currentColor = Model.kelvinToRgb(root.currentKelvin).hex; root.callIpc("setKelvin", root.currentKelvin) } }
            }
          }

          // Intensity section
          Column {
            width: parent.width
            spacing: Style.spacing.xs

            Row {
              width: parent.width

              PanelSectionHeader {
                text: strings.t("section.intensity")
                width: parent.width - intensityReadout.implicitWidth
              }

              Text {
                id: intensityReadout
                textFormat: Text.PlainText
                text: strings.t("value.percent").arg(Commons.I18n.formatNumber(Math.round(root.currentIntensity * 100)))
                color: Qt.darker(Commons.Color.foreground, 1.3)
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
                anchors.verticalCenter: parent.verticalCenter
              }
            }

            PanelSlider {
              width: parent.width
              bar: root.bar
              minimum: Model.MIN_INTENSITY
              maximum: Model.MAX_INTENSITY
              step: 0.05
              value: root.currentIntensity
              onMoved: function(v) { { root.currentIntensity = v; root.callIpc("setIntensity", v) } }
              onReleased: function(v) { { root.currentIntensity = v; root.callIpc("setIntensity", v) } }
            }
          }

          // Edge thickness section (hidden in "spots" mode where Hyprland resizes windows)
          Column {
            width: parent.width
            spacing: Style.spacing.xs
            visible: root.currentMode !== "spots"

            Row {
              width: parent.width

              PanelSectionHeader {
                text: strings.t("section.thickness")
                width: parent.width - thicknessReadout.implicitWidth
              }

              Text {
                id: thicknessReadout
                textFormat: Text.PlainText
                text: strings.t("value.px").arg(Commons.I18n.formatNumber(root.currentThickness))
                color: Qt.darker(Commons.Color.foreground, 1.3)
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
                anchors.verticalCenter: parent.verticalCenter
              }
            }

            PanelSlider {
              width: parent.width
              bar: root.bar
              minimum: Model.MIN_THICKNESS
              maximum: Model.MAX_THICKNESS
              step: 10
              integer: true
              value: root.currentThickness
              onMoved: function(v) { { root.currentThickness = Math.round(v); root.callIpc("setThickness", root.currentThickness) } }
              onReleased: function(v) { { root.currentThickness = Math.round(v); root.callIpc("setThickness", root.currentThickness) } }
            }
          }

          // Multi-monitor selector (shown only when >1 screen is connected)
          Column {
            width: parent.width
            spacing: Style.spacing.sm
            visible: Quickshell.screens.length > 1

            PanelSectionHeader {
              text: strings.t("section.screen")
            }

            ButtonGroup {
              value: root.currentScreen
              options: {
                var list = [
                  { value: "focused", label: strings.t("screen.focused") },
                  { value: "all", label: strings.t("screen.all") }
                ]
                var screens = Quickshell.screens
                for (var i = 0; i < screens.length; i++) {
                  var rawName = screens[i] && screens[i].name ? String(screens[i].name) : ""
                  if (rawName) {
                    list.push({ value: rawName, label: Model.sanitizeText(rawName, 24) })
                  }
                }
                return list
              }
              onChanged: function(v) {
                { root.currentScreen = v; root.callIpc("setScreen", v) }
              }
            }
          }

          PanelSeparator { width: parent.width }

          Text {
            textFormat: Text.PlainText
            text: strings.t("hint.click")
            color: Qt.darker(Commons.Color.foreground, 1.6)
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
            width: parent.width
            elide: Text.ElideRight
          }
        }
      }
    }
  }
}
