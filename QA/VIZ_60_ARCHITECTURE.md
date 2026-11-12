# Viz 6 rewrite: first vertical slice

`Viz60.xcodeproj` is a separate app with a separate bundle identifier and data container. It does not call the legacy project, player, audio, or export engine. The old app and saved data remain untouched on their original branch and in the checkpoint tag. This is an early development slice, not a migration or a replacement for the legacy app.

The slice copies an imported Files video into its own temporary sandbox, asynchronously loads video duration and orientation, previews an AVPlayerItem, represents export boundaries as CMTime, and exports an AVAssetExportSession time range. Sliders currently bridge through Double; no frame-accurate multi-track model exists yet. The output is shared via the system share sheet. The DEBUG smoke mode imports an app-container synthetic fixture, chooses 0.5–1.5 s, and copies the export to Documents for inspection. It does not exercise the Files UI.

Next engineering work: define a persistent rational-time project/timeline model; separate import, model, player and export services; build cancellable and generation-safe seek behavior; enforce trim bounds during playback; support Photos and audio; add undo/persistence; then build composition/overlay support and parity tests. Current export has no progress reporting, cancellation, 720p/1080p controls, explicit HDR handling or multi-track support. Import error cleanup and concurrent interactions need hardening. This slice must not be used as production project storage.

MetalPetal is not yet added or used. Its [upstream MIT license](https://github.com/MetalPetal/MetalPetal/blob/master/LICENSE) permits commercial use subject to retaining its copyright and permission notice; verify pinned release, transitive dependencies and bundle notices before integration. Existing third-party and asset obligations are documented in `ASSET_LICENSES.md` and `APP_STORE_RIGHTS_AUDIT.md`; this new target does not bundle the legacy assets.

Historical CoreMedia audio-queue crash: unresolved P0 in Viz 5; no claim is made about its cause or the rewrite's stress behavior.
