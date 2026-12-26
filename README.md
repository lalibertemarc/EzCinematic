# EzCinematic

**One key for clean screenshots, or a role-play walk with nothing between you and the world.**

Press a key and the interface steps aside: no action bars, no nameplates, no floating names over every NPC and passer-by. Just your character, the scenery and the music. Press it again and everything comes back exactly as you had it.

## What it does

When you turn cinematic mode on, EzCinematic:

- **Hides the whole UI**, the same way Alt+Z does
- **Hides nameplates**, both enemy and friendly
- **Hides floating names** of NPCs, hostile mobs, pets and other players (other players' names can be kept, see Options). **Your own name stays** as you have it set
- **Clears your target**, since the game always shows the name of whatever you have targeted
- **Pushes the scenery past the graphics menu's limits**: thicker grass and ground clutter drawn much farther out, detailed terrain farther away, full weather, sharpest texture filtering, top screenshot quality, and a farther camera zoom. Settings you already have higher are left alone
- **Shows where you are, softly:** the zone or area you walk or fly into fades in at the top of the screen for a few seconds, then fades away (can be turned off)
- **Brings the music forward** with the *Music focus* sound mix (music at full, effects and ambience softer), fading the volumes in smoothly rather than switching them at once

When you turn it off, it puts back **your exact settings**: nameplates, names, graphics and every volume slider, not just defaults.

## AFK mode

Turn on **AFK mode** (options page, or `/cine afk on`) and going AFK becomes a little screensaver: cinematic mode turns on by itself, the camera turns slowly around your character while it pulls back to show the place and eases in again, and a card at the bottom of the screen shows your name, level, race, class and guild, where you are, how long you've been away and the time.

- **Any key, click or mouse wheel** brings you back: everything returns as you had it, your AFK is cleared and the camera is back where you left it. That first press only wakes you, so W won't walk you off
- **Alt** (for Alt+Tab) and your **screenshot key** don't wake you: take screenshots of your character while away, and the card hides itself for the shot
- **Combat** always ends it, even with Epic battle on
- If you turned cinematic mode on yourself, AFK mode leaves it alone
- `/cine afk test` tries it without going AFK

## Flight scene

Turn on **Flight scene** (options page, or `/cine flight on`) and every flight path becomes a short film: cinematic mode turns on as you take off, the sound fades to your cinematic mix and the camera moves slowly around you, as in AFK mode. Landing brings everything back.

- **Show where you're flying:** a small card shows where you're flying to and the time left (learned the first time you fly each route)
- Your cinematic key or Esc leaves sooner, and it stays off until you land

## Fishing scene (with EzFishing)

Fish with **EzFishing** and turn on **Fishing scene** (options page, or `/cine fish on`): your cast hides the interface, names and nameplates and raises the graphics, leaving you, the water and the bobber.

- Your **Cast/Hook key** and double right-click work as usual, and EzFishing's fishing sound stays as you set it there
- **Camera sway:** the camera drifts slowly left and right of the view you framed (15° by default, Off keeps it still), and is back where you framed it when the scene ends
- It ends when you walk off, stop fishing or combat starts; your next cast brings it back
- **Show your catch:** a small card at the bottom shows where you're fishing, your catches, the last one and your lure's time left

## How to use it

The easiest way is a macro on a key you can reach:

1. Type **`/macro`** and click **New**
2. Name it (for example *Cinematic*), pick any icon, and type **`/click EzCinematicButton`** as the macro text
3. Drag the macro to an action bar slot and **bind a key** to that slot

Bind a key rather than just clicking the button: while cinematic mode is on, the action bars and chat box are hidden, so the key is how you turn it back off.

Typing **`/cine`** works too, but it can't clear your target (the game only lets a key press or click do that): press Esc once in cinematic mode to drop it.

Prefer a direct key binding? Go to **Options → Key Bindings → EzCinematic → Toggle cinematic mode**.

Tips:

- **Screenshots:** turn on cinematic mode, frame your shot, press your screenshot key (Print Screen by default), then turn it off. The **Camera controls** key fine-tunes the camera options for each shot while you're in cinematic mode
- **Role-play walks:** turn it on and just walk. You can still move, jump, use emotes from keybinds and mount up
- Press **Alt+Z** if you need the interface back for a moment. Your next press of the key still restores everything else
- **Esc** clears your target without bringing the interface back. With nothing targeted, Esc turns cinematic mode off
- **Combat** turns cinematic mode off on its own, so a mob that jumps you on a walk never leaves you fighting without your UI. Want to film your fights? Turn on **Epic battle** in the options

## Options

**Esc → Options → AddOns → EzCinematic** (or **`/cine config`**):

- **Hide player names:** on by default; turn it off to keep other players' names, for group shots or role-play scenes
- **Show place names:** on by default; turn it off for no place names at all (also `/cine zone on|off`). They fade out after about 6 seconds, so wait a moment before a screenshot if you just arrived
- **Follow your character**, **Side offset** and **Frame height:** off by default; move the camera off its fixed center while cinematic mode is on: it follows your head when you sit or lie down, stands to one side, or frames you higher or lower. Tick **Try the camera now** (or `/cine camera`) to see them while you move the sliders. To tune them for each shot without leaving cinematic mode, bind a key to **Camera controls** (Key Bindings > EzCinematic) or type `/cine adjust`: Up/Down pick an option, Left/Right change it (hold to keep going), Backspace turns it off, Esc or the X closes the panel. With your interface shown, the same key opens it with the camera preview on. It fades out a few seconds after your last change and never shows in your screenshots. While one is used, the game's Keep Character Centered (Accessibility > Motion Sickness) is set aside, since it blocks them. They use the game's experimental camera settings: the first time, the game asks you to accept them (click Accept)
- **AFK mode:** off by default; cinematic mode while you're away (also `/cine afk on|off`). **Camera turn** sets how long the camera takes to go once around you (90 seconds by default, Off keeps it still), **Camera pull back** how far it pulls back from you and eases in again (80% of your own distance by default, Off keeps your zoom; it never comes closer than you left it), **Show who's away** turns the card off, and **Not in dungeons or raids**, **Not in a group** and **Not in inns or cities** keep a plain AFK there
- **Flight scene:** off by default; cinematic mode on flight paths (also `/cine flight on|off`). **Show where you're flying** turns its card off. **Camera turn** and **Camera pull back** set how the camera moves in AFK mode and on flights
- **Fishing scene** (with EzFishing installed): off by default; cinematic mode while you fish (also `/cine fish on|off`). **Show your catch** turns its card off
- **Epic battle:** off by default; turn it on to stay in cinematic mode when combat starts, for fight footage and battle screenshots (also `/cine epic on|off`)
- **Change volumes:** on by default; turn it off to keep your own volumes in cinematic mode
- **Master, Music, Effects, Ambience and Dialog volume:** the cinematic mix (music 100%, effects 30%, ambience 40%, dialog 60% by default); slide one to 0 to turn that sound off. With EzSoundMixer installed, **Use EzSoundMixer's Music focus** (on by default) uses your preset instead
- **Mute music:** no music in cinematic mode, whatever the mix, for your own soundtrack or a quiet scene (also `/cine mute on|off`, which works while cinematic mode is on)
- **Volume fade:** how long the volumes take to glide into the cinematic mix and back (2 seconds by default, 0 switches them at once)

And how far the graphics boost goes:

- **Boost graphics:** turn the whole boost off if you only want the clean screen
- **Ground clutter density** and **distance**, and **terrain detail distance**
- **Full water reflections:** water reflects buildings, players and creatures (off by default)

The defaults are safe on an 8 GB graphics card. With a stronger card, raise them for even richer scenery; if the game ever crashes in a busy area like a city, lower them again. Changes apply the next time you turn cinematic mode on or off.

## Good to know

- **Performance:** the extra ground clutter and terrain detail cost frame rate and video memory. On a slower PC, expect a lower frame rate while cinematic mode is on, or lower the boost in the options
- **Combat:** cinematic mode can't be started in combat. With Epic battle on, turning it off during a fight brings names, nameplates and graphics back as soon as combat ends (the game locks them during a fight); press Alt+Z to see your interface meanwhile
- **Reload-safe:** if you /reload or disconnect while it's on, your names, nameplates, graphics and volumes are restored the next time you log in
- **Works great with [EzSoundMixer](https://github.com/lalibertemarc/EzSoundMixer):** if it's installed, EzCinematic can use your own *Music focus* preset. Without it, set the cinematic mix with the volume sliders on the options page. EzSoundMixer is optional

Made for **WoW Forever**.

Feedback, bug reports and update pings: join the EzAddons Discord, https://discord.com/invite/bZrAYqbsD8
