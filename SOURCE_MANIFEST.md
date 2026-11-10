# Sanitized source snapshot manifest

Included: current Viz working-tree source, Xcode project, non-secret configuration, dependency declarations, tests, localization, documentation, bundled creative assets, app icons and supplied splash artwork. Third-party LUT redistribution rights remain unconfirmed; review ASSET_LICENSES.md before distribution.

Excluded: previous Git history; all QA screenshot folders and Viz30 recordings/images; personal source videos and photographs; local secrets xcconfig; signing credentials; Xcode user data; caches, build products and temporary exports. Historical QA documentation may refer to excluded screenshots or simulator-only fixtures. README local user paths were redacted. Bundled app icons and splash artwork are user-supplied project resources; commercial rights were not independently verified.

Verification: Debug simulator build succeeded using the existing iPhone 18 Pro simulator and the pre-existing Swift package checkout. Xcode emitted an App Intents metadata-skip notice. A local pattern scan found no private-key markers, GitHub token prefixes, or populated GIPHY/KLIPY/client-secret assignments; this is not a comprehensive secret audit. The snapshot contains no tracked QA screenshots, video files, HEIC photographs, provisioning profiles or local secrets xcconfig. It has one new root commit and no prior history or remote.
