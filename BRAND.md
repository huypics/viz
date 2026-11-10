# Viz brand inventory

Inspected in the existing SwiftUI source on 10 November 2026.

## Wordmark

The current `viz` wordmark is SwiftUI `Text("viz")` with `.system(size: 38, weight: .black, design: .rounded)` and `.tracking(-3)`. It uses Apple's system rounded font design, not a bundled custom font or vector artwork. The code does not name a fixed font family; the resolved system family may change with iOS. Recommended logo typography is to retain this system rounded black treatment until a licensed custom wordmark is designed.

## Colors

| Role | Existing value | Hex status |
| --- | --- | --- |
| Primary accent | SwiftUI `Color.mint` | Dynamic system color. No single exact HEX is defined in Viz. |
| Dark canvas | `Color(red: 0.045, green: 0.048, blue: 0.055)` | Approximately `#0B0C0E` when quantized to 8-bit sRGB. |
| Elevated surface | `Color(red: 0.105, green: 0.112, blue: 0.130)` | Approximately `#1B1D21` when quantized to 8-bit sRGB. |
| Primary text | System white | Dynamic with rendering context. |
| Secondary text | System `.secondary` | Dynamic with rendering context. |

The `AccentColor` asset catalog has no explicit color components. `VizDesign` preserves the existing palette and centralizes the major roles. An exact accent HEX would require deliberately replacing dynamic system mint with a fixed color; this release does not change the approved palette.

## Interface tokens

- Common horizontal inset: 20 points, including Home and editor sheets.
- Compact editor toolbar: 12-point horizontal padding, 70-point total row height.
- Primary New Project button: 52-point minimum height, 16-point corner radius.
- Photos/Files source choice uses a native confirmation dialog rather than a permanent second Home button.
- Card radius: 18 points; thumbnail radius: 10 points.
- Native glass is used for the compact editor toolbar on iOS 26+; older versions use an ultrathin material fallback.
