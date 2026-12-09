QUIET HORIZON
Version @project-version@ | WoW Forever (Interface 16001) and Retail (Interface 120107)
================================================


0.5.1 | BROKEN COMPASS COLLECTION CHECKPOINT
- One package for Forever and Retail; same features with client-native API safeguards.
- Shared Broken Compass editor: click/drag selection, 0.5s caret, scroll,
  copy/paste for QH1 transfers. No custom clipboard.
- Optional companion navigation via edition-checked local metadata;
  private/anonymous restrictions checked on each open.
- Deferred restoration of HUD opacity if a temporary client restriction
  refuses restoration; Default remains a recovery path.
- Client-specific model availability, camera CVar support, model effects
  and viewport projection must be tested in the actual client.
- Retail refuses secret/unknown combat data and restricted target identity.
  Unsupported controls fail closed; do not attempt to bypass restrictions.
- Acceptance cases are in docs/qa/ in the source repository.

A lightweight immersion addon for exploration and roleplay. It uses the
client's own camera offset and cosmetic frame opacity; it never controls
movement, targeting, spells, quests, or gameplay actions.

NEW IN 0.5.0 | CINEMATIC WORKBENCH
================================================
The Wayward Quill and Campfire Tales companion integrations continue to work.
Use the versions in this bundle for the updated navigation. Existing scenes, preferences,
pose libraries and RP links remain compatible.

INDEPENDENT SEQUENCER (TRACKS)
1. Open Actor Stage with /qh stage. Use the Director to compose the
   camera, then Tracks. Choose Camera, set time 0, Record / update key.
2. Adjust the camera in Director, return to Tracks and record at 4s.
3. Select Actor 1 in Tracks. Record at 0, then move/pose the first actor
   in Actors or Edit, and record its destination at 2s.
4. Press Play tracks: both tracks are evaluated at their own times.
   The actor arrives at 2s while the camera continues until 4s.
5. Add independent Light, Atmosphere, Caption and Actor 2-8 keys.
   Each track has up to 16 keys, 128 total, over 0-120 seconds.
   Time is absolute, rounded to 0.1s. Re-record an existing time to update.
   First key holds before its time; last key holds after its time.
   Hard cut on a destination key holds the prior value until that time.
   Visibility, animation/pose changes, visual kits and captions are discrete.
   Each actor track is tied to its numbered slot, not a particular identity.
   Record the intended cast before playback; reassigning a slot changes
   which local model follows that track. No spawn/despawn or outfit changes.
6. Go to time or scrub all tracks to inspect the sequence. Play tracks
   shows the editor; Clean playback hides it and plays once fullscreen.
   The Director's Smooth/Linear and Loop settings also apply to Tracks.
   Old Director camera and full-scene keyframes are still available,
   separate from the independent sequencer, not simultaneously played.
   Save the scene to retain both types of timelines.

VIEWPORT HANDLES & SUBJECT TRACKING
- Edit tab displays X (depth), Y (lateral), Z (height), R (yaw) and S
  (scale) handles near the selected local preview model. Hold and drag
  them. X/Y/Z move along projected directions; an axis pointing directly
  into the camera uses a horizontal drag. R and S use horizontal drag.
  Handles are projected using local camera math / native projection where
  available. Alignment is client-dependent; exact numeric sliders and
  panel nudges remain reliable fallbacks. Locked/hidden actors hide handles.
- Lens > Follow selected continuously recenters on a cast member as it
  moves around the local stage. Tune Tracking height, toggle Smooth/Instant,
  or Stop tracking. Camera paths own framing during playback. No live-world
  target tracking, gameplay movement or game-world actor manipulation.
- Quick guide opens a six-page in-game walkthrough; it is hidden during
  clean capture and preview.

COMIC PANELS & TEMPLATES
- Lens provides three independent text panels: Speech, Thought, Narration.
  Enter text, Apply text, choose placement and width, and show/hide or
  clear each panel separately. They appear in clean captures.
- Four built-in composition templates: Portrait study, Two-person
  conversation, Night watch and Hero reveal. Click twice to replace the
  working stage. Self placeholders can be replaced or redressed.
- Save and share custom Template packages in Share. A template preserves
  transforms, effects, props, camera, lights and timelines; non-prop
  actors become the recipient's Self placeholders without outfits.
- Scene and Template export strips local links, cards, comic panels,
  caption tracks, GUIDs and non-prop actor names. The existing QH1 format
  is used. Use 0.5.0 on both ends for timelines and templates; older
  versions may discard new scene fields or reject new package types.

LIVE-WORLD PHOTO STUDIO
- New framing masks: Free, Portrait (4:5), Square, Wide (16:9), Ultra
  (21:9). Existing letterbox can be combined with a mask.
- Thirds, Center, Golden, Safe and 2/3-column comic planning guides.
  Guides disappear in a clean screenshot. Aspect masks are not cropping.
- Additional film looks via the Film button (Sepia, Noir, Dawn, Forest);
  these are cosmetic color tints, not real color grading or shaders.
- Optional authored caption below the subject; review/clear before capture.
- Eight named bookmarks, in addition to three existing composition slots.
  Save zoom, shoulder, cosmetics, framing, guides and caption. Native
  world-camera orbit and tilt cannot be saved by this bookmark system.
- Create a single screenshot via /qh capture or the optional capture
  keybind. No automatic capture loop or movement.

ACCESSIBILITY & IMMERSION
- Optional Smooth shoulder camera eases non-safety transitions; combat
  centering and Default restoration stay immediate when the client permits.
- Optional Travel view adjusts HUD opacity while mounted, swimming or
  using a taxi. Prior base preset returns after travel. Combat safety
  wins over all contexts.
- High-contrast composition guides; Reduce motion disables camera/HUD
  easing and makes staged weather particles static.
- Assign Cycle view modes and Capture clean screenshot in WoW keybinds.
  Existing minimap controls and three profiles + Default remain.
- Active-tab-only list refresh, throttled stage effects/sequencer updates.

QA
See QA-0.5.0.txt for the complete live client acceptance checklist.
Syntax, schema and mocked UI/bridge tests passed. No live client test
has been performed. Rendered effect availability, model projection and
high-resolution/small-window layouts must be checked in-game.

NEW IN 0.4.0 | ROLEPLAY STUDIO
================================================
Quiet Horizon remains standalone. For the full integration, install these
three addon folders beside each other in the same client's Interface/AddOns:
  QuietHorizon          0.5.1 or later
  StorytellersToolkit   Wayward Quill 0.13.2 or later
  CampfireTales         0.2.13 or later
Do not delete SavedVariables. TRP3 is optional and does not require an update.
The earlier compatible Quill and Campfire releases support source browsing
but the included updates also support direct navigation in both directions.

STORY | LINK AN ILLUSTRATION
1. Open /qh stage, then Story. Choose Browse and the source type: Campaign,
   Chapter, Scene, Encounter, Module, Quest, Recap or Campfire.
2. Search the source list, select a saved record, and click Link selected.
3. Compose your illustration in the stage. Use Scenes to name and save it.
   Linking alone does not save the current composition.
4. Return to Story > Linked to see saved illustrations for that source.
   Choose one and load it explicitly. Open source returns to the companion.
5. In Wayward Quill, select a campaign, saved scene, saved encounter, module
   or quest in GM tools, then use Horizon illustrations (or /quill horizon).
   For chapters, use Chapter illustrations in the chapter manager. Horizon
   opens the exact chapter or public recap without advancing play.
   In Campfire, select a saved permitted tale and use its Horizon button
   (or /cft horizon). The stage opens the list of linked illustrations,
   or lets you link a new composition. No scene is loaded automatically.
6. Storyboard lists saved scenes and lets you order them as individual
   visual beats. Load each explicitly. It is not automated quest playback.

Campfire sources appear only if Public, Retelling or Anonymous and not
private. The current permission is checked again when browsing/opening
linked records. Anonymous credit is masked. The stage stores only the
local source ID, not story text, notes or GM-only plot details. Deleting
a source or changing its permission makes the link unavailable. A picture
already composed or captured by you is not erased when permission changes.
Quill links only refer to records in your own local addon database.
No imported scene runs a quest, advances a campaign or transmits anything.
Companion navigation refuses to discard unsaved drafts or dismiss dialogs.
When opening a source from the stage, the current working composition is
retained in memory for the current session. Save it explicitly for persistence
through /reload or logout. Target appearances may need a base-model fallback.

CARDS | OPTIONAL TRP3 IDENTITY
Add an authored character card, chapter/title card, caption or speech-style
overlay. Use a cached local TRP3 identity for Self or the matching currently
targeted player when available; no remote profile requests or edits.
Only name/title characteristics are copied by your explicit action.
Review the card before taking a screenshot. Cards stay local to a saved
composition and are excluded from portable scene exports.

EDIT / EFFECTS / DIRECTOR
- Cast outliner, actor locks, groups, drag/nudge transform controls,
  undo/redo and selected-actor framing. Drag controls manipulate local
  actors from the editor panel; 0.5.0 adds projected local viewport handles.
- Per-actor opacity, desaturation, particle scale and native visual-kit ID
  preview (when supported); native visual IDs must be supplied by you.
- Film tint, native fog where supported, animated 2D weather, aspect masks
  and center/thirds/golden/safe composition guides. These are not shaders,
  world weather changes or actual image cropping.
- Save full-scene keyframes, including actor transforms, lighting,
  appearance/animation switches and captions, as well as camera-only keys.
  Scrub the timeline, set hard cuts, and use clean fullscreen playback.
  Continuous cast transforms interpolate; discrete changes occur at keys.
- Camera roll and wardrobe, camera and lighting preset libraries.

SHARE | COPY/PASTE PACKAGES
Export Scene, Pose, Prop, Camera, Lighting, Wardrobe or Template with a QH1 code.
Select code and manually copy it; recipients paste it into Share, then
click Import code twice. A new named library entry is created, not applied
automatically. Select and apply/load it when ready. Codes have bounded size,
checked integrity, and validated data; checksums are not authentication.
Exports omit source associations, cards/captions, character names and
unit GUIDs. Target/pet references become base-model references if known,
otherwise they are omitted. Self uses the recipient's own character.
No screenshots, private story text, external files or addon messages are
included. Manual sharing is up to you; review what your images depict.

CONTEXTUAL IMMERSION (OPTIONAL, OFF BY DEFAULT)
Settings: contextual views for resting areas/instances, centering on
mount/swim/taxi, a quieter dialogue view, optional zone title, and reduced
HUD animation. Combat and Default retain their existing safety priority.
These settings never control movement, casting or quest actions.

INSTALL
1. Exit WoW or return to the character selection screen.
2. Extract the ZIP so the QuietHorizon folder sits directly inside:
   World of Warcraft\_forever_\Interface\AddOns\ (Forever) or
   World of Warcraft\_retail_\Interface\AddOns\ (Retail)
3. Verify QuietHorizon_Camelot.toc and QuietHorizon_Mainline.toc are
   directly inside that folder. Each client loads its own one.
4. Enable Quiet Horizon in the character selection AddOns list.
5. Log in and click the eagle-eye minimap icon, or use /qh.

MINIMAP LAUNCHER
Quiet Horizon includes a minimap button by default.
Left-click: Open/close settings.
Right-click: Choose Explore, Roleplay, Adventure, Default, Photo Studio or Actor Stage.
Middle-click: Reveal the HUD for 12 seconds.
Drag with the left mouse button to reposition around the minimap.
The icon position and visibility are saved; it remains available in
Default mode and when the HUD is faded.
Use the settings checkbox or /qh minimap to hide/show the icon.
Use /qh minimapreset to show it and reset its position.
The launcher uses the native WoW minimap; certain custom minimap
replacements or unusual shapes may require live compatibility checks.

QUICK MODE SELECTOR
The compact bar at the top of the screen contains four clickable buttons:
Explore | Roleplay | Adventure | Default. The highlighted button shows
the active mode. The bar fades when you are not hovering over it.
Drag the :: handle on the left to move the bar. Its position is saved.
The same four buttons appear in /qh settings; selecting a mode closes
settings to preview the new view immediately. Default restores the
original HUD, camera and graphics without deleting preferences. Selecting a preset
after Default immediately re-enables immersion. Camera restoration during
combat is deferred until combat ends. Default leaves the small selector
available so you can switch back in one click.
To hide/show this selector, use /qh bar or its settings checkbox.
Use /qh barreset to return it to the original position.

PHOTO STUDIO  /  NEW IN 0.2.0
Open the studio via /qh photo, the Photo Studio button in settings,
the minimap right-click menu, or assign the Toggle photo studio keybind.
The normal HUD is visually hidden while the separate studio remains
visible. For a clean capture, the studio panel and composition grid are
hidden automatically before invoking the native Screenshot() API.

CAMERA
- Portrait, Landscape and Detail composition starting points.
- Closer / Farther and native mouse wheel zoom.
- Hold the Orbit and Pitch buttons where supported by the client,
  or drag the in-world camera manually.
- Shoulder offset from -3 to +3; Center and Reset lens controls.
- The studio does not fight external camera addons when detected.

COMPOSITION
- Natural, Amber, Moonlight and Dusk screen tints.
- Adjustable tint strength, vignette and cinematic letterbox.
- Rule-of-thirds composition grid (excluded from the actual screenshot).
- Three save/load slots for zoom, shoulder, overlay and grid settings.
  World camera yaw/pitch and character positions are not saved.

POSE & CAPTURE
- Sit, kneel, dance, wave, salute and laugh trigger real native emotes.
  Other players can see them; there is no forced or frozen animation.
- Capture immediately or with a 3- or 5-second timer, then cancel if needed.
- The built-in screenshot function writes to the game's Screenshots folder.
  Quiet Horizon cannot read its pixels or create a screenshot gallery.
- Esc, Exit Photo or /qh photo restores the HUD and original lens settings
  when permitted. Entering combat, dying, vehicles or changing modes exits
  Photo Studio automatically. An interrupted screenshot is cancelled.
- Hidden UI elements retain their native mouse input. Drag in the visible
  world rather than clicking on the invisible HUD. Some other addons may
  display frames that deliberately ignore UIParent alpha.
- Camera restoration includes zoom and shoulder offset where supported,
  not absolute yaw/pitch or a free camera position. If restoration is
  blocked by combat, camera restoration is deferred.

WHAT PHOTO STUDIO IS NOT
Photo Studio uses supported WoW addon APIs. It does not manipulate the
live actor skeleton, inject models, freeze live animations or time, change
weather, reposition other players or NPCs, replace game assets, or inject
shaders. The screen treatments are cosmetic overlays, not real scene
lighting or color-grading shaders. Unsupported camera operations are
disabled or gracefully declined.

ACTOR STAGE  /  EXPANDED IN 0.5.0
Open /qh stage, the minimap right-click Actor Stage entry, the
Actor Stage button in Photo Studio, or the Toggle actor stage keybind.
Actor Stage is a separate addon-owned ModelScene, not the live world.
Your preview model is automatically added when the stage opens.

CORE STAGE TABS (PLUS SEVEN NEW TABS DESCRIBED ABOVE)
ACTORS
- Up to eight independently controlled local actors and props. Click a
  numbered slot to edit. * = playing, || = frozen, x = hidden, - = empty.
- Add Self, Target, Pet or a creature display ID (not an NPC ID).
- Move each model on three axes, rotate it, scale it, reset its transform.
- Choose a quick animation, or enter an animation ID and variation.
  Set speed and offset, then Apply animation. Freeze actor or Freeze all
  to hold the previews. Play all resumes them.
- Basic camera and lighting shortcuts remain in this tab.

CAST
- Rename, duplicate, hide/show, or remove the selected actor.
- Preview outfit changes with an item ID or item link. Try on is automatic,
  with optional main-hand or off-hand selection for supported weapons.
- Draw/sheathe preview weapons, undress or remove a native equipment slot.
  Up to 20 wardrobe operations per actor are saved and replayed with scenes.
- Displays the actor source and native model file ID, when exposed.
- Gear, skin, race and equipment compatibility depend on the native model.
  None of these operations changes what anybody is actually wearing.

POSES
- Search the supplied named animation IDs by name or number. Toggle the
  list between All, Saved, and Built-in. Select a row and Apply selected pose.
  These are common animation IDs, not a guarantee that every model has them.
- For a custom pose, return to Actors, set animation/variation/speed/offset,
  click Apply animation, and freeze if desired. Return to Poses, name it,
  and click Save pose. It is available after a normal reload/logout.
- The library remembers the chosen starting animation offset and pause
  state, not the exact elapsed frame when Freeze was clicked.
  To reproduce a precise pose, adjust the starting offset before saving.
- Raw animation IDs remain available in Actors even if not listed.

PROPS
- Enter a creature display ID, a native model file ID, or an existing native
  M2 model path in World, Item, Creature or Character. Use the matching Add
  button. File and path sources are client-dependent.
- Props can be furniture, objects, standalone weapons or creatures. Use
  Actors to place, rotate, scale and animate a selected prop.
- Optional prop name plus Save selected prop stores a favorite with its
  placement and pose. Choose a favorite and Add favorite to add it again.
- This is an ID/path loader and personal favorites library, not a catalog
  of every model file in the client. No asset extraction or modified files.

SCENES
- Enter a name and Save scene. This captures the eight slots, sources,
  transforms, poses, visibility, outfit edits, camera, light, backdrop,
  keyframes and playback settings. Use the same name to update a save.
- Click an entry, then Load selected twice to replace the current stage.
  Delete also requires two clicks. New empty scene clears the current
  composition without deleting saved scenes (two clicks).
- Self uses the current player appearance. A target or pet is restored
  only when its saved identity is still the accessible unit; otherwise
  the stored native base model file is tried. This can lose appearance
  details such as gear, customization and texture variants. If that
  fails, the actor is skipped. The count is reported after loading.
- 40 saved scenes, 40 poses and 40 favorite props. The addon stores data
  in QuietHorizonDB, with no external access. Do not delete SavedVariables
  if upgrading. Save explicitly before closing; unsaved actors are released.

LIGHTING
- Neutral, Amber, Moon and Black starting presets. Adjust key-light
  azimuth/elevation, ambient contribution, key intensity and RGB color.
- Can disable the native stage light. All effects are local to ModelScene.

BACKDROPS
- Five original illustrated textures: Studio, Forest, Twilight, Hall, Stars.
- Black and green-screen backgrounds. Use green screen for external
  compositing, if desired. Native Interface texture paths can be used as
  a custom backdrop if the corresponding file is available to the client.
- RGB tint controls affect textured backgrounds. These are two-dimensional
  images, not traversable Azeroth environments.

DIRECTOR
- Camera orbit, elevation, distance, aim height, field of view and pan.
- Set a camera composition, enter travel time and + Record a key.
  Change camera composition, enter destination travel time, record again.
  The first key is the start; each later key's time is the transition
  from the previous key. Up to 12 keys, 0 (cut) to 30 seconds per transition.
- Select a key: Go to, Update with the current camera, Remove, Move up/down.
  Clear requires two clicks. Linear or Smooth interpolation; Loop restarts
  at the first key when the last key completes. Play/Stop show the controls.
- Clean preview plays once fullscreen with controls hidden and restores
  the editor on completion; click the stage to stop. Actor animations
  already playing continue during camera paths. The director can also interpolate full-scene keys (see above); it does
  not record video. Use the separate Tracks tab for independently
  timed actor and camera tracks.

FIRST COMPOSITION WALKTHROUGH
1. Open /qh stage. Add a second actor using Target, or duplicate Self in Cast.
2. Select its slot in Actors and move it to one side; rotate it to face the
   first actor. Use Poses to find a pose, then adjust its animation offset
   and Freeze actor in Actors. Repeat for the first actor.
3. Pick a backdrop and lighting, and add props if you know their model IDs.
4. Use Director to frame the shot. Record two keys if you want a camera move.
5. Scenes > name > Save scene. Use Capture clean stage to take a native
   screenshot (all editor controls hidden until capture finishes).
6. Exit to live-world Photo Studio when you want actual scenery in Azeroth.

LIMITS AND RECOVERY
- The stage manipulates preview models, not live players/NPCs, skeletal
  bones, fingers, facial joints, terrain, weather or time. No game files
  or graphics hooks are modified. Manual per-bone posing is not exposed.
- Close stage, Esc, changing mode, combat, zoning and logout stop playback,
  cancel capture, resume and release every local model.
- Client methods are feature-detected. A model can refuse an animation,
  item, texture or load request. Some unsupported native operations may
  have no visible effect rather than reporting a precise error.
- Screenshot capture uses the game's normal Screenshots folder. Other
  addons with topmost overlays may still appear; dismiss them beforehand.

LIVE CHECKLIST
All Lua syntax and automated mock API/UI checks passed. There has not been
a live test in each client. Verify:
1. /qh stage loads your character, camera, textures and the fifteen tabs.
2. Add target/pet/display/model-file/path sources; check refusal messages
   for inaccessible models. Duplicate, rename, hide, show, and transform.
3. Preview a known compatible item, remove a slot and draw a weapon.
4. Search, apply and save a pose; reload and apply it to another actor.
5. Save a favorite prop and reload it; verify appearance and placement.
6. Adjust light/color/backdrop; test every supplied texture and green screen.
7. Record at least two director keys with different angle/FOV. Test
   linear/smooth, loop, clean preview and completion/stop.
8. Save the scene, close, reopen and load it; test changed target fallback.
9. Capture screenshot from a non-Actors tab and check controls are absent.
10. Enter combat or select Default; confirm release and regular UI restoration.
11. Link Quill/Campfire records, save a scene and reopen from each companion.
12. Change a Campfire source to Private and check that its link is unavailable.
13. Try cached TRP3 cards, all new edit/effect controls, full-scene keys,
    storyboard ordering and copy/paste packages between characters.
If a native operation fails, report client build, source ID, tab, action,
and exact status or Lua error.

FIRST FIVE MINUTES
Explore is the default. Scroll the camera in to a comfortable third-person
distance. The shoulder offset eases to zero near first person automatically.
Use /qh left or /qh right to switch the offset direction, or move the slider.
The quest tracker fades to 13% of its original opacity outside combat.
Mouse over it, the minimap, or utility menus to bring them back temporarily.
Chat remains at its normal opacity. Explore dims the action bars and XP
strip to 18%; Roleplay hides them completely outside combat.
Close the settings window to preview the HUD fading.

PRESETS
Explore   : balanced shoulder view, subtle quest tracker, full chat, 18% bars.
Roleplay  : more pronounced offset, reduced peripheral HUD, full chat,
            0% bars, XP and bar artwork outside combat.
Adventure : modest offset, readable tracker and full map/chat/bars.

Existing 0.1.0/0.1.1 preferences are retained. Click a preset again to use
the updated bar opacity, or use the slider to choose your own value.

ACTION BAR CLEANUP
Open /qh, set Action bars and XP opacity to 0%, and close settings.
Alternatively, click Roleplay or use /qh bars hide while immersion is
active. This controls the visual alpha of the standard main action bar,
additional action bars, pet/stance bars, their decorative end caps and
the XP/reputation tracking strip where those frames exist.
Hover any recognized bar to reveal the entire bar group immediately.
Combat, vehicles, override bars, settings and /qh reveal restore visibility.
Hidden bars remain bound to keys and still receive mouse input; the addon
never changes secure visibility, action buttons or mouse bindings.
Custom action bar addons may not be covered. Default restores the
original alpha. If the client rejects an alpha write, the frame is left
alone rather than forcing unsupported UI changes.

NATIVE GRAPHICS
The Enhanced graphics checkbox is optional and off by default.
Enable it with /qh graphics on while an immersion mode is active.
It uses supported client CVars for ambient occlusion, sun shafts, soft
shadows, screen-space effects, filtering and built-in sharpening.
It does not load custom shaders, inject DLLs, modify game files, force a
graphics engine restart, or set aggressive render scale/water levels.
Existing higher quality settings are kept; unavailable CVars are skipped.
Some settings may be ignored or overridden by the engine, GPU or native
graphics menus. The effect can reduce FPS; toggle it off if needed.
The original values are saved before adjustment and restored by
Default, /qh graphics off, or a normal logout. If you choose an immersion
mode later, your saved Enhanced graphics preference applies again.
Changes during combat wait until combat ends. Manual changes made while
the preset is active are respected on restoration.


Camera and HUD are independent. Turn off the shoulder camera if you only
want a cleaner UI. Camera offset centers on mounts, taxis, vehicle/ghost
states and (by default) in combat. Mouse-wheel zoom is never overwritten.
Full opacity is restored during combat, when interacting with NPCs or loot,
in settings/Edit Mode and during the manual reveal. It returns to the
original frame opacity, respecting UI settings that existed before the addon.

COMMANDS
/qh                 Open settings.
/qh on              Enable immersion.
/qh off             Disable and restore original settings (exit combat if needed).
/qh toggle          Switch immersion on/off.
/qh reveal          Restore the HUD for 12 seconds.
/qh left            Select negative shoulder offset.
/qh right           Select positive shoulder offset.
/qh center          Center the shoulder offset.
/qh explore         Explore preset.
/qh roleplay        Roleplay preset.
/qh adventure       Adventure preset.
/qh default         Restore the original WoW view.
/qh bar             Toggle the quick mode bar.
/qh barreset        Return the quick mode bar to its starting position.
/qh bars hide       Set action bar/XP opacity to zero.
/qh bars show       Return action bar/XP opacity to full.
/qh graphics on     Enable enhanced native graphics.
/qh graphics off    Restore previous graphics settings.
/qh graphics status Report graphics adjustment availability.
/qh minimap         Toggle minimap icon.
/qh minimapreset    Show the icon and restore its starting position.
/qh photo           Enter or leave Photo Studio.
/qh photo exit      Emergency exit from Photo Studio.
/qh stage           Enter or leave Actor Stage.
/qh status          Show support or conflict status.
/qh help            List commands.

KEYBINDS
In the WoW Keybindings menu, find Quiet Horizon under AddOns and assign
Toggle immersion, Reveal full HUD, Toggle photo studio and Toggle actor stage. No default
keys are overwritten.

CAMERA TROUBLESHOOTING
- Use /qh status to check whether the shoulder CVar is available.
- WoW's camera accessibility settings (keep character centered, reduce
  unexpected movement) can override the effect. Change these manually
  only if you are comfortable; Quiet Horizon will never override them.
- Different character models or mounts may display the offset differently.
  Adjust the slider by eye and use /qh center if disorienting.
- DynamicCam, ForeverCam and ControllerCam may conflict. Quiet Horizon
  leaves camera control to these addons if present. HUD features can
  still be used independently. Other camera mods should also be disabled
  when testing camera control.
- If another addon changes a managed HUD frame's alpha, Quiet Horizon
  stops managing that frame for the session rather than repeatedly
  overwriting it.

RESTORE / UNINSTALL
Use /qh off while out of combat, then /reload. Verify /qh graphics status
reports restored graphics before uninstalling. Quit the game and delete
the QuietHorizon addon folder if desired. This matters because camera
CVars are persistent. The addon's preferences are account-wide.
If a client rejects a CVar or alpha write, the addon attempts recovery
when possible and reports camera failures in /qh status.

TEST STATUS
Lua syntax, XML well-formedness and offline mocked behavioral tests pass.
Live testing in Forever and Retail is still required (camera appearance, gamepad,
protected frame alpha, actual keybindings, native graphics effects and FPS, interaction with third-party
UI, and accessibility options). This is a first playable prototype, not
a claim of verified in-game compatibility.

SUGGESTED IN-GAME CHECK
[ ] Log in; settings open and sliders work.
[ ] Camera offset appears at a typical third-person zoom.
[ ] First person recenters; wheel zoom still works.
[ ] Quest tracker fades and reveals on hover.
[ ] Speak to an NPC; normal UI returns.
[ ] Start combat; HUD returns and camera centers.
[ ] End combat; immersion returns.
[ ] Enter Edit Mode and leave it.
[ ] /qh off and /reload; normal camera and HUD remain.
[ ] Assign keybindings and verify both commands.
[ ] Click all four modes in the bar and settings; confirm active highlight.
[ ] Drag the bar, reload and verify position is preserved.
[ ] Hide and show the bar. Select Default in combat and verify recovery.

[ ] Click Roleplay; check action bars, end caps and XP strip disappear.
[ ] Hover the invisible bar area and enter combat; confirm full visibility.
[ ] Toggle enhanced graphics while out of combat, compare FPS and visuals.
[ ] Click Default and confirm the original graphics settings return.

[ ] Verify minimap icon is visible in each client with no other addons.
[ ] Verify left/right/middle clicks, tooltip and drag, then reload.
[ ] Verify minimap icon remains accessible with minimap opacity reduced.
[ ] Verify Enhanced graphics and Minimap button checkboxes both work.

PHOTO STUDIO QA
[ ] Open via minimap menu; normal HUD disappears and studio stays visible.
[ ] Try camera presets, shoulder and hold-to-orbit/pitch controls.
[ ] Confirm camera releases when mouse leaves a held control.
[ ] Try all native emote buttons in a safe, appropriate area.
[ ] Adjust overlays and verify they don't block mouse camera control.
[ ] Save and reload composition settings, including after /reload.
[ ] Capture with a timer; compare the file in the Screenshots folder.
[ ] Verify screenshot has overlays but no studio controls or grid.
[ ] Cancel countdown; no screenshot is requested.
[ ] Exit normally, using Escape, and during a combat transition.
[ ] Confirm minimap/quick selector, original lens and normal HUD return.
