# Migration cleanup manifest

Recorded before destructive local-cache cleanup. All entries below affect only the new integration worktree and are recoverable from `c5056026def2b6c5ba89e709e1d3eb9ed50ff121`, the remote snapshot and the legacy backup. Fonts, LUTs, audio and stickers have been moved rather than deleted. App icon assets were moved into the Viz 6 catalog. Retained resource rights require review; preserved LUTs are not included in the app target. No simulator, personal project, source worktree or user media is deleted.

| Original path | Git object size | Ownership | Action |
|---|---:|---|---|
| `Viz/AudioAssets/music_ambient.wav` | 384916 B | tracked repository | moved to `LegacyResources/AudioAssets/music_ambient.wav` |
| `Viz/AudioAssets/music_chill.wav` | 294044 B | tracked repository | moved to `LegacyResources/AudioAssets/music_chill.wav` |
| `Viz/AudioAssets/music_cinematic.wav` | 352844 B | tracked repository | moved to `LegacyResources/AudioAssets/music_cinematic.wav` |
| `Viz/AudioAssets/music_happy.wav` | 176444 B | tracked repository | moved to `LegacyResources/AudioAssets/music_happy.wav` |
| `Viz/AudioAssets/music_travel.wav` | 189044 B | tracked repository | moved to `LegacyResources/AudioAssets/music_travel.wav` |
| `Viz/AudioAssets/sfx_beep.wav` | 8864 B | tracked repository | moved to `LegacyResources/AudioAssets/sfx_beep.wav` |
| `Viz/AudioAssets/sfx_bubble.wav` | 19448 B | tracked repository | moved to `LegacyResources/AudioAssets/sfx_bubble.wav` |
| `Viz/AudioAssets/sfx_camera.wav` | 30030 B | tracked repository | moved to `LegacyResources/AudioAssets/sfx_camera.wav` |
| `Viz/AudioAssets/sfx_chime.wav` | 14156 B | tracked repository | moved to `LegacyResources/AudioAssets/sfx_chime.wav` |
| `Viz/AudioAssets/sfx_click.wav` | 14156 B | tracked repository | moved to `LegacyResources/AudioAssets/sfx_click.wav` |
| `Viz/AudioAssets/sfx_ding.wav` | 14156 B | tracked repository | moved to `LegacyResources/AudioAssets/sfx_ding.wav` |
| `Viz/AudioAssets/sfx_drop.wav` | 8864 B | tracked repository | moved to `LegacyResources/AudioAssets/sfx_drop.wav` |
| `Viz/AudioAssets/sfx_impact.wav` | 24740 B | tracked repository | moved to `LegacyResources/AudioAssets/sfx_impact.wav` |
| `Viz/AudioAssets/sfx_notification.wav` | 8864 B | tracked repository | moved to `LegacyResources/AudioAssets/sfx_notification.wav` |
| `Viz/AudioAssets/sfx_pop.wav` | 8864 B | tracked repository | moved to `LegacyResources/AudioAssets/sfx_pop.wav` |
| `Viz/AudioAssets/sfx_pulse.wav` | 14156 B | tracked repository | moved to `LegacyResources/AudioAssets/sfx_pulse.wav` |
| `Viz/AudioAssets/sfx_rise.wav` | 30030 B | tracked repository | moved to `LegacyResources/AudioAssets/sfx_rise.wav` |
| `Viz/AudioAssets/sfx_soft_hit.wav` | 24740 B | tracked repository | moved to `LegacyResources/AudioAssets/sfx_soft_hit.wav` |
| `Viz/AudioAssets/sfx_sparkle.wav` | 19448 B | tracked repository | moved to `LegacyResources/AudioAssets/sfx_sparkle.wav` |
| `Viz/AudioAssets/sfx_swipe.wav` | 24740 B | tracked repository | moved to `LegacyResources/AudioAssets/sfx_swipe.wav` |
| `Viz/AudioAssets/sfx_tada.wav` | 19448 B | tracked repository | moved to `LegacyResources/AudioAssets/sfx_tada.wav` |
| `Viz/AudioAssets/sfx_tick.wav` | 24740 B | tracked repository | moved to `LegacyResources/AudioAssets/sfx_tick.wav` |
| `Viz/AudioAssets/sfx_transition.wav` | 30030 B | tracked repository | moved to `LegacyResources/AudioAssets/sfx_transition.wav` |
| `Viz/AudioAssets/sfx_twinkle.wav` | 30030 B | tracked repository | moved to `LegacyResources/AudioAssets/sfx_twinkle.wav` |
| `Viz/AudioAssets/sfx_whoosh.wav` | 19448 B | tracked repository | moved to `LegacyResources/AudioAssets/sfx_whoosh.wav` |
| `Viz/DotLottie-MIT-LICENSE.txt` | 1068 B | tracked repository | moved to `LegacyResources/DotLottie-MIT-LICENSE.txt` |
| `Viz/Filters/Ancient_Town.cube` | 3649747 B | tracked repository | moved to `LegacyResources/Filters/Ancient_Town.cube` |
| `Viz/Filters/Aphrodite.cube` | 1186192 B | tracked repository | moved to `LegacyResources/Filters/Aphrodite.cube` |
| `Viz/Filters/Cenchrus.cube` | 3649748 B | tracked repository | moved to `LegacyResources/Filters/Cenchrus.cube` |
| `Viz/Filters/Golden_200.cube` | 1186271 B | tracked repository | moved to `LegacyResources/Filters/Golden_200.cube` |
| `Viz/Filters/Green_Hill.cube` | 3649757 B | tracked repository | moved to `LegacyResources/Filters/Green_Hill.cube` |
| `Viz/Filters/HDF.cube` | 1186121 B | tracked repository | moved to `LegacyResources/Filters/HDF.cube` |
| `Viz/Filters/LUTLibrary.swift` | 9653 B | tracked repository | moved to `LegacyResources/Filters/LUTLibrary.swift` |
| `Viz/Filters/Mars.cube` | 1186203 B | tracked repository | moved to `LegacyResources/Filters/Mars.cube` |
| `Viz/Filters/Monolism.cube` | 1186131 B | tracked repository | moved to `LegacyResources/Filters/Monolism.cube` |
| `Viz/Filters/Pearl_PQ.cube` | 1078336 B | tracked repository | moved to `LegacyResources/Filters/Pearl_PQ.cube` |
| `Viz/Filters/Saigon_Chrome.cube` | 1186119 B | tracked repository | moved to `LegacyResources/Filters/Saigon_Chrome.cube` |
| `Viz/Filters/Tokyo_Alley.cube` | 1186075 B | tracked repository | moved to `LegacyResources/Filters/Tokyo_Alley.cube` |
| `Viz/Fonts/NotoSans.ttf` | 2049096 B | tracked repository | moved to `LegacyResources/Fonts/NotoSans.ttf` |
| `Viz/Fonts/NotoSansJP.ttf` | 9589900 B | tracked repository | moved to `LegacyResources/Fonts/NotoSansJP.ttf` |
| `Viz/Fonts/NotoSansKR.ttf` | 10414588 B | tracked repository | moved to `LegacyResources/Fonts/NotoSansKR.ttf` |
| `Viz/Fonts/NotoSansSC.ttf` | 17772300 B | tracked repository | moved to `LegacyResources/Fonts/NotoSansSC.ttf` |
| `Viz/Fonts/NotoSerif.ttf` | 1887192 B | tracked repository | moved to `LegacyResources/Fonts/NotoSerif.ttf` |
| `Viz/Fonts/abrilfatface-OFL.txt` | 4415 B | tracked repository | moved to `LegacyResources/Fonts/abrilfatface-OFL.txt` |
| `Viz/Fonts/abrilfatface.ttf` | 67364 B | tracked repository | moved to `LegacyResources/Fonts/abrilfatface.ttf` |
| `Viz/Fonts/barlowcondensed-OFL.txt` | 4377 B | tracked repository | moved to `LegacyResources/Fonts/barlowcondensed-OFL.txt` |
| `Viz/Fonts/barlowcondensed.ttf` | 102480 B | tracked repository | moved to `LegacyResources/Fonts/barlowcondensed.ttf` |
| `Viz/Fonts/bebasneue-OFL.txt` | 4337 B | tracked repository | moved to `LegacyResources/Fonts/bebasneue-OFL.txt` |
| `Viz/Fonts/bebasneue.ttf` | 61400 B | tracked repository | moved to `LegacyResources/Fonts/bebasneue.ttf` |
| `Viz/Fonts/caveat-OFL.txt` | 4385 B | tracked repository | moved to `LegacyResources/Fonts/caveat-OFL.txt` |
| `Viz/Fonts/caveat.ttf` | 403648 B | tracked repository | moved to `LegacyResources/Fonts/caveat.ttf` |
| `Viz/Fonts/dmsans-OFL.txt` | 4482 B | tracked repository | moved to `LegacyResources/Fonts/dmsans-OFL.txt` |
| `Viz/Fonts/dmsans.ttf` | 240164 B | tracked repository | moved to `LegacyResources/Fonts/dmsans.ttf` |
| `Viz/Fonts/fraunces-OFL.txt` | 4391 B | tracked repository | moved to `LegacyResources/Fonts/fraunces-OFL.txt` |
| `Viz/Fonts/fraunces.ttf` | 360440 B | tracked repository | moved to `LegacyResources/Fonts/fraunces.ttf` |
| `Viz/Fonts/manrope-OFL.txt` | 4387 B | tracked repository | moved to `LegacyResources/Fonts/manrope-OFL.txt` |
| `Viz/Fonts/manrope.ttf` | 164700 B | tracked repository | moved to `LegacyResources/Fonts/manrope.ttf` |
| `Viz/Fonts/notosans-OFL.txt` | 4396 B | tracked repository | moved to `LegacyResources/Fonts/notosans-OFL.txt` |
| `Viz/Fonts/notosansjp-OFL.txt` | 4388 B | tracked repository | moved to `LegacyResources/Fonts/notosansjp-OFL.txt` |
| `Viz/Fonts/notosanskr-OFL.txt` | 4388 B | tracked repository | moved to `LegacyResources/Fonts/notosanskr-OFL.txt` |
| `Viz/Fonts/notosanssc-OFL.txt` | 4388 B | tracked repository | moved to `LegacyResources/Fonts/notosanssc-OFL.txt` |
| `Viz/Fonts/notoserif-OFL.txt` | 4396 B | tracked repository | moved to `LegacyResources/Fonts/notoserif-OFL.txt` |
| `Viz/Fonts/oswald-OFL.txt` | 4483 B | tracked repository | moved to `LegacyResources/Fonts/oswald-OFL.txt` |
| `Viz/Fonts/oswald.ttf` | 172088 B | tracked repository | moved to `LegacyResources/Fonts/oswald.ttf` |
| `Viz/Fonts/outfit-OFL.txt` | 4389 B | tracked repository | moved to `LegacyResources/Fonts/outfit-OFL.txt` |
| `Viz/Fonts/outfit.ttf` | 110884 B | tracked repository | moved to `LegacyResources/Fonts/outfit.ttf` |
| `Viz/Fonts/pacifico-OFL.txt` | 4389 B | tracked repository | moved to `LegacyResources/Fonts/pacifico-OFL.txt` |
| `Viz/Fonts/pacifico.ttf` | 329380 B | tracked repository | moved to `LegacyResources/Fonts/pacifico.ttf` |
| `Viz/Fonts/playfairdisplay-OFL.txt` | 4449 B | tracked repository | moved to `LegacyResources/Fonts/playfairdisplay-OFL.txt` |
| `Viz/Fonts/playfairdisplay.ttf` | 300724 B | tracked repository | moved to `LegacyResources/Fonts/playfairdisplay.ttf` |
| `Viz/Fonts/righteous-OFL.txt` | 4432 B | tracked repository | moved to `LegacyResources/Fonts/righteous-OFL.txt` |
| `Viz/Fonts/righteous.ttf` | 43104 B | tracked repository | moved to `LegacyResources/Fonts/righteous.ttf` |
| `Viz/Fonts/rubik-OFL.txt` | 4384 B | tracked repository | moved to `LegacyResources/Fonts/rubik-OFL.txt` |
| `Viz/Fonts/rubik.ttf` | 359804 B | tracked repository | moved to `LegacyResources/Fonts/rubik.ttf` |
| `Viz/Fonts/spacegrotesk-OFL.txt` | 4495 B | tracked repository | moved to `LegacyResources/Fonts/spacegrotesk-OFL.txt` |
| `Viz/Fonts/spacegrotesk.ttf` | 136676 B | tracked repository | moved to `LegacyResources/Fonts/spacegrotesk.ttf` |
| `Viz/Fonts/syne-OFL.txt` | 4402 B | tracked repository | moved to `LegacyResources/Fonts/syne-OFL.txt` |
| `Viz/Fonts/syne.ttf` | 146980 B | tracked repository | moved to `LegacyResources/Fonts/syne.ttf` |
| `Viz/StickerAssets/arrows.json` | 996 B | tracked repository | moved to `LegacyResources/StickerAssets/arrows.json` |
| `Viz/StickerAssets/celebration.json` | 1951 B | tracked repository | moved to `LegacyResources/StickerAssets/celebration.json` |
| `Viz/StickerAssets/decorative.json` | 1401 B | tracked repository | moved to `LegacyResources/StickerAssets/decorative.json` |
| `Viz/StickerAssets/emoji.json` | 1828 B | tracked repository | moved to `LegacyResources/StickerAssets/emoji.json` |
| `Viz/StickerAssets/hearts.lottie` | 733 B | tracked repository | moved to `LegacyResources/StickerAssets/hearts.lottie` |
| `Viz/StickerAssets/nature.json` | 1667 B | tracked repository | moved to `LegacyResources/StickerAssets/nature.json` |
| `Viz/StickerAssets/social.json` | 1786 B | tracked repository | moved to `LegacyResources/StickerAssets/social.json` |
| `Viz/StickerAssets/sparkles.json` | 1652 B | tracked repository | moved to `LegacyResources/StickerAssets/sparkles.json` |
| `Viz/StickerAssets/travel.json` | 976 B | tracked repository | moved to `LegacyResources/StickerAssets/travel.json` |
| `Viz/Tabler-MIT-LICENSE.txt` | 1073 B | tracked repository | moved to `LegacyResources/Tabler-MIT-LICENSE.txt` |
| `Viz.xcodeproj/project.xcproj` | 5978 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz.xcodeproj/project.xcworkspace/contents.xcworkspacedata` | 135 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved` | 400 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/AnimatedGIF.swift` | 2579 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Assets.xcassets/AccentColor.colorset/Contents.json` | 123 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Assets.xcassets/Contents.json` | 63 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Assets.xcassets/SplashPadLandscape.imageset/Contents.json` | 149 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Assets.xcassets/SplashPadLandscape.imageset/image.png` | 95054 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Assets.xcassets/SplashPadPortrait.imageset/Contents.json` | 149 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Assets.xcassets/SplashPadPortrait.imageset/image.png` | 94607 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Assets.xcassets/SplashPhone.imageset/Contents.json` | 149 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Assets.xcassets/SplashPhone.imageset/image.png` | 121567 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Assets.xcassets/tabler-adjust.imageset/Contents.json` | 206 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Assets.xcassets/tabler-adjust.imageset/adjustments-horizontal.svg` | 696 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Assets.xcassets/tabler-back.imageset/Contents.json` | 194 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Assets.xcassets/tabler-back.imageset/arrow-left.svg` | 433 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Assets.xcassets/tabler-check.imageset/Contents.json` | 261 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Assets.xcassets/tabler-check.imageset/check.svg` | 389 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Assets.xcassets/tabler-delete.imageset/Contents.json` | 189 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Assets.xcassets/tabler-delete.imageset/trash.svg` | 551 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Assets.xcassets/tabler-export.imageset/Contents.json` | 190 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Assets.xcassets/tabler-export.imageset/upload.svg` | 447 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Assets.xcassets/tabler-filter.imageset/Contents.json` | 190 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Assets.xcassets/tabler-filter.imageset/filter.svg` | 457 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Assets.xcassets/tabler-layers.imageset/Contents.json` | 199 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Assets.xcassets/tabler-layers.imageset/layers-subtract.svg` | 525 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Assets.xcassets/tabler-overlay.imageset/Contents.json` | 202 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Assets.xcassets/tabler-overlay.imageset/picture-in-picture.svg` | 524 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Assets.xcassets/tabler-redo.imageset/Contents.json` | 200 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Assets.xcassets/tabler-redo.imageset/arrow-forward-up.svg` | 428 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Assets.xcassets/tabler-rotate.imageset/Contents.json` | 200 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Assets.xcassets/tabler-rotate.imageset/rotate-clockwise.svg` | 387 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Assets.xcassets/tabler-sound.imageset/Contents.json` | 192 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Assets.xcassets/tabler-sound.imageset/waveform.svg` | 473 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Assets.xcassets/tabler-speed.imageset/Contents.json` | 189 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Assets.xcassets/tabler-speed.imageset/gauge.svg` | 537 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Assets.xcassets/tabler-sticker.imageset/Contents.json` | 191 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Assets.xcassets/tabler-sticker.imageset/sticker.svg` | 428 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Assets.xcassets/tabler-text.imageset/Contents.json` | 193 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Assets.xcassets/tabler-text.imageset/text-size.svg` | 500 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Assets.xcassets/tabler-trim.imageset/Contents.json` | 192 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Assets.xcassets/tabler-trim.imageset/scissors.svg` | 494 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Assets.xcassets/tabler-undo.imageset/Contents.json` | 197 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Assets.xcassets/tabler-undo.imageset/arrow-back-up.svg` | 427 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Assets.xcassets/tabler-volume.imageset/Contents.json` | 190 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Assets.xcassets/tabler-volume.imageset/volume.svg` | 532 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Assets.xcassets/tabler-x.imageset/Contents.json` | 257 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Assets.xcassets/tabler-x.imageset/x.svg` | 406 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/AudioBrowser.swift` | 16163 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/AudioEngine.swift` | 5445 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/ClipCropRenderer.swift` | 2136 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/ClipFrameCompositor.swift` | 1845 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/ContentView.swift` | 17683 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/CropEditor.swift` | 20443 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/DesignTokens.swift` | 9125 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/EditingSheetActions.swift` | 896 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/EditorModel.swift` | 56426 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/EditorView.swift` | 101315 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/FilterEngine.swift` | 9890 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/FontLibrary.swift` | 5206 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/ImageOverlayRenderer.swift` | 2542 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/LaunchScreen.storyboard` | 1889 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Localizable.xcstrings` | 50812 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/MainClipCell.swift` | 12228 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/MainTrackEngine.swift` | 18444 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/OverlayBrowser.swift` | 5901 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/PICSAdditionalFilters.swift` | 14298 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/ProjectModel.swift` | 17381 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/SelfTest.swift` | 142911 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/StartupView.swift` | 698 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/StickerBrowser.swift` | 9050 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/StickerProviderBrowser.swift` | 15714 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/StickerRenderer.swift` | 4000 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/TextBrowser.swift` | 17582 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/TextRenderer.swift` | 8744 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/TrimDiagnostics.swift` | 934 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/VideoFrameGenerator.swift` | 699 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Viz21.xcstrings` | 11415 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Viz22.xcstrings` | 11330 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Viz23.xcstrings` | 18360 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Viz24.xcstrings` | 6902 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Viz25.xcstrings` | 6815 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Viz28.xcstrings` | 1574 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Viz29.xcstrings` | 2738 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/VizApp.swift` | 3858 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/VizIcon.swift` | 794 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `Viz/Assets.xcassets/AppIcon.appiconset/Contents.json` | 793 B | tracked repository | moved to `Viz60/VizIcons.xcassets/AppIcon.appiconset/Contents.json` |
| `Viz/Assets.xcassets/AppIcon.appiconset/VIZ · Soft Camera · dark · 1024.png` | 719652 B | tracked repository | moved to `Viz60/VizIcons.xcassets/AppIcon.appiconset/VIZ · Soft Camera · dark · 1024.png` |
| `Viz/Assets.xcassets/AppIcon.appiconset/VIZ · Soft Camera · tinted · 1024.png` | 341853 B | tracked repository | moved to `Viz60/VizIcons.xcassets/AppIcon.appiconset/VIZ · Soft Camera · tinted · 1024.png` |
| `Viz/Assets.xcassets/AppIcon.appiconset/VIZ · Soft Camera · white · 1024.png` | 646694 B | tracked repository | moved to `Viz60/VizIcons.xcassets/AppIcon.appiconset/VIZ · Soft Camera · white · 1024.png` |
| `tests/ColorConsistency.swift` | 2445 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `tests/UIHarness/EditorInteractionUITests.swift` | 70461 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `tests/UIHarness/Host.swift` | 103 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `tests/UIHarness/VizUIHarness.xcodeproj/project.pbxproj` | 15057 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `tests/UIHarness/VizUIHarness.xcodeproj/xcshareddata/xcschemes/VizInteractionUITests.xcscheme` | 3702 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `tests/generate_audio.py` | 2506 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `tests/generate_catalog.py` | 5322 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `tests/generate_stickers.py` | 3754 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `tests/visual_trim_scan.swift` | 1569 B | tracked repository | removed from integration tree; retained in recovery snapshot |
| `tests/visual_trim_trace_summary.py` | 1404 B | tracked repository | removed from integration tree; retained in recovery snapshot |

Local task-owned build cache candidates are `/tmp/Viz103ReleaseDerived` (657 MiB observed before migration), `/tmp/Viz60IsolatedDerived` (1.1 GiB), `/tmp/Viz60HarnessDerived` (117 MiB), `/tmp/Viz103RulerHarnessDerived` (94 MiB), and `/tmp/Viz6021MigrationDerived` (new migration build). Retain them while builds/tests are active; only Xcode-supported scoped cleanup may be considered after preserving results. Unique result bundles and QA evidence remain untouched. Initial free space was approximately 14 GiB; system-managed free space varies.

Scoped local cleanup: `xcodebuild clean` was run against the inactive, task-owned `/tmp/Viz103RulerHarnessDerived` using `tests/Viz60/UIHarness/VizUIHarness.xcodeproj` and the `VizInteractionUITests` scheme. It succeeded; measured directory size declined from approximately 94 MiB to 82 MiB. The retained cache can be rebuilt. No recursive deletion or simulator erasure was used. Available capacity varied from approximately 14 GiB at the start to 12 GiB during the active integration suite, so this is not a measurement of net disk recovery. The previous Release-cache deletion restriction remains respected; `/tmp/Viz103ReleaseDerived` was not removed.

A second scoped Xcode clean targeted only the inactive, task-owned Debug build at `/tmp/Viz60IsolatedDerived`, using the preserved rewrite worktree's `Viz60.xcodeproj` and `Viz60` scheme. The command succeeded and measured directory size decreased from approximately 1.1 GiB to 615 MiB. The active migration build uses `/tmp/Viz6021MigrationDerived` and was not cleaned. Simulator containers, imported media and result bundles were not removed. Free capacity remained approximately 12 GiB during the running suite, so volume-level recovered space cannot be attributed accurately.
