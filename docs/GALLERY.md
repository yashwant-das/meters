# Meters UI gallery

[← Back to Meters](../README.md)

Native SwiftUI and AppKit views from the current source, rendered with illustrative data. Rounded framing is documentation artwork; popover materials depend on the desktop behind them. The README hero uses the approved three-panel design illustration, while the gallery below shows native app renders.

The three panel layouts and three menu bar styles combine independently, giving nine configurations. Both macOS appearances are shown below. Click an image to inspect it at full size.

## Grouped

All statistics visible in separate CPU, GPU, and memory cards.

<table>
<tr><th>Light</th><th>Dark</th></tr>
<tr>
<td valign="top"><a href="images/grouped-light.png"><img src="images/grouped-light.png" alt="Grouped in light appearance" width="440"></a></td>
<td valign="top"><a href="images/grouped-dark.png"><img src="images/grouped-dark.png" alt="Grouped in dark appearance" width="440"></a></td>
</tr>
</table>

## Compact

A shorter overview with memory and system details collapsed.

<table>
<tr><th>Light</th><th>Dark</th></tr>
<tr>
<td valign="top"><a href="images/compact-light.png"><img src="images/compact-light.png" alt="Compact in light appearance" width="440"></a></td>
<td valign="top"><a href="images/compact-dark.png"><img src="images/compact-dark.png" alt="Compact in dark appearance" width="440"></a></td>
</tr>
</table>

## Activity Monitor

Overview percentages above detailed history charts.

<table>
<tr><th>Light</th><th>Dark</th></tr>
<tr>
<td valign="top"><a href="images/activity-light.png"><img src="images/activity-light.png" alt="Activity Monitor in light appearance" width="440"></a></td>
<td valign="top"><a href="images/activity-dark.png"><img src="images/activity-dark.png" alt="Activity Monitor in dark appearance" width="440"></a></td>
</tr>
</table>

## Expanded compact details

Memory categories and system details expanded. The panel grows until it reaches the screen cap.

<table>
<tr><th>Light</th><th>Dark</th></tr>
<tr>
<td valign="top"><a href="images/details-light.png"><img src="images/details-light.png" alt="Expanded compact details in light appearance" width="440"></a></td>
<td valign="top"><a href="images/details-dark.png"><img src="images/details-dark.png" alt="Expanded compact details in dark appearance" width="440"></a></td>
</tr>
</table>

## Inline Customize

The shared controls open above the live dashboard. Layout and menu style are independent; colors, optional local-model monitoring and launch at login are separate switches. At the height cap, the middle scrolls while the header/footer remain accessible.

<table>
<tr><th>Light</th><th>Dark</th></tr>
<tr>
<td valign="top"><a href="images/customize-light.png"><img src="images/customize-light.png" alt="Inline Customize in light appearance" width="440"></a></td>
<td valign="top"><a href="images/customize-dark.png"><img src="images/customize-dark.png" alt="Inline Customize in dark appearance" width="440"></a></td>
</tr>
</table>

## Menu bar styles

The real AppKit renderer: Text, Symbols, and Micro meters. CPU → GPU → RAM order and the native menu bar font are preserved.

<table>
<tr><th>Light</th><th>Dark</th></tr>
<tr>
<td valign="top"><a href="images/menu-styles-light.png"><img src="images/menu-styles-light.png" alt="Menu bar styles in light appearance" width="440"></a></td>
<td valign="top"><a href="images/menu-styles-dark.png"><img src="images/menu-styles-dark.png" alt="Menu bar styles in dark appearance" width="440"></a></td>
</tr>
</table>

## Optional usage colors

CPU 59% stays neutral, GPU 65% turns orange, and RAM 85% turns red. With usage colors disabled, percentages and meter fills use the standard text color.

<table>
<tr><th>Light</th><th>Dark</th></tr>
<tr>
<td valign="top"><a href="images/usage-colors-light.png"><img src="images/usage-colors-light.png" alt="Optional usage colors in light appearance" width="440"></a></td>
<td valign="top"><a href="images/usage-colors-dark.png"><img src="images/usage-colors-dark.png" alt="Optional usage colors in dark appearance" width="440"></a></td>
</tr>
</table>

## Unavailable readings

Missing GPU counters show N/A with an empty history. When core topology is unavailable, CPU history falls back to the aggregate reading.

<table>
<tr><th>Light</th><th>Dark</th></tr>
<tr>
<td valign="top"><a href="images/unavailable-light.png"><img src="images/unavailable-light.png" alt="Unavailable readings in light appearance" width="440"></a></td>
<td valign="top"><a href="images/unavailable-dark.png"><img src="images/unavailable-dark.png" alt="Unavailable readings in dark appearance" width="440"></a></td>
</tr>
</table>

## Local models

Available in the current source, awaiting release. All readings below are illustrative fixtures. Monitoring and controls are separate opt-ins; every action asks for confirmation. Allocation overlaps system memory, and ≈ marks an estimate.

### Alongside the dashboard

The models section shares the live dashboard and its scrolling middle; header and footer stay visible at a short screen cap.

<table>
<tr><th>Light</th><th>Dark</th></tr>
<tr>
<td valign="top"><a href="images/models-panel-light.png"><img src="images/models-panel-light.png" alt="Alongside the dashboard in light appearance, sample data" width="380"></a></td>
<td valign="top"><a href="images/models-panel-dark.png"><img src="images/models-panel-dark.png" alt="Alongside the dashboard in dark appearance, sample data" width="380"></a></td>
</tr>
</table>

### Model speed in the menu bar

Text, Symbols and Micro meters each support the optional oMLX speed. Symbols use a model-stack icon, distinct from the CPU chip. Micro meters use the same vertical track as CPU/GPU/RAM, with current speed relative to the recent oMLX peak. Missing samples are excluded from that peak, and throughput is kept neutral rather than colored as resource pressure.

<table>
<tr><th>Light</th><th>Dark</th></tr>
<tr>
<td><img src="images/models-menu-light.png" alt="oMLX speed in text, symbols and micro-meter styles in light appearance" width="440"></td>
<td><img src="images/models-menu-dark.png" alt="oMLX speed in text, symbols and micro-meter styles in dark appearance" width="440"></td>
</tr>
</table>

### Expanded model details

Ollama exposes allocation and context capacity. oMLX adds live request metrics and supported Stop request actions.

<table>
<tr><th>Light</th><th>Dark</th></tr>
<tr>
<td valign="top"><a href="images/models-details-light.png"><img src="images/models-details-light.png" alt="Expanded model details in light appearance, sample data" width="380"></a></td>
<td valign="top"><a href="images/models-details-dark.png"><img src="images/models-details-dark.png" alt="Expanded model details in dark appearance, sample data" width="380"></a></td>
</tr>
</table>

### Model preferences

Monitoring, providers, control actions and optional oMLX menu speed can be chosen independently.

<table>
<tr><th>Light</th><th>Dark</th></tr>
<tr>
<td valign="top"><a href="images/models-customize-light.png"><img src="images/models-customize-light.png" alt="Model preferences in light appearance, sample data" width="380"></a></td>
<td valign="top"><a href="images/models-customize-dark.png"><img src="images/models-customize-dark.png" alt="Model preferences in dark appearance, sample data" width="380"></a></td>
</tr>
</table>

### Inline connections

Select either provider in the segmented control. Configure its address and secure API key, then click **Save connection**. oMLX uses the main API key; the Ollama key is optional. Blank entry preserves a saved key, and removal is explicit.

<table>
<tr><th>Light</th><th>Dark</th></tr>
<tr>
<td valign="top"><a href="images/models-settings-light.png"><img src="images/models-settings-light.png" alt="Inline connections in light appearance, sample data" width="380"></a></td>
<td valign="top"><a href="images/models-settings-dark.png"><img src="images/models-settings-dark.png" alt="Inline connections in dark appearance, sample data" width="380"></a></td>
</tr>
</table>

The oMLX tab exposes the **Main API key** field:

<table>
<tr><th>Light</th><th>Dark</th></tr>
<tr>
<td valign="top"><a href="images/models-settings-omlx-light.png"><img src="images/models-settings-omlx-light.png" alt="oMLX connection settings and Main API key field in light appearance" width="380"></a></td>
<td valign="top"><a href="images/models-settings-omlx-dark.png"><img src="images/models-settings-omlx-dark.png" alt="oMLX connection settings and Main API key field in dark appearance" width="380"></a></td>
</tr>
</table>

### Authentication required

A provider needing a key does not hide models from a connected provider.

<table>
<tr><th>Light</th><th>Dark</th></tr>
<tr>
<td valign="top"><a href="images/models-auth-light.png"><img src="images/models-auth-light.png" alt="Authentication required in light appearance, sample data" width="380"></a></td>
<td valign="top"><a href="images/models-auth-dark.png"><img src="images/models-auth-dark.png" alt="Authentication required in dark appearance, sample data" width="380"></a></td>
</tr>
</table>

### Servers unavailable

Connection failures give recovery actions. Previously observed rows remain labeled last seen with controls disabled.

<table>
<tr><th>Light</th><th>Dark</th></tr>
<tr>
<td valign="top"><a href="images/models-offline-light.png"><img src="images/models-offline-light.png" alt="Servers unavailable in light appearance, sample data" width="380"></a></td>
<td valign="top"><a href="images/models-offline-dark.png"><img src="images/models-offline-dark.png" alt="Servers unavailable in dark appearance, sample data" width="380"></a></td>
</tr>
</table>

### Connected with no loaded models

The model-stack icon distinguishes this state from CPU monitoring. An empty connected provider is distinct from a disconnected server.

<table>
<tr><th>Light</th><th>Dark</th></tr>
<tr>
<td valign="top"><a href="images/models-empty-light.png"><img src="images/models-empty-light.png" alt="Connected with no loaded models in light appearance, sample data" width="380"></a></td>
<td valign="top"><a href="images/models-empty-dark.png"><img src="images/models-empty-dark.png" alt="Connected with no loaded models in dark appearance, sample data" width="380"></a></td>
</tr>
</table>

## Refreshing the images

Build the current app in Release configuration so the color assets match its UI:

```sh
xcodebuild -project meters.xcodeproj -scheme meters -configuration Release \
  -derivedDataPath /tmp/meters-inline-build CODE_SIGNING_ALLOWED=NO build
bash scripts/capture-documentation.sh
```

For the optional local-model fixtures (no server requests or Keychain access):

```sh
METERS_DOCS_MODELS=1 bash scripts/capture-documentation.sh
```

Model captures include connected, expanded, empty, authentication, offline, inline preferences, all three model-speed menu styles, and both providers’ connection settings in both appearances. Expanded rows use a temporary source copy with sample model IDs initially disclosed.

Set `METERS_DOCS_DERIVED_DATA` if your Release build uses another derived-data directory. Run the script on macOS with Xcode installed. It compiles the production views with a documentation-only monitor fixture, then writes Retina PNGs to `docs/images`. It does not run the real monitor, change the installed app's appearance preferences, or register launch at login.

Expanded-detail captures use a temporary copy of `StatsView.swift` with its two disclosure defaults set to expanded. Product source and layout remain unchanged. A separate temporary app bundle supplies the compiled color assets. Capture preferences use isolated suites and are cleared after rendering.

Review the regenerated images and the README in both light and dark appearance before committing. Regenerate images whenever the UI changes. Figma synchronization is separate and remains deferred until after release and user approval.

### README title artwork

The hero preserves the approved three-panel mockup: menu bar and overview, expanded model controls, and inline Customize. It uses sample readings and combines light/dark surfaces. Its static source lives in `scripts/readme-hero.html`; native capture regeneration leaves it intact.

To render the title image at Retina resolution with `agent-browser` installed:

```sh
bash scripts/capture-readme-hero.sh
```
