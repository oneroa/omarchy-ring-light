# Omarchy Ring Light

Click-through screen ring light overlay for video calls, built as an [Omarchy](https://omarchy.org/) shell plugin (`service` + `bar-widget`).

![Omarchy Ring Light active in Frame mode](assets/preview-frame.jpg)

<p align="center">
  <img src="assets/preview-panel.png" alt="Ring Light bar widget control panel" width="380">
</p>

## Features

- **Lighting modes:**
  - **Frame** — full border light around the screen edges
  - **Top** — light bar along the top edge
  - **Sides** — light bars along the left and right edges
  - **Spots** — 1 to 4 draggable, resizable floating light windows (`Super + Right-click` to resize)
- **Color temperature:** 2500 K – 7500 K with quick presets (Warm 2800 K, Neutral 4500 K, Cool 6500 K)
- **Intensity & thickness:** adjustable brightness (10% – 100%) and edge thickness (40 px – 500 px)
- **Multi-monitor support:** target the focused display, a specific monitor, or all displays
- **Quick toggle:** right-click the bar widget icon to toggle on/off
- **Localization:** English (`en`) and Brazilian Portuguese (`pt-BR`)

## Requirements

- Omarchy 4.x (`omarchy-shell` plugin API `schemaVersion: 1`)
- Quickshell

## Install

```bash
omarchy plugin add https://github.com/oneroa/omarchy-ring-light.git --enable
```

## Update

```bash
omarchy plugin update neroa.ringlight
```

## Remove

```bash
omarchy plugin remove neroa.ringlight
```

## Development

Run the model unit tests:

```bash
node --test tests/ringlight.test.mjs
```

Validate the plugin manifest:

```bash
omarchy plugin validate .
```
