# Viz 6 third-party software notices

Scope: the `Viz60` app target and its pinned Swift package graph at the commit containing this file. This is not an inventory of assets or dependencies in the separately preserved Viz 5 project, nor an App Store review or legal clearance.

| Component | Pinned version and source | Terms and distribution action |
|---|---|---|
| MetalPetal | 1.25.2, revision `f9b78897bd4214bb097f352a1bde0a4f4a1e2ddb`; [official source](https://github.com/MetalPetal/MetalPetal/tree/f9b78897bd4214bb097f352a1bde0a4f4a1e2ddb) | [MIT license](https://github.com/MetalPetal/MetalPetal/blob/f9b78897bd4214bb097f352a1bde0a4f4a1e2ddb/LICENSE) permits commercial use and redistribution provided the copyright and permission notices accompany copies or substantial portions. The notice is `Viz60/MetalPetal-MIT-LICENSE.txt`; it was observed in the Debug simulator app bundle. |
| WhisperKit | 1.1.1, [official source](https://github.com/argmaxinc/WhisperKit/tree/v1.1.1) | [MIT license](https://github.com/argmaxinc/WhisperKit/blob/v1.1.1/LICENSE) covers the library; the notice is `Viz60/WhisperKit-MIT-LICENSE.txt`. Its multilingual Core ML model is downloaded on demand and is not bundled in the app. |

The pinned [MetalPetal manifest](https://github.com/MetalPetal/MetalPetal/blob/f9b78897bd4214bb097f352a1bde0a4f4a1e2ddb/Package.swift) declares no external Swift package dependencies. WhisperKit brings its package dependency graph for on-device ASR. The target also uses Apple system frameworks, distributed under the applicable Apple SDK and platform terms; those are not third-party packages shipped as source here. MIT has no stated recurring fee or watermark requirement. Actual App Store distribution, final bundle notices, model terms, media-asset rights, codec/patent matters, and final dependency changes require separate release review.

The Round 5 `Viz60` source folder contains no bundled sticker, GIF, audio, font or LUT media files; locally imported overlays and synthetic QA fixtures are not shipped as app resources. This does not establish redistribution rights for the separately preserved legacy assets listed in `ASSET_LICENSES.md`.

## Hugeicons free Stroke Rounded icons

Selected free SVG icons are from [hugeicons/hugeicons](https://github.com/hugeicons/hugeicons), pinned at `81a4218a4e9c209285d579d97fd6da75a2cfb48f`. They are distributed under the MIT License, copyright © 2025 Hugeicons. The complete license notice is included in `Viz60/Hugeicons-MIT-LICENSE.txt`.

## Lucide icons

The PICS-shared Lucide SVG assets are distributed under the ISC License, with MIT terms for icons derived from Feather. The complete upstream notice is included in `Viz60/Lucide-ISC-MIT-LICENSE.txt`.

## TAD — lo-fi music (CC0 1.0)

The Sound library includes six original MP3 files from TAD's [lofi Compilation](https://opengameart.org/content/lofi-compilation), released by the contributor under [CC0 1.0 Universal](https://creativecommons.org/publicdomain/zero/1.0/legalcode). The bundled `SoundLibrary/LICENSE.txt` and `catalog.json` record source URLs and checksums.

## Openverse online audio search

Viz uses the [Openverse audio API](https://api.openverse.org/v1/) to discover recordings marked CC0 on Freesound. Openverse does not endorse or certify Viz. Each selected recording retains the creator, source URL, CC0 license URL and provider in the project. The [Openverse terms](https://docs.openverse.org/terms_of_service.html) govern API use; the contributor's CC0 dedication governs each recording.
