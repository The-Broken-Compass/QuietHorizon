# Changelog

All notable changes to Quiet Horizon. Newest first. The full upstream history is in `CHANGELOG.txt`, which ships with the addon.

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
