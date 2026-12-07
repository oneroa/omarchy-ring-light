import QtQuick
import Quickshell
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

  readonly property var service: bar && bar.shell ? bar.shell.serviceFor("neroa.ringlight") : null
  readonly property bool lightEnabled: !!service && !!service.enabled
  readonly property string currentMode: service ? service.mode : Model.DEFAULTS.mode
  readonly property int currentKelvin: service ? service.kelvin : Model.DEFAULTS.kelvin
  readonly property real currentIntensity: service ? service.intensity : Model.DEFAULTS.intensity
  readonly property int currentThickness: service ? service.thickness : Model.DEFAULTS.thickness
  readonly property string currentScreen: service ? service.targetScreen : Model.DEFAULTS.targetScreen
  readonly property color currentColor: service ? service.lightColor : "#fff1e0"
  readonly property int currentSpotCount: service ? service.spotCount : 2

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
        if (root.service) root.service.toggle()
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
              onToggled: if (root.service) root.service.toggle()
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
                if (root.service) root.service.setMode(v)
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
                onClicked: if (root.service) root.service.removeSpot()
              }

              Button {
                text: strings.t("spots.add")
                enabled: root.currentSpotCount < Model.MAX_SPOTS
                onClicked: if (root.service) root.service.addSpot()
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
              value: root.service ? root.service.activePreset : ""
              options: [
                { value: "warm", label: strings.t("preset.warm") },
                { value: "neutral", label: strings.t("preset.neutral") },
                { value: "cool", label: strings.t("preset.cool") }
              ]
              onChanged: function(v) {
                if (root.service) root.service.setPreset(v)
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
              onMoved: function(v) { if (root.service) root.service.setKelvin(v) }
              onReleased: function(v) { if (root.service) root.service.setKelvin(v) }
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
              onMoved: function(v) { if (root.service) root.service.setIntensity(v) }
              onReleased: function(v) { if (root.service) root.service.setIntensity(v) }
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
              onMoved: function(v) { if (root.service) root.service.setThickness(v) }
              onReleased: function(v) { if (root.service) root.service.setThickness(v) }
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
                if (root.service) root.service.setTargetScreen(v)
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
