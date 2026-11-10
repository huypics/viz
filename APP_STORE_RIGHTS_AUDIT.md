# Viz App Store resource rights audit

## Viz 2.4 update

The new main track adds user-imported still images and local, regenerable still proxies; neither introduces a bundled third-party asset. Existing PICS LUT permission and provider-media export blockers remain. The multi-clip renderer currently produces Rec.709 SDR and has not been validated for legally or technically correct HDR export. This checkpoint is not an App Store release clearance.

Checked 10 November 2026. This is a release gate, not a claim that the current build is cleared for distribution. See [ASSET_LICENSES.md](ASSET_LICENSES.md) for each font, LUT, package, and creative asset with source and notice details.

| Resource | Provenance and license | Commercial Viz bundle | MP4 embedding | Status and action |
| --- | --- | --- | --- | --- |
| 20 bundled font files | Five Noto and 15 other Google Fonts families; per-font OFL.txt in `Viz/Fonts` | Allowed under OFL 1.1 with notices | Allowed for video titling | **VERIFIED** for unmodified files; recheck notices before release |
| 11 PICS LUTs and four adapted Core Image recipes | Sibling PICS source project; no standalone redistribution grant found | Permission not established | Permission not established for a commercial editing app | **NEEDS PERMISSION** from rights holder before distribution |
| Nine offline Lottie/static sticker assets | Original Viz generator `tests/generate_stickers.py` | Viz-created | Viz-created | **VERIFIED** as project-created; review generator provenance when ownership changes |
| Five music loops, 20 sound effects | Original Viz synthesis `tests/generate_audio.py` | Viz-created | Viz-created | **VERIFIED** as project-created |
| 16 Tabler Outline SVGs | [Official Tabler Icons v3.51.0](https://github.com/tabler/tabler-icons/tree/v3.51.0), MIT; bundled notice | Allowed with MIT notice | N/A, UI icons only | **VERIFIED** |
| SF Symbols | Apple platform glyphs; no downloaded icons | Apple-platform UI use | N/A | **VERIFIED** for use inside iOS UI; do not extract as separate assets |
| dotLottie iOS 0.16.9 | [LottieFiles repository](https://github.com/LottieFiles/dotlottie-ios), MIT; bundled notice | Allowed with notice | Runtime output from rights-cleared assets only | **VERIFIED** runtime; asset rights are separate |
| IconScout metadata and previews | [IconScout API](https://api-docs.iconscout.com/); public client ID, no secret in app | Search access returned HTTP 403; disabled by default | Disabled | **BLOCKED** pending API access and specific audiovisual redistribution rights |
| KLIPY metadata and previews | [KLIPY API](https://docs.klipy.com/stickers-api); no app key configured | Browse-only adapter, not validated with live key | Disabled | **UNKNOWN** API access; **BLOCKED** for MP4 embedding pending rights |
| User-imported videos, photos, audio | User's Files or Photos library; copied into private app storage | Not bundled with Viz | User is responsible for media rights | **UNKNOWN** per user file; explain in distribution terms |
| User-imported animated GIFs | User's Files or Photos library; copied into private project storage | Not bundled with Viz | User is responsible for animation and export rights | **UNKNOWN** per user file; GIPHY browsing results remain excluded |
| Video thumbnails and text renderings | Generated from user media and selected fonts | Not shipped as app assets | Rendered into user's projects | **VERIFIED** only to the extent underlying user media and font rights allow |
| App icon and native visual controls | Viz project artwork and SwiftUI/Apple controls | Viz-created / platform provided | N/A | **VERIFIED** based on current source inventory |

## Release blockers

1. Obtain written permission or a verifiable license for all PICS LUTs and copied filter recipes. The user supplied files for local development, which does not establish commercial redistribution rights.
2. Keep IconScout/KLIPY insertion, persistent caching, and export disabled. A provider key or search access does not establish third-party content rights. The old GIPHY browser and branding assets have been removed; existing local GIF layers still work.
3. Recheck every bundled font notice and any Reserved Font Name before modifying/subsetting a font. Current new fonts are shipped unmodified.
4. Validate App Store metadata, privacy disclosures, device builds, and accessibility on physical iPhones. Simulator builds alone do not clear a release.

The [SIL OFL FAQ](https://openfontlicense.org/ofl-faq/) explicitly discusses mobile app bundling and video titling. The [GIPHY developer documentation](https://developers.giphy.com/docs/api/) addresses API attribution and caching; no blanket export grant was found in the [GIPHY user terms](https://support.giphy.com/hc/en-us/articles/360020027752-GIPHY-User-Terms-of-Service).
