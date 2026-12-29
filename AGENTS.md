# EzCinematic

Instructions for any AI coding agent (and a good read for humans) working on this repo. This is the single source: `CLAUDE.md` and `GEMINI.md` only import it, so edit this file, not those.

EzCinematic is a World of Warcraft addon for **WoW Forever**: one key hides the interface and names, raises the graphics, fades to a cinematic sound mix and applies camera options, then puts everything back exactly. AFK mode, a Fishing scene and a Flight scene turn it on by themselves. Plain Lua 5.1, no libraries, no build step. `README.md` describes what it does for players.

## Check your work

- `luacheck .` from the repo root must report no warnings. When you use a new WoW global, add it to `.luacheckrc` (`read_globals`, or `globals` if the addon writes it); don't silence warnings inline.
- `lua tests/smoke.lua` from the repo root (Lua 5.1) loads the whole addon on a stubbed game API and plays AFK mode and the scenes through. Add checks there when you change behaviour, and stub any new API you call.
- CI runs both on every pull request. `git config core.hooksPath .githooks` runs luacheck before each commit.
- An agent can't run the game, and the stubs only prove the logic. Never claim something works in-game unless a person tried it. Say in the pull request what was tested in the client and what wasn't.
- To try it: put the repo folder, named `EzCinematic`, in the client's `Interface\AddOns\` and type `/reload`. A file newly added to the TOC needs a full client restart.

## Files

Loaded in this order by `EzCinematic.toc`; a new file must be added there.

| File | What's in it |
|---|---|
| `Data.lua` | CVar lists, defaults, slider ranges, timings, styles, binding labels |
| `Core.lua` | Enter/exit, snapshots, graphics, camera CVars, sound fade, secure buttons, `/cine` |
| `ZoneText.lua` | Place names at the top of the screen |
| `Controls.lua` | Camera controls panel used in cinematic mode |
| `Card.lua` | The small card at the bottom, shared by AFK mode and the scenes |
| `Motion.lua` | Slow camera turn and pull back, shared by AFK mode and flights |
| `AFK.lua` | AFK mode |
| `Fishing.lua` | Fishing scene (needs EzFishing) |
| `Flight.lua` | Flight scene |
| `Settings.lua` | Options page |
| `Bindings.xml` | Key bindings |

## Code conventions

- Files share state through the addon namespace: `local _, ns = ...`. Don't add globals.
- Numbers, CVar names and styles live in `Data.lua`, not in the logic.
- Match the code around you: small local functions, and comments that say why, not what.
- An option needs a default in `ns.DEFAULTS` and a control in `Settings.lua`. New scenes are off by default. Saved variables hold players' real settings, so don't rename or repurpose a key without migrating it at load.
- Text players see is short and plain.

## The promise: everything comes back

This is the rule that matters most here. Whatever cinematic mode changes, the player gets back exactly as it was, however it ends: key, Esc, combat, an error, a `/reload` or a disconnect.

- Before changing a CVar, remember its value in saved variables (`db.saved`, `db.camSaved` for the camera, `db.fadeTo` while volumes fade). The login code restores from there.
- Camera movement has no "undo", so it is counted (`db.camYaw`, `db.camPulled`, `db.camFrom`, `db.fishYaw`) and turned back, also after a `/reload`.
- Skip CVars this client doesn't have (`GetCVar` returns nil).
- Graphics are raise-only: a player's higher setting stays.

## WoW Forever rules

Forever runs the modern (Mainline 12.x) API with classic content, interface `16001`. Don't trust memory of the old Classic API: check a function in Blizzard's UI source, https://github.com/Gethe/wow-ui-source, branch `forever`.

- **Combat lockdown.** Secure buttons, override bindings and nameplate CVars can't change in combat. Enter and exit only out of combat; `pendingExit` waits for `PLAYER_REGEN_ENABLED`. `PLAYER_REGEN_DISABLED` fires just before the lockdown, so that is the last chance to restore.
- **Protected actions.** Clearing the target needs a real key press through a `SecureActionButtonTemplate` button (`EzCinematicButton`, `EzCinematicEscButton`). Plain `/cine` can't do it and hints at Esc.
- **Chat** can only be sent from a real press, and not while `C_ChatInfo.InChatMessagingLockdown()` is true.
- **Secret values.** Names, unit info and more can come back "secret" in combat or instances, and comparing or doing math on one raises an error. Test with `issecretvalue` first.
- **Hidden interface.** `SetUIVisibility(false)` draws only WorldFrame's tree. Any frame meant to show in cinematic mode must go through `ns.OnWorld(frame)`; a parentless frame never shows.

## Design notes

### Names and graphics
- `ns.HIDE_CVARS` never includes the player's own name. Other players' names follow `db.hidePlayerNames` (`ns.PLAYER_NAME_CVARS`).
- `ns.GRAPHICS_CVARS` are fixed; `ns.GRAPHICS_OPTIONS` (clutter, terrain, reflections) are tunable. The defaults are safe for 8 GB of video memory.
- **Never touch farclip, horizon, doodad or LOD CVars.** They reload the world, which blinks the screen on every toggle. A "Far scenery" boost was tried and dropped for that.

### Sound
- The mix is EzSoundMixer's "Music focus" when `db.useMixer` is on and that addon is loaded: its saved copy (`EzSoundMixerDB.presets`), else `ns.MIXER_DEFAULT` unless the player deleted the preset there (`EzSoundMixerDB.hidden`). `ns.MIXER_DEFAULT` is a copy of that addon's default and must match it. Otherwise the options sliders `db.volMaster` … `db.volDialog` apply (percent, 0 = channel off). Nothing changes when `db.changeSound` is off, and `db.muteMusic` goes on top.
- Volumes fade over `db.fadeTime` seconds.
- **While EzFishing is fishing, never write a sound CVar**, not even with its current value: EzFishing takes any change during its own mix as the player's new setting. `Enter(quiet, keepSound)` with `db.keepSound` neither saves nor fades sound, and `UpdateSound` and `Restore` skip it. The smoke test checks this.

### Camera options
- They set Blizzard's ActionCam `test_` CVars while cinematic mode or the preview (`db.cameraPreview`, `/cine camera`) is on. Options left at 0 set nothing.
- `db.cameraHead` (0–3) sets the head movement strength, plus `ns.CAMERA_FOLLOW`: with the game's own values the camera barely moves when zoomed out.
- `db.cameraSide` is the shoulder offset in yards.
- `db.cameraTilt` (Frame height) sets dynamic pitch and its pads, capped at `ns.CAMERA_PAD_MAX` 0.99, because 1.00 gives no tilt at all. It also sets `ns.CAMERA_PIVOT` to 0, so the camera tilts in place at the ground.
- With any of them in use, `ns.CAMERA_FREE` turns off two Motion Sickness CVars. `CameraKeepCharacterCentered` is on by default and cancels the offset and the head tracking.
- The game's experimental-CVar warning is invisible while the interface is hidden, so the preview is where players see it.

### Camera controls panel
- `EZCINEMATIC_CAMERA` or `/cine adjust` opens `EzCinematicControls`, with rows from `ns.CAMERA_OPTIONS` (also used by the options sliders). Never in combat. Outside cinematic mode it turns the preview on and off by itself (`ourPreview`).
- While open, `ns.CONTROLS.keys` are override-bound to the plain button `EzCinematicControlsKeys`. A held Left or Right repeats.
- It fades when idle and hides on `SCREENSHOT_STARTED`. Esc, the X, the key again, `Restore` and combat all close it through `ns.CloseControls`.

### Combat
- Combat ends cinematic mode unless `db.epicBattle` is on. AFK mode and both scenes always end (`db.afkMode`, `db.fishMode`, `db.flightMode`).

### Scenes: shared rules
- Each scene starts with `ns.EnterCinematic()` and leaves alone a cinematic mode the player turned on by hand.
- If it ends some other way while its cause is still there (still AFK, fishing or flying), it is `dismissed` and doesn't come back until that cause is over. `Restore` calls `ns.StopAfk`, `ns.StopFishScene` and `ns.StopFlightScene` last, so the interface is back whatever happens there.
- Cards come from `ns.NewCard(name)` (`SetLines`, `Open`, `Close`, optional `Refresh`) and hide themselves for screenshots.

### Camera movement (`Motion.lua`)
- The turn is `FlipCameraYaw` each frame. If the game blocks it, `MoveViewLeftStart` takes over and can't be turned back.
- The pull back steps `CameraZoomOut` and `CameraZoomIn` from the starting zoom and never goes nearer than that. First person is left alone.
- **No upward tilt with `MoveViewUp`/`MoveViewDown`.** Looking up swings the camera down to the ground, and with dynamic pitch the game slides it into the character's feet. The angle can't be read either, so it drifts. v1.9.0 did this and it was replaced.

### AFK mode
- `PLAYER_FLAGS_CHANGED` → `IsChatAFK()` (`UnitIsAFK` is secret in a chat lockdown) → after `ns.AFK.delay`, if still away, out of combat, not typing, and none of `db.afkSkipInstance`, `afkSkipGroup` or `afkSkipResting` applies.
- `EzCinematicAfkCatcher` takes the first key, click or wheel. Modifiers and the screenshot key pass through. It is removed before cinematic mode is restored, so keys always work again, and the AFK flag is cleared from that same press.

### Fishing scene
- Follows `EzFishingAPI` (EzFishing v1.1.0 or later), registered at `PLAYER_LOGIN`. The options section shows only when it exists.
- No key catcher and no full turn: the Cast/Hook key and the double right-click must reach EzFishing. The camera only sways by `db.fishSway` degrees. The top speed is the same at any size, so a wider sway isn't a faster one.
- It ends on "stop", `PLAYER_STARTED_MOVING` or combat, and the next cast restarts it.

### Flight scene
- `hooksecurefunc("TakeTaxiNode")` gives the route, since both Forever flight windows call it. `PLAYER_CONTROL_LOST` plus `UnitOnTaxi`, tried a few times, is the take-off.
- The game has no flight-time API, so each route's time is learned (`db.flightTimes["From>To"]`), also with the scene off.
- After a `/reload` in the air, the login restore ends the scene and it restarts from `db.flightRoute` and `db.flightStart`.

## Untested in-game

- Frame height: whether 100% is the strongest tilt or, as DynamicCam's texts suggest, the weakest.
- Whether `GetCameraZoom()` counts a wall in the way.
- Fishing: whether hiding nameplates hides the bobber's soft-target icon, and whether `PLAYER_STARTED_MOVING` fires when turning in place.
- Flight: whether the taxi's camera follow fights `FlipCameraYaw`, `UnitOnTaxi` timing at `PLAYER_CONTROL_LOST`, and node names on Forever's flight map.
- AFK: whether the camera's turn survives a `/reload`, and whether the key catcher beats Esc's override binding.

## Commits and pull requests

- Conventional Commits (`feat:`, `fix:`, `docs:`, `refactor:` …), with a body that says why.
- One topic per pull request. Leave unrelated code alone.
- Describe what changes for the player and what was tested in-game. Screenshots help for anything visible.
- Update this file when a change makes it wrong, and `README.md` when players would notice the change.
- Leave the version, tags and releases to the maintainer. `CHANGELOG.md` is written for players at release time.
- A new dev-only file goes in `.pkgmeta` `ignore`, so it isn't shipped to players.
