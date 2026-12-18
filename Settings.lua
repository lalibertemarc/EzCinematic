-- Options page: Esc > Options > AddOns > EzCinematic. Changes apply the next time cinematic
-- mode turns on or off (the page can't be open while the UI is hidden anyway).
local _, ns = ...

function ns.BuildSettings(db)
    local category, layout = Settings.RegisterVerticalLayoutCategory("EzCinematic")
    ns.settingsCategory = category

    local function Register(key, varType, name)
        return Settings.RegisterAddOnSetting(category, "EZCINEMATIC_" .. key:upper(), key, db, varType,
            name, ns.DEFAULTS[key])
    end

    local function Check(key, name, tooltip)
        local setting = Register(key, Settings.VarType.Boolean, name)
        return Settings.CreateCheckbox(category, setting, tooltip), setting
    end

    -- fmt formats the value shown beside the slider, e.g. "%d yd", or is a function of the value.
    -- onChange, if given, runs whenever the value changes.
    local function Slider(key, name, tooltip, fmt, onChange)
        local range = ns.SLIDERS[key]
        local options = Settings.CreateSliderOptions(range[1], range[2], range[3])
        options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(value)
            if type(fmt) == "function" then return fmt(value) end
            return string.format(fmt, value)
        end)
        local setting = Register(key, Settings.VarType.Number, name)
        if onChange then setting:SetValueChangedCallback(onChange) end
        return Settings.CreateSlider(category, setting, options, tooltip)
    end

    local RAISE_ONLY = " Only raises: if your own graphics setting is already higher, yours is kept."
    local VRAM = " Higher values use more video memory; too high can crash the game in busy areas like cities."

    layout:AddInitializer(CreateSettingsListSectionHeaderInitializer("Names"))
    Check("hidePlayerNames", "Hide player names",
        "Hide other players' names while cinematic mode is on. Turn this off to keep them, for group shots or role-play scenes. Your own name stays as you have it set either way.")

    local _, zone = Check("zoneText", "Show place names",
        "While cinematic mode is on, the zone or area you walk or fly into fades in softly at the top of the screen for a few seconds, then fades away so your shot is clean again. Also /cine zone.")
    ns.zoneTextSetting = zone
    ns.zoneTextSetting:SetValueChangedCallback(function(_, value)
        if not value then ns.HidePlace() end
    end)

    layout:AddInitializer(CreateSettingsListSectionHeaderInitializer("Camera"))
    local ASK = " Uses the game's experimental camera settings: the first time, the game asks you to accept them. Click Accept; Disable resets them."
    -- The preview: the camera options shown at once, interface and this page still up.
    ns.cameraPreviewSetting = Settings.RegisterProxySetting(category, "EZCINEMATIC_CAMERA_PREVIEW",
        Settings.VarType.Boolean, "Try the camera now", false,
        function() return db.cameraPreview == true end,
        function(value) ns.SetCameraPreview(value) end)
    Settings.CreateCheckbox(category, ns.cameraPreviewSetting,
        "Use the camera options below right away, without cinematic mode, so you can see each slider as you move it. Untick it (or /cine camera) to get your own camera back; a /reload does too." .. ASK)
    local function Changed() ns.CameraChanged() end
    local LIVE = " In cinematic mode, the Camera controls key (Key Bindings > EzCinematic, or /cine adjust) changes it without leaving."
    local CAMERA_TIPS = {
        cameraHead = "The camera follows your character's head instead of staying at standing height, so it comes down when you sit, kneel or lie down, and sways with your moves. Higher follows more closely. Off leaves your camera as it is. While any camera option is on, the game's Keep Character Centered (Accessibility > Motion Sickness) is set aside, since it blocks them.",
        cameraSide = "Moves the camera sideways so your character stands off the middle of the shot: positive puts the camera to your right, negative to your left. Off keeps your character centered.",
        cameraTilt = "Tilts the view so your character sits off the middle of the frame, more as you zoom out. Off keeps the game's usual framing.",
    }
    for _, option in ipairs(ns.CAMERA_OPTIONS) do
        Slider(option.key, option.label, CAMERA_TIPS[option.key] .. LIVE .. ASK, option.text, Changed)
    end

    layout:AddInitializer(CreateSettingsListSectionHeaderInitializer("AFK mode"))
    local _, afk = Check("afk", "AFK mode",
        "When you go AFK (/afk, or the game's own after a few idle minutes), cinematic mode turns on by itself: the interface and names step aside, the music comes forward and the camera turns slowly around your character, with your name, where you are and how long you've been away at the bottom of the screen. Any key, click or mouse wheel brings you back and clears AFK. Combat always ends it. If you already turned cinematic mode on yourself, it's left as it is. Also /cine afk, and /cine afk test to try it now.")
    ns.afkSetting = afk
    afk:SetValueChangedCallback(function(_, value) ns.AfkChanged(value) end)
    Check("afkCard", "Show who's away",
        "Your name, level, race, class and guild, where you are, how long you've been away and the time, softly at the bottom of the screen. It hides itself while a screenshot is taken.")
    Check("afkSkipInstance", "Not in dungeons or raids",
        "AFK mode doesn't start in a dungeon, raid, battleground or arena: you stay a plain AFK there.")
    Check("afkSkipGroup", "Not in a group",
        "AFK mode doesn't start while you're in a party or raid: you stay a plain AFK.")
    Check("afkSkipResting", "Not in inns or cities",
        "AFK mode doesn't start while you're resting (an inn or a city): you stay a plain AFK there.")

    layout:AddInitializer(CreateSettingsListSectionHeaderInitializer("Flight scene"))
    local _, flight = Check("flight", "Flight scene",
        "On a flight path, cinematic mode turns on by itself: the interface and names step aside, the sound fades to your cinematic mix and the camera moves slowly around you, as in AFK mode (the camera settings below). Landing brings everything back; your cinematic key or Esc leaves sooner, and then it stays off until you land. Combat ends it too. Also /cine flight.")
    ns.flightSetting = flight
    flight:SetValueChangedCallback(function(_, value) ns.FlightChanged(value) end)
    Check("flightCard", "Show where you're flying",
        "Where you're flying and the time left, softly at the bottom of the screen. Each route's time is learned the first time you fly it: until then it shows how long you've been in the air.")

    layout:AddInitializer(CreateSettingsListSectionHeaderInitializer("Camera in AFK mode and on flights"))
    Slider("afkTurn", "Camera turn",
        "In AFK mode and on flights: how long the camera takes to go once around you. Off keeps it still. At the end it's put back where it was.",
        function(value)
            if value <= 0 then return "Off" end
            return string.format("%d s a turn", value)
        end)
    Slider("afkTilt", "Camera tilt",
        "How far the camera slowly rises from your own view toward the horizon and the sky while it turns, then settles back. Always at the same gentle speed: a bigger tilt takes longer. It never looks further down than you left it. Off keeps it level. At the end it eases back to where it was, within a degree or so. Close to the ground or a wall, the game can push the camera in as it dips.",
        function(value)
            if value <= 0 then return "Off" end
            return string.format("%d°", value)
        end)
    Slider("afkZoom", "Camera zoom",
        "How far the camera slowly eases in toward you, then back out. Always at the same gentle speed: a bigger zoom takes longer. Off keeps your zoom. At the end your zoom is put back as it was.",
        function(value)
            if value <= 0 then return "Off" end
            return string.format("%d%%", value)
        end)

    -- EzFishing is an optional dependency, so it has loaded by now if it's going to.
    if EzFishingAPI then
        layout:AddInitializer(CreateSettingsListSectionHeaderInitializer("Fishing scene"))
        local _, fish = Check("fishScene", "Fishing scene",
            "While you fish with EzFishing, cinematic mode turns on by itself: the interface, names and nameplates step aside and the graphics go up, leaving you, the water and the bobber. Your Cast/Hook key and double right-click work as usual, and EzFishing's own fishing sound stays as you set it there. It ends when you walk off, stop fishing, or combat starts; your next cast brings it back. Also /cine fish.")
        ns.fishSetting = fish
        fish:SetValueChangedCallback(function(_, value) ns.FishChanged(value) end)
        Slider("fishSway", "Camera sway",
            "How far the camera drifts slowly left and right of the view you framed, so the bobber stays in sight. Always at the same gentle speed: a wider sway takes longer to go across. Off keeps it still. When the scene ends the camera is put back exactly where you framed it.",
            function(value)
                if value <= 0 then return "Off" end
                return string.format("%d°", value)
            end)
        Check("fishCard", "Show your catch",
            "Where you're fishing, your catches this session, the last one and your lure's time left, softly at the bottom of the screen. It hides itself while a screenshot is taken.")
    end

    layout:AddInitializer(CreateSettingsListSectionHeaderInitializer("Combat"))
    Check("epicBattle", "Epic battle",
        "Stay in cinematic mode when combat starts, to film or screenshot your fights without the interface. Off by default: combat turns cinematic mode off so you never fight blind. While it's on, turning cinematic mode off during a fight brings names, nameplates and graphics back when combat ends; press Alt+Z to see your interface right away.")

    layout:AddInitializer(CreateSettingsListSectionHeaderInitializer("Sound"))
    -- No SetParentInitializer/AddEvaluateStateCVar here (no greying out): they write fields on
    -- Blizzard's initializers from addon code, and the settings list then draws Blizzard's own
    -- rows tainted (Forever: IsUserOAuthed forbidden on the Social page, 2026-11-15).
    Check("changeSound", "Change volumes",
        "Switch to the cinematic mix below while cinematic mode is on: music up front, the rest softer. Your own volumes come back when it turns off. Turn this off to leave your volumes as they are; the options below then do nothing.")
    -- EzSoundMixer is an optional dependency, so it has loaded by now if it's going to.
    local hasMixer = C_AddOns.IsAddOnLoaded("EzSoundMixer")
    if hasMixer then
        Check("useMixer", "Use EzSoundMixer's Music focus",
            "Use the Music focus preset as you set it in EzSoundMixer instead of the volumes below. If you deleted Music focus there, the volumes below are used. Needs Change volumes.")
    end
    local function Percent(value)
        if value <= 0 then return "Off" end
        return string.format("%d%%", math.floor(value + 0.5))
    end
    local sliderTip = "Volume while cinematic mode is on. Slide to 0 to turn this sound off. Needs Change volumes"
        .. (hasMixer and ", and is used when Use EzSoundMixer's Music focus is off." or ".")
    for _, ch in ipairs(ns.SOUND_CHANNELS) do
        Slider(ch.key, ch.label, sliderTip, Percent)
    end
    Check("muteMusic", "Mute music",
        "No music while cinematic mode is on, whatever the volumes say: for your own music or a quiet scene. Also /cine mute.")
    Slider("fadeTime", "Volume fade",
        "How long the volumes take to glide into the cinematic mix when cinematic mode turns on, and back to yours when it turns off. 0 switches them at once.",
        "%.1f s")

    layout:AddInitializer(CreateSettingsListSectionHeaderInitializer("Graphics boost"))
    Check("boost", "Boost graphics",
        "While cinematic mode is on, push the scenery past the graphics menu's limits. Your settings come back when it turns off.")
    Slider("clutterDensity", "Ground clutter density",
        "How thick grass, flowers and pebbles are." .. RAISE_ONLY .. VRAM, "%d")
    Slider("clutterDistance", "Ground clutter distance",
        "How far out ground clutter is drawn." .. RAISE_ONLY .. VRAM, "%d yd")
    Slider("terrainDistance", "Terrain detail distance",
        "How far out terrain keeps its full detail." .. RAISE_ONLY .. VRAM, "%d yd")
    Check("reflections", "Full water reflections",
        "Water reflects everything: buildings, players and creatures." .. VRAM)

    Settings.RegisterAddOnCategory(category)
end
