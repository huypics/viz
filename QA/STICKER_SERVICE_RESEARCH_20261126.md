# Sticker service review — 26 November 2026

The existing iOS Emoji / personal sticker picker stays available offline.

## GIPHY

- The official API describes a library of millions of GIFs and stickers (combined), with dedicated sticker search and trending endpoints.
- Its `sticker_layering` rendition bundle explicitly supports photo/video editing. Use a small transparent preview, then the original GIF/WebP for the selected canvas layer. Viz already renders animated transparent GIF overlays.
- A separate iOS application API key is required. Beta keys allow 100 requests/hour. Production requires an application review and pricing discussion; it must not be described as an unlimited, permanently free service.
- Display the official Powered by GIPHY attribution mark. Keep results in their original order in a separate GIPHY tab; do not mix its grid with iOS emoji or another provider.
- Current guidelines prohibit caching API responses/media and storing media copies. Persistent editable projects need confirmation from the provider about retaining selected assets. Do not silently treat GIPHY media as CC0 or implement a bulk downloader.
- Proposed UI, once configured: `Emoji | GIPHY`, native emoji on the first tab; search, trending grid and pagination on the second. No extra home-screen control.
- No key was found in this checkout. No live GIPHY service is enabled and no account or agreement was created during this review.

Sources:
- https://developers.giphy.com/docs/api/quick-start-guide/
- https://developers.giphy.com/docs/ (rendition bundle `sticker_layering`; prohibited integration practices)
- https://support.giphy.com/hc/en-us/articles/360028134111-GIPHY-API-Terms-of-Service

## KLIPY alternative

KLIPY's own repository specifically claims **millions of stickers**, rather than only a combined GIF/sticker count. It offers sticker search, trending and pagination. Testing mode has 100 requests/hour; production access requires approval. Standard integration forbids a partner media cache and requires direct loading from returned URLs. A persistent video editor integration therefore also needs provider approval for asset retention. Existing legacy `KLIPY_APP_KEY` placeholders are empty and are not wired to the Viz 6 target.

- https://github.com/KLIPY-com/Klipy-GIF-API/blob/main/readme.md
- https://docs.klipy.com/stickers-api

## Excluded

Tenor stopped accepting new integrations on 13 January 2026 and shut down its API on 30 June 2026. It is not a viable new provider.

- https://support.google.com/tenor/answer/10455265
