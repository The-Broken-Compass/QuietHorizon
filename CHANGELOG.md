# Changelog

All notable changes to Quiet Horizon. Newest first. The full upstream history is in `CHANGELOG.txt`, which ships with the addon.

## [0.5.42] - beta, Forever and Retail

Upstream released 0.5.2 to 0.5.42 as paired Forever and Retail builds, last shipped in the Broken Compass Composer Recovery collection. This port brings them into the one package.

### Added

- Roleplay Card: an optional public card with a creator-framed portrait, profile tab, private notes and a card library. `/qh card` edits yours, `/qh inspect` reads your target's. Nothing publishes by default.
- Character Exchange (`/qh exchange`): copy or import a card with linked Campfire Tales rumors and an optional dossier (BCP2, BCD1, BCC1 strings).
- Roleplay sessions (`/qh rp`) and the Scene Director (`/qh scene`).
- Photo Studio composition history, group locks, recipes and favourite emotes.
- Cinema workspace (`/bccinema`): local portrait presets, location bookmarks and timed photo cuts. Chronicle (`/bcchronicle`): private encounter history.
- Connected Compass (`/bc`): a shared hub for the installed Broken Compass addons with title search, review shortcuts and a private relationship journal. Shift-right-click any Broken Compass minimap button.
- Quick Access bar: compact, full, single or hidden layouts, sizing, opacity, lock, vertical orientation and combat auto-hide.
- Guided help: in-game lessons (`/qh tutorial`) with search, replay and adjustable text size.
- Profile companions: MyRolePlay and MSP names and status beside TRP3, from that addon's cache only.
- Player docs in the addon folder: `START-HERE.txt`, `REFERENCE.txt`, `ROLEPLAY-CARD.txt` and `COLLECTION-START.txt`.

### Changed

- Book-style windows with right-edge bookmarks; overlapping windows stack properly and resize from the corner.
- Roleplay Cards no longer freeze an exact animation frame. Older cards still read; frozen ones need republishing.
- Forever routes cards by full character name; Retail maps portrait pan and height to the client's own axes.
- `README.txt` and `CHANGELOG.txt` are upstream's again. Where Forever and Retail differ, both versions are in the one file.

### Not yet

- No CurseForge project yet, so a tag only makes a GitHub release.

## [0.5.1] - beta, Forever and Retail

Upstream released this as 0.5.1-forever.1 and 0.5.1-retail.1. The Lua is identical apart from the version and edition, so the two are now one package.

### Added

- Optional links to The Wayward Quill 0.13.2 and Campfire Tales 0.2.13: open a campaign, quest or tale's illustrations straight from either addon. Permissions are checked on every open.
- The shared Broken Compass text editor for QH1 transfers: click and drag selection, scrolling, copy and paste.
- Retail (Midnight 12.1.7) support. `QuietHorizon_Mainline.toc` loads on Retail and `QuietHorizon_Camelot.toc` on Forever; `## X-Edition` sets the edition.
- Release packaging: `.pkgmeta`, a tag-triggered release workflow and a pull request check workflow.

### Changed

- If the client refuses to restore HUD opacity for a moment, Quiet Horizon tries again later. The Default view still restores everything.
- Retail refuses restricted combat data and target identity rather than reading it.
- The version comes from the release tag.
- QA notes moved to `docs/qa/` and no longer ship in the addon folder.
