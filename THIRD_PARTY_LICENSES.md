# Viz 6 third-party software notices

Scope: the `Viz60` app target and its pinned Swift package graph at the commit containing this file. This is not an inventory of assets or dependencies in the separately preserved Viz 5 project, nor an App Store review or legal clearance.

| Component | Pinned version and source | Terms and distribution action |
|---|---|---|
| MetalPetal | 1.25.2, revision `f9b78897bd4214bb097f352a1bde0a4f4a1e2ddb`; [official source](https://github.com/MetalPetal/MetalPetal/tree/f9b78897bd4214bb097f352a1bde0a4f4a1e2ddb) | [MIT license](https://github.com/MetalPetal/MetalPetal/blob/f9b78897bd4214bb097f352a1bde0a4f4a1e2ddb/LICENSE) permits commercial use and redistribution provided the copyright and permission notices accompany copies or substantial portions. The notice is `Viz60/MetalPetal-MIT-LICENSE.txt`; it was observed in the Debug simulator app bundle. |

The pinned [package manifest](https://github.com/MetalPetal/MetalPetal/blob/f9b78897bd4214bb097f352a1bde0a4f4a1e2ddb/Package.swift) declares no external Swift package dependencies. The target also uses Apple system frameworks, distributed under the applicable Apple SDK and platform terms; those are not third-party packages shipped as source here. MIT has no stated recurring fee or watermark requirement. A Round 5 Release simulator build contained the notice, byte-identical to both the checked-in notice and pinned checkout's `LICENSE` (SHA-256 `70074a7d7652eae5771ed1c1e023363b8446b1738f63e7788f9c669a2641d91d`). This is not a distribution build: actual App Store distribution, the final bundle's notices, media-asset rights, codec/patent matters, and final dependency changes require separate release review.

The Round 5 `Viz60` source folder contains no bundled sticker, GIF, audio, font or LUT media files; locally imported overlays and synthetic QA fixtures are not shipped as app resources. This does not establish redistribution rights for the separately preserved legacy assets listed in `ASSET_LICENSES.md`.

## Hugeicons free Stroke Rounded icons

Selected free SVG icons are from [hugeicons/hugeicons](https://github.com/hugeicons/hugeicons), pinned at `81a4218a4e9c209285d579d97fd6da75a2cfb48f`. They are distributed under the MIT License, copyright © 2025 Hugeicons. The complete license notice is included in `Viz60/Hugeicons-MIT-LICENSE.txt`.

## Lucide icons

The PICS-shared Lucide SVG assets are distributed under the ISC License, with MIT terms for icons derived from Feather. The complete upstream notice is included in `Viz60/Lucide-ISC-MIT-LICENSE.txt`.
