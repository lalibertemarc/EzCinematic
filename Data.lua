-- EzCinematic: static data.
local _, ns = ...

-- Set to "0" while cinematic mode is on. Your own name (UnitNameOwn) is left alone.
ns.HIDE_CVARS = {
    "nameplateShowEnemies",
    "nameplateShowFriends",
    -- Forever's own switches (Era lacks them; missing CVars are skipped): friendly NPC
    -- nameplates show their names in grey (Night Watch Guard), and friendly players' plates.
    "nameplateShowFriendlyNpcs",
    "nameplateShowFriendlyPlayers",
    "UnitNameNPC",
    "UnitNameFriendlySpecialNPCName",
    "UnitNameHostleNPC", -- Blizzard's spelling
    "UnitNameInteractiveNPC",
    -- Pets, minions, guardians and totems (yours too) and critters.
    "UnitNameFriendlyPetName",
    "UnitNameFriendlyGuardianName",
    "UnitNameFriendlyTotemName",
    "UnitNameFriendlyMinionName",
    "UnitNameEnemyPetName",
    "UnitNameEnemyGuardianName",
    "UnitNameEnemyTotemName",
    "UnitNameEnemyMinionName",
    "UnitNameNonCombatCreatureName",
}
-- Other players' names: hidden too unless "Hide player names" is off on the options page.
ns.PLAYER_NAME_CVARS = {
    "UnitNameFriendlyPlayerName",
    "UnitNameEnemyPlayerName",
}

-- Sound channels, in EzSoundMixer's order (its presets list volumes in this order). Saved
-- before the sound preset is applied and put back on exit, so your exact volumes return.
-- Volumes fade between the two over the options page's fade time.
-- `key` is the options page slider giving the channel's cinematic volume (percent, 0 = off).
ns.SOUND_CHANNELS = {
    { vol = "Sound_MasterVolume",   on = "Sound_EnableAllSound", key = "volMaster",   label = "Master volume" },
    { vol = "Sound_MusicVolume",    on = "Sound_EnableMusic",    key = "volMusic",    label = "Music volume" },
    { vol = "Sound_SFXVolume",      on = "Sound_EnableSFX",      key = "volSFX",      label = "Effects volume" },
    { vol = "Sound_AmbienceVolume", on = "Sound_EnableAmbience", key = "volAmbience", label = "Ambience volume" },
    { vol = "Sound_DialogVolume",   on = "Sound_EnableDialog",   key = "volDialog",   label = "Dialog volume" },
}
ns.SOUND_CVARS = {}
for _, ch in ipairs(ns.SOUND_CHANNELS) do
    table.insert(ns.SOUND_CVARS, ch.vol)
    table.insert(ns.SOUND_CVARS, ch.on)
end

-- Fade steps: volumes are set this often (seconds) while fading.
ns.FADE_STEP = 0.03

-- Raised while cinematic mode is on, past what the graphics menu offers. Only raised: a
-- setting already at or above the value is left alone. The RAID copies are what the game
-- uses in raids and battlegrounds when the separate raid graphics settings are on.
ns.GRAPHICS_CVARS = {
    weatherDensity = "3",            RAIDweatherDensity = "3",    -- full rain and snow
    textureFilteringMode = "5",      -- 16x anisotropic: sharp ground textures at a distance
    screenshotQuality = "10",        -- least compression on saved screenshots
    cameraDistanceMaxZoomFactor = "2.6", -- zoom the camera out farther for wide shots
}

-- Raised the same way, to the values set on the options page. Option key -> CVars it sets.
ns.GRAPHICS_OPTIONS = {
    -- Ground clutter (grass, flowers, pebbles): thicker and drawn farther out.
    clutterDensity = { "groundEffectDensity", "RAIDgroundEffectDensity" },
    clutterDistance = { "groundEffectDist", "RAIDgroundEffectDist" },
    terrainDistance = { "terrainLodDist", "RAIDterrainLodDist" }, -- detailed terrain farther out
}
-- Clutter starts fading at this fraction of its draw distance.
ns.CLUTTER_FADE_CVARS = { "groundEffectFade", "RAIDgroundEffectFade" }
ns.CLUTTER_FADE = 0.8
-- With the reflections option: water reflects everything.
ns.REFLECTION_CVARS = { "reflectionMode", "RAIDreflectionMode" }
ns.REFLECTION_FULL = 3

-- Blizzard's experimental "ActionCam" camera CVars, set from the Camera options while cinematic
-- mode is on (or /cine camera's preview) and put back after. The game shows an "experimental
-- feature" popup the first time one changes (EXPERIMENTAL_CVAR_WARNING): Accept keeps them,
-- Disable resets every test_ CVar.
ns.CAMERA_HEAD = "test_cameraHeadMovementStrength"   -- camera follows your head (0 = off)
ns.CAMERA_SIDE = "test_cameraOverShoulder"           -- yards sideways (+ = camera to the right)
ns.CAMERA_PITCH = "test_cameraDynamicPitch"          -- 1 = tilt the view, by the pad below
ns.CAMERA_PAD = "test_cameraDynamicPitchBaseFovPad"
ns.CAMERA_PAD_FLYING = "test_cameraDynamicPitchBaseFovPadFlying" -- same, on a flying mount
-- With dynamic pitch on and the camera within this many yards (the game's default is 10), a camera
-- that touches the ground slides in to your character's feet, ending up inside them looking up. 0 =
-- it stays where it is and tilts in place, as without dynamic pitch.
ns.CAMERA_PIVOT = "test_cameraDynamicPitchSmartPivotCutoffDist"
-- 1.00 gave no tilt at all in-game (Marc 2026-12-11; DynamicCam's slider stops at 0.99 too), so
-- "Frame height" 100% sends this.
ns.CAMERA_PAD_MAX = 0.99
-- Set with "Follow your character": the game's defaults follow only 30% of your head while you
-- stand (StandingStrength 0.3) and only with the camera within about 5 yards (RangeScale 5; the
-- range DynamicCam offers goes to 50), so zoomed out for a shot it barely moved. Moving strength
-- stays the game's (0.5): more makes the camera sway as you walk.
ns.CAMERA_FOLLOW = {
    test_cameraHeadMovementStandingStrength = "1",
    test_cameraHeadMovementRangeScale = "50",
}
-- Blizzard's Motion Sickness setting (Options > Accessibility) writes these two. Keep Character
-- Centered is on by default and cancels the shoulder offset and head tracking, so while any camera
-- option is used both are switched off, and yours come back with the rest.
ns.CAMERA_FREE = {
    CameraKeepCharacterCentered = "0",
    CameraReduceUnexpectedMovement = "0",
}
-- Every CVar the camera options may touch: remembered before the first change.
ns.CAMERA_CVARS = { ns.CAMERA_HEAD, ns.CAMERA_SIDE, ns.CAMERA_PITCH, ns.CAMERA_PAD, ns.CAMERA_PAD_FLYING, ns.CAMERA_PIVOT }
for name in pairs(ns.CAMERA_FREE) do table.insert(ns.CAMERA_CVARS, name) end
for name in pairs(ns.CAMERA_FOLLOW) do table.insert(ns.CAMERA_CVARS, name) end

-- Options page defaults. Safe on an 8 GB card: 256 clutter at 500 yd, terrain 1000 and full
-- reflections together ran one out of video memory in a city (D3D12 framebuffer/texture asserts).
ns.DEFAULTS = {
    boost = true,
    clutterDensity = 128,
    clutterDistance = 350,
    terrainDistance = 800,
    reflections = false,
    hidePlayerNames = true,
    zoneText = true,    -- the place you walk or fly into fades in at the top of the screen
    fadeTime = 2,
    epicBattle = false, -- stay in cinematic mode through combat
    cameraHead = 0,     -- ActionCam options (Camera): 0 = left as the game has it
    cameraSide = 0,
    cameraTilt = 0,
    changeSound = true, -- switch to the cinematic mix below (or EzSoundMixer's Music focus)
    useMixer = true,    -- EzSoundMixer's saved Music focus instead of the sliders, when it's loaded
    muteMusic = false,  -- music off in cinematic mode, whatever the mix says
    -- The cinematic mix, in percent: a copy of EzSoundMixer's default Music focus.
    volMaster = 100,
    volMusic = 100,
    volSFX = 30,
    volAmbience = 40,
    volDialog = 60,
    -- AFK mode (AFK.lua): cinematic mode while you're away, the camera slowly turning around you.
    afk = false,             -- off until you turn it on
    afkTurn = 90,            -- seconds for the camera to go once around you (0 = it stays still)
    afkPull = 80,            -- percent of your distance the camera pulls back and eases in again (0 = stays)
    afkCard = true,          -- your name, place and time away at the bottom of the screen
    afkSkipInstance = false, -- don't start in a dungeon, raid, battleground or arena
    afkSkipGroup = false,    -- don't start in a party or raid
    afkSkipResting = false,  -- don't start in an inn or a city
    -- Fishing scene (Fishing.lua, needs EzFishing): cinematic mode while you fish.
    fishScene = false,       -- off until you turn it on
    fishCard = true,         -- where you fish and what you caught, at the bottom of the screen
    fishSway = 15,           -- degrees the camera drifts left and right of your framing (0 = still)
    flight = false,          -- Flight scene: cinematic mode on flight paths; off until you turn it on
    flightCard = true,       -- where you're flying and the time left, at the bottom of the screen
}

-- Slider ranges (min, max, step). Maxima are values the client is known to accept.
ns.SLIDERS = {
    clutterDensity = { 16, 256, 16 },
    clutterDistance = { 100, 500, 25 },
    terrainDistance = { 200, 1000, 50 },
    fadeTime = { 0, 6, 0.5 },
    cameraHead = { 0, 3, 0.1 },
    cameraSide = { -3, 3, 0.25 },
    cameraTilt = { 0, 1, 0.05 },
    afkTurn = { 0, 180, 10 },
    afkPull = { 0, 200, 10 },
    fishSway = { 0, 45, 5 },
}
for _, ch in ipairs(ns.SOUND_CHANNELS) do ns.SLIDERS[ch.key] = { 0, 100, 5 } end

-- EzSoundMixer preset used on entry when it's loaded and "Use EzSoundMixer's Music focus" is on:
-- your saved copy of it (EzSoundMixerDB.presets). Otherwise the options page's volume sliders.
ns.SOUND_PRESET = "Music focus"
-- EzSoundMixer only saves a preset once you change it; until then it uses its built-in default,
-- kept in its code (ns.DEFAULT_PRESETS). A copy of that Music focus, in its preset format: volumes
-- in percent in SOUND_CHANNELS order, `on` = bitmask of enabled channels (31 = all on).
ns.MIXER_DEFAULT = { 100, 100, 30, 40, 60, on = 31 }

-- Place names (ZoneText.lua): Blizzard's zone text font, softer colors, faded in and out.
-- Sizes and `top` are in screen units (768 = screen height); times in seconds.
ns.PLACE = {
    font = "Fonts\\MORPHEUS.TTF",
    titleSize = 26,
    subSize = 15,
    titleColor = { 1, 0.9, 0.7 },
    subColor = { 0.85, 0.82, 0.75 },
    top = 90,
    alpha = 0.85, -- most it shows: never quite solid
    fadeIn = 1,
    hold = 3,
    fadeOut = 2,
}

-- The card at the bottom of the screen in AFK mode and the Fishing scene (Card.lua): the place
-- names' font and colors. Sizes and `bottom` in screen units (768 = screen height), times in seconds.
ns.CARD = {
    bottom = 70,
    titleSize = 26,
    infoSize = 15,
    detailSize = 13,
    detailColor = { 0.7, 0.68, 0.62 },
    badColor = "|cffff7a6b", -- a lure that ran out
    fadeIn = 1.5,
}

-- AFK mode (AFK.lua). Times in seconds.
ns.AFK = {
    delay = 2,      -- AFK this long before it starts, so /afk then a step away doesn't blink the screen
    -- Keys that never wake you: modifiers alone (Alt+Tab out of the game sends ALT).
    ignore = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true,
        LMETA = true, RMETA = true },
}

-- Flight scene (Flight.lua).
ns.FLIGHT = {
    startTries = 15,  -- after control goes, look this many times for being on a flight path...
    startGap = 0.2,   -- ...this often
    routeWait = 30,   -- a route picked at a flight master this recently is this flight's
    minTime = 10,     -- seconds: a shorter flight (a mistake, a quick hop) teaches no time
    resumeDelay = 1,  -- after a /reload in the air, start again this long after entering the world
}

-- The camera movement of AFK mode and the Flight scene (Motion.lua).
ns.MOTION = {
    pullSpeed = 0.25, -- yards a second at the middle of a pull back, whatever its length
    near = 8,         -- yards: the nearest it eases back in to (or your own distance, if farther)
    far = 30,         -- yards: never pulls back past this
    zoomMin = 2,      -- yards: closer than this (first person), the zoom is left alone
    zoomBase = 15,    -- yards the camera goes out at cameraDistanceMaxZoomFactor 1
}

-- Fishing scene camera sway.
ns.FISH = {
    swaySpeed = 3.14, -- degrees a second at the middle of a sway, whatever its size (15° = 30 s a sway)
    swayRamp = 6,     -- eased in from still over this long
    swayResize = 2,   -- degrees a second a sway grows or shrinks when you change its size
}

-- The Camera options, in the order the options page and the camera controls show them. `text`
-- formats a value for display.
local function OffOr(fmt)
    return function(value)
        if math.abs(value) < 0.001 then return "Off" end
        return string.format(fmt, value)
    end
end
ns.CAMERA_OPTIONS = {
    { key = "cameraHead", label = "Follow your character", text = OffOr("%.1f") },
    { key = "cameraSide", label = "Side offset", text = OffOr("%+.2f yd") },
    { key = "cameraTilt", label = "Frame height", text = function(value)
        if value < 0.001 then return "Off" end
        return string.format("%d%%", math.floor(value * 100 + 0.5))
    end },
}
ns.CAMERA_TEXT = {}
for _, option in ipairs(ns.CAMERA_OPTIONS) do ns.CAMERA_TEXT[option.key] = option.text end

-- Camera controls (Controls.lua): a small panel over the world while cinematic mode is on.
-- `keys` = key -> name the key's press gives the panel (override bindings while it's open).
-- Times in seconds; `bottom` and `width` in screen units (768 = screen height).
ns.CONTROLS = {
    keys = { UP = "Up", DOWN = "Down", LEFT = "Left", RIGHT = "Right", BACKSPACE = "Off" },
    show = 3,           -- stays fully shown this long after the last key or click
    fade = 1,           -- then fades out (the keys still work; one brings it back)
    repeatDelay = 0.35, -- holding Left/Right: repeats after this long
    repeatGap = 0.07,   -- every this often
    bottom = 110,
    width = 320,
}

ns.BINDINGS = {
    { action = "EZCINEMATIC_TOGGLE", label = "Toggle cinematic mode" },
    { action = "EZCINEMATIC_CAMERA", label = "Camera controls (in cinematic mode)" },
}
