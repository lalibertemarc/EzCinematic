# EzCinematic

## v1.9.1

- **AFK mode and Flight scene: a better camera.** The camera could end up inside your character, staring at the sky. It now turns slowly around you while it **pulls back** to show the place, then eases in again, and it never comes closer than you left it. If you were zoomed in close, it eases out to a proper distance first. Coming back still puts your zoom and view back as they were.
  - **Camera pull back** (80% of your own distance by default, up to 200%, Off keeps your zoom) replaces **Camera tilt** and **Camera zoom** on the options page. If you had the zoom off, the pull back starts off too.
- **Frame height:** the camera no longer slides into your character's feet when it touches the ground.

## v1.9.0

- New **AFK mode** (off by default: turn it on under **AFK mode** on the options page, or type `/cine afk on`). When you go AFK, with `/afk` or after the game's idle timer, cinematic mode turns on by itself: the interface and names step aside, the music comes forward and the camera turns slowly around your character. A small card at the bottom of the screen shows your name, level, race, class and guild, where you are, how long you've been away and the time.
  - **Coming back:** press any key, click or turn the mouse wheel. Everything comes back exactly as you had it, your AFK is cleared, and the camera is back where you left it. That first press only wakes you, so W won't walk you off. Alt (for Alt+Tab) and your screenshot key don't wake you, so you can take screenshots while away; the card hides itself for the shot.
  - **Combat** always ends AFK mode, even with Epic battle on.
  - If you already turned cinematic mode on yourself, AFK mode leaves it alone, and coming back doesn't turn it off.
  - **Camera turn:** how long the camera takes to go once around you (90 seconds by default, Off keeps it still).
  - **Camera tilt:** while it turns, the camera slowly rises from your own view toward the horizon and the sky, then settles back, never looking further down than you left it (12° by default, up to 30°, Off keeps it level). **Camera zoom:** it also eases in toward you and back out (30% by default, Off keeps your zoom). Both move at the same gentle speed whatever their size: a bigger tilt or zoom just takes longer. Coming back puts your zoom back exactly and eases the tilt back to where it was.
  - **Show who's away** turns the card off.
  - Want it only some of the time? Tick **Not in dungeons or raids**, **Not in a group** or **Not in inns or cities**, and you stay a plain AFK there.
  - Type `/cine afk test` to try it without going AFK.
  - Your target can't be cleared for you while you're away, so its name stays on screen.
- New **Fishing scene** for **EzFishing** users (off by default: turn it on under **Fishing scene** on the options page, or type `/cine fish on`). Your cast hides the interface, names and nameplates and raises the graphics, leaving just you, the water and the bobber.
  - Your **Cast/Hook key** and double right-click work as usual, and EzFishing's fishing sound (loud splashes) stays exactly as you set it there.
  - **Camera sway:** the camera drifts slowly left and right of the view you framed, so the bobber stays in sight (15° by default, up to 45°, Off keeps it still). It always moves at the same gentle speed: a wider sway just takes longer to go across. When the scene ends it's back exactly where you framed it.
  - It ends when you walk off, when you stop fishing, or when combat starts (even with Epic battle on); your next cast brings it back. Pressed your cinematic key or Esc to leave? It stays off until you're done fishing.
  - **Show your catch:** a small card at the bottom of the screen shows where you're fishing, your catches this session, the last one and your lure's time left, and says when the lure runs out. It hides itself while a screenshot is taken.
- New **Flight scene** (off by default: turn it on under **Flight scene** on the options page, or type `/cine flight on`). Take a flight path and cinematic mode turns on by itself: the interface and names step aside, the sound fades to your cinematic mix, and the camera moves slowly around you just as in AFK mode (the same **Camera turn**, **tilt** and **zoom** settings). Landing brings everything back, camera included.
  - **Show where you're flying:** a small card at the bottom shows where you're flying to and from, and the time left. Each route's time is learned the first time you fly it; until then it shows how long you've been in the air.
  - Your cinematic key or Esc leaves sooner; it then stays off until you land. Combat ends it too, even with Epic battle on. A `/reload` in the air picks the flight back up.
- Turning cinematic mode on yourself while EzFishing's fishing sound is on now leaves the volumes to EzFishing. Before, your normal volumes could be lost when both ended.

## v1.8.0

- New **Show place names** option (on by default, thanks for the idea!): in cinematic mode, the zone or area you walk or fly into now fades in softly at the top of the screen, then fades away after a few seconds so your shot is clean again. Turn it off on the options page or with `/cine zone off`.
- New **Camera** options: the camera no longer has to stay fixed at standing height.
  - **Follow your character:** the camera follows your character's head, so it comes down with you when you sit, kneel or lie down, even zoomed out.
  - **Side offset:** moves the camera sideways so your character stands off the middle of the shot.
  - **Frame height:** tilts the view so your character sits higher or lower in the frame.
  - **Try the camera now** (or `/cine camera`): see the camera options right away, without cinematic mode, while you move the sliders. Untick it to get your own camera back.
  - **Camera controls**, right in cinematic mode: bind a key to **Camera controls** (Key Bindings > EzCinematic) or type `/cine adjust`, and a small panel lets you tune all three for each shot without leaving. **Up/Down** pick an option, **Left/Right** change it (hold to keep going), **Backspace** turns it off, **Esc**, the **X** or the key again closes it. You can also click the arrows or use the mouse wheel over an option. With your interface shown, the same key opens it with the camera preview on, to set up a shot before you go cinematic. The panel fades out a few seconds after your last change and hides itself when you take a screenshot; the keys keep working, and the next one brings it back. Your changes are kept as your camera options.
- All three are off by default and apply while cinematic mode is on (or while you try them). Your own camera comes back afterwards. While one is used, the game's **Keep Character Centered** (Accessibility > Motion Sickness) is set aside, since it blocks them. They use the game's experimental camera settings, so the first time, the game asks you to accept them: click **Accept**.

## v1.7.2

- Friendly NPC names (the grey ones, like guards) and friendly players' nameplates now hide in cinematic mode too.

## v1.7.1

- Fixed "EzCinematic has been blocked from an action only available to the Blizzard UI" when opening or searching the game's Options. The volume options no longer grey out; their tooltips say which option they need instead.

## v1.7.0

- New volume sliders on the options page: set the cinematic mix yourself (master, music, effects, ambience and dialog), no EzSoundMixer needed. Slide one to 0 to turn that sound off. The defaults are the same mix as before. If you have EzSoundMixer, its Music focus preset is still used unless you untick **Use EzSoundMixer's Music focus**.
- New **Mute music** option: no music while cinematic mode is on, for your own soundtrack or a quiet scene. Also `/cine mute`, which works while cinematic mode is on.
- New **Change volumes** option: untick it to keep your own volumes in cinematic mode.

## v1.6.1

- Listed under **Audio & Video** in the game's AddOns list.

## v1.6.0

- New **Epic battle** option (off by default): cinematic mode stays on when combat starts, so you can film your fights or grab battle screenshots without the interface. Find it on the options page or type `/cine epic on`. If you turn cinematic mode off during a fight, your names, nameplates and graphics come back when combat ends (the game locks them during a fight); press Alt+Z to see your interface right away.

## v1.5.0

- The volume change now fades smoothly instead of switching at once: the music swells in when cinematic mode turns on and settles back to your own volumes when it turns off. Set how long it takes (0 to 6 seconds, 2 by default, 0 for the old instant switch) under **Volume fade** on the options page.
- New **Hide player names** option: turn it off to keep other players' names on screen in cinematic mode, for group shots or role-play scenes. NPC, pet and creature names are still hidden.

## v1.4.3

- Cinematic mode now also hides the names of pets, minions, guardians, totems and critters (yours included). They come back with everything else when you turn it off.

## v1.4.2

- Cinematic mode now clears your target when it starts: the game always shows your target's name, so it used to stay floating over a trainer or anyone else you had selected. This works from the key binding and from a macro with `/click EzCinematicButton` (the new recommended macro). Plain `/cine` can't clear a target, so it tells you to press Esc instead.

## v1.4.1

- Cinematic mode now turns itself off when you enter combat, bringing back the interface, nameplates, names, graphics and sound right away. Before, getting pulled by a mob left you stuck with no UI until the fight ended.

## v1.4.0

- New options page (Esc → Options → AddOns → EzCinematic, or `/cine config`) to tune the graphics boost for your graphics card: ground clutter density and distance, terrain detail distance, and full water reflections. You can also turn the boost off. The defaults stay the safe v1.3.1 values.

## v1.3.1

- Fixed a game crash in busy areas like cities: cinematic mode's graphics boost could run the graphics card out of video memory. Ground clutter and terrain detail are toned down, and water reflections are no longer forced to full.

## v1.3.0

- More graphics in cinematic mode: detailed terrain reaches farther, full water reflections and full weather. As before, only settings below these values are raised, and yours come back when you turn it off.

## v1.2.0

- Cinematic mode now pushes the graphics past the menu's limits: denser ground clutter drawn much farther out (raid graphics too), 16x texture filtering, best screenshot quality and a farther camera zoom. Only settings below these values are raised, and your own values come back when you turn it off.

## v1.1.0

- Esc in cinematic mode clears your target instead of bringing the interface back. With no target, Esc turns cinematic mode off and restores everything, instead of showing the interface with names, nameplates and sound still changed.

## v1.0.0

- First release for WoW Forever.
- `/cine` (or a key binding under Key Bindings → EzCinematic) toggles cinematic mode for screenshots: hides the UI, nameplates, NPC names and other players' names (yours stays), and switches sound to Music focus: EzSoundMixer's preset if it's installed, otherwise the same volumes built in.
- Pressing it again puts back exactly what you had before, including your volumes. If you leave in combat, it waits until combat ends.
- A /reload or disconnect during cinematic mode restores your settings on the next login.
