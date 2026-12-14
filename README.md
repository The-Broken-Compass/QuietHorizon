# Quiet Horizon

*A quieter world, an over-the-shoulder camera, and a HUD that returns when needed.*

Quiet Horizon is an immersion and screenshot addon for World of Warcraft. It fades the HUD while you explore, moves the camera over your shoulder, and brings everything back the moment you need it. For roleplay and storytelling it adds a photo studio and an Actor Stage for staging scenes with poses, lights, captions and simple camera tracks.

It only uses the client's own camera settings and frame opacity. It never moves your character, targets, casts or touches quests.

Part of The Broken Compass collection, alongside [Campfire Tales](https://github.com/The-Broken-Compass/CampfireTales) and [The Wayward Quill](https://github.com/The-Broken-Compass/WaywardQuill).

## Game versions

| Flavour | Interface | Status |
| --- | --- | --- |
| WoW: Forever 1.60.1 | 16001 | Supported (alpha) |
| Retail (Midnight 12.1.7) | 120107 | Supported (alpha) |

One download serves both. Each client loads its own TOC: `QuietHorizon_Camelot.toc` on Forever and `QuietHorizon_Mainline.toc` on Retail.

## Install

1. Close WoW, or go back to character select.
2. Extract the zip into `World of Warcraft\_forever_\Interface\AddOns\` (Forever) or `World of Warcraft\_retail_\Interface\AddOns\` (Retail). You should end up with `AddOns\QuietHorizon\` holding both TOC files.
3. Enable Quiet Horizon at character selection and log in.
4. Click the eagle-eye minimap button, or type `/qh`.

When upgrading, overwrite the `QuietHorizon` folder and leave `WTF` alone. Your settings live in `QuietHorizonDB`.

## Slash commands

`/qh` and `/quiethorizon` do the same thing.

| Command | What it does |
| --- | --- |
| `/qh` | Open the settings panel |
| `/qh on`, `/qh toggle` | Turn immersion on, or flip it |
| `/qh off` | Go back to the Default view with the full HUD |
| `/qh explore`, `/qh roleplay`, `/qh adventure` | Switch to that preset |
| `/qh reveal` | Bring the full HUD back for a moment |
| `/qh left`, `/qh right`, `/qh center` | Move the camera over that shoulder, or centre it |
| `/qh cycle` | Cycle through the view modes |
| `/qh photo`, `/qh photo exit` | Open or leave the photo studio |
| `/qh capture` | Take a clean screenshot |
| `/qh stage` | Open the Actor Stage |
| `/qh bars hide`, `/qh bars show` | Hide or show the action bars |
| `/qh graphics on`, `off`, `status` | Control the optional graphics preset |
| `/qh minimap`, `/qh minimapreset` | Show or hide the minimap button, or reset its position |
| `/qh card`, `/qh inspect` | Edit your public Roleplay Card, or inspect your target's |
| `/qh exchange` | Character Exchange: copy or import a card bundle |
| `/qh rp`, `/qh scene` | Roleplay session and Scene Director |
| `/qh default` | Restore normal presentation |
| `/qh tutorial` | Start or resume the guided lessons |
| `/bccinema` | Cinema workspace: portrait presets, location bookmarks, timed photo cuts |
| `/bcchronicle` | Private encounter history |
| `/bc` | Connected Compass hub for the installed Broken Compass addons |
| `/qh help` | List every command |
| `/qh status` | Print the current mode and settings, for bug reports |

The addon folder has `START-HERE.txt` (the lessons in text), `REFERENCE.txt` (full walkthroughs), `ROLEPLAY-CARD.txt` and `COLLECTION-START.txt`.

There are key bindings for toggle, reveal, photo, stage, cycle view and capture under Key Bindings > AddOns.

## Optional addons

All of these are optional. Quiet Horizon works on its own.

- **The Wayward Quill 0.13.2 or later.** Link illustrations to a campaign, quest, scene, encounter or module, and open them from Quill with `/quill horizon`.
- **Campfire Tales 0.2.13 or later.** Link illustrations to a Public, Retelling or Anonymous tale and open them with `/cft horizon`. The permission is checked every time; story text and private notes never cross over.
- **Total RP 3.** Cached RP names show on actor cards.

`README.txt` in the addon folder has the full walkthrough, including the sequencer and photo studio tutorials.

## Reporting a bug

Open an issue with your game client and version, the addon version, steps to reproduce, what you expected and what happened. If there was a Lua error, turn errors on with `/console scriptErrors 1`, `/reload`, and include the first error. `/qh status` output helps too.

Camera, model and viewport behaviour can differ between clients, so say which one you were on.

## For developers

- [CHANGELOG.md](CHANGELOG.md) lists changes by release; `CHANGELOG.txt` is the upstream history that ships with the addon.
- [docs/qa/](docs/qa/) holds the upstream QA notes for each edition.
- `py scripts/check_package.py` lists what a release would ship and checks every file in each TOC exists.
- `## X-Edition` in each TOC sets `Q.edition`. `Q.version` is `@project-version@`, which the packager replaces with the release tag.
- Pushing a `v*` tag builds one zip for both clients and makes a GitHub release. CurseForge upload is switched on once the project exists.
