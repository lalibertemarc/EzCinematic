-- AFK mode's and the Fishing scene's state machines on a stubbed game API, with the whole addon
-- loaded. AFK: going away and coming back (key, click, the flag), the camera turn and its way back,
-- modifier and screenshot keys, combat (Epic battle too), cinematic mode already on by hand, a
-- quick away-and-back, the "Don't start…" choices, a chat lockdown, and a /reload while away.
-- Fishing (a stand-in EzFishingAPI): cast, recast, the card, walking off, the end of fishing,
-- combat, leaving by hand, cinematic mode by hand, a /reload, and volumes never written.
-- lua tests/smoke.lua (inside the addon folder).

local checks, failed = 0, 0
local function check(ok, what)
    checks = checks + 1
    if not ok then
        failed = failed + 1
        print("FAIL: " .. what)
    end
end
local function eq(a, b, what)
    check(a == b, what .. ": got " .. tostring(a) .. ", wanted " .. tostring(b))
end

---------------------------------------------------------------------------
-- Stubbed game
---------------------------------------------------------------------------
local function Noop() end

-- Any field of Any is Any, and calling it returns Any (twice, for RegisterVerticalLayoutCategory),
-- so the Settings API and its initializers can be called freely.
local Any
Any = setmetatable({}, {
    __index = function() return Any end,
    __call = function() return Any, Any end,
})

local frames = {}
local FrameMeta = {}
FrameMeta.__index = function(_, key)
    if key:match("^%l") then return nil end
    if key == "SetScript" then
        return function(f, name, fn) f.scripts[name] = fn end
    elseif key == "GetScript" then
        return function(f, name) return f.scripts[name] end
    elseif key == "HookScript" then
        return function(f, name, fn)
            local old = f.scripts[name]
            f.scripts[name] = function(...) if old then old(...) end fn(...) end
        end
    elseif key == "RegisterEvent" then
        return function(f, event) f.events[event] = true end
    elseif key == "Show" then
        return function(f)
            if not f.shown and f.scripts.OnShow then f.scripts.OnShow(f) end
            f.shown = true
        end
    elseif key == "Hide" then
        return function(f) f.shown = false end
    elseif key == "SetShown" then
        return function(f, on) f.shown = on and true or false end
    elseif key == "IsShown" then
        return function(f) return f.shown end
    elseif key == "SetAlpha" then
        return function(f, a) f.alpha = a end
    elseif key == "GetAlpha" then
        return function(f) return f.alpha or 1 end
    elseif key == "SetText" then
        return function(f, t) f.text = t end
    elseif key == "GetEffectiveScale" then
        return function() return 1 end
    elseif key == "SetFont" then
        return function() return true end
    elseif key == "SetPropagateKeyboardInput" then
        return function(f, on) f.propagate = on end
    elseif key == "EnableKeyboard" then
        return function(f, on) f.keyboard = on end
    elseif key == "IsMouseOver" then
        return function() return false end
    elseif key == "CreateTexture" or key == "CreateFontString" then
        return function() return setmetatable({ scripts = {}, events = {} }, FrameMeta) end
    end
    return Noop
end
local function NewFrame(name)
    local f = setmetatable({ scripts = {}, events = {}, shown = true, name = name }, FrameMeta)
    if name then _G[name] = f end
    frames[#frames + 1] = f
    return f
end
_G.CreateFrame = function(_, name) return NewFrame(name) end
_G.UIParent = NewFrame("UIParent")
_G.WorldFrame = NewFrame("WorldFrame")

local function fire(event, ...)
    for _, f in ipairs(frames) do
        if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
    end
end

local cvars = {
    Sound_MasterVolume = "0.5", Sound_EnableAllSound = "1", Sound_MusicVolume = "0.2", Sound_EnableMusic = "1",
    Sound_SFXVolume = "1", Sound_EnableSFX = "1", Sound_AmbienceVolume = "0.6", Sound_EnableAmbience = "1",
    Sound_DialogVolume = "1", Sound_EnableDialog = "1",
    nameplateShowEnemies = "1", UnitNameNPC = "1", UnitNameFriendlyPlayerName = "1",
    weatherDensity = "1", ActionButtonUseKeyDown = "1", cameraYawMoveSpeed = "180", cameraPitchMoveSpeed = "90",
}
local writes = {} -- CVar name -> times written
_G.C_CVar = {
    GetCVar = function(n) return cvars[n] end,
    SetCVar = function(n, v)
        writes[n] = (writes[n] or 0) + 1
        if cvars[n] ~= nil then cvars[n] = tostring(v) end
    end,
    GetCVarBool = function(n) return cvars[n] == "1" end,
}

local now = 1000
local pitch, pitchRate, camZoom
local timers = {}
_G.GetTime = function() return now end
_G.C_Timer = { After = function(d, fn) timers[#timers + 1] = { at = now + d, fn = fn } end }
-- Moves the clock on, running timers that come due and every frame's OnUpdate.
local function wait(seconds)
    local step = 0.1
    local target = now + seconds
    while now < target - 1e-9 do
        now = now + step
        pitch = pitch + pitchRate * step -- the camera moves at the speed it was given
        local due = {}
        for i = #timers, 1, -1 do
            if timers[i].at <= now + 1e-9 then due[#due + 1] = table.remove(timers, i) end
        end
        for i = #due, 1, -1 do due[i].fn() end
        for _, f in ipairs(frames) do
            if f.shown and f.scripts.OnUpdate then f.scripts.OnUpdate(f, step) end
        end
    end
end

local afk, combat, locked, group, instance, resting = false, false, false, false, false, false
local uiShown = true
local yaw = 0 -- the camera's turn, in degrees
local sent = {}
local printed = {}
_G.IsChatAFK = function() return afk end
_G.UnitIsAFK = function() return afk end
_G.issecretvalue = function() return false end
_G.InCombatLockdown = function() return combat end
_G.IsInInstance = function() return instance end
_G.IsInGroup = function() return group end
_G.IsResting = function() return resting end
_G.SetUIVisibility = function(on) uiShown = on end
_G.FlipCameraYaw = function(d) yaw = (yaw + d) % 360 end
-- Tilt (degrees, + = up) and zoom (yards) as the engine would move them.
-- WoW's "view up" lifts the camera to look down at the ground: + here = toward the ground.
pitch, pitchRate, camZoom = 0, 0, 15
local pitchCalls = 0
_G.MoveViewUpStart = function(speed) pitchCalls = pitchCalls + 1; pitchRate = speed * 90 end
_G.MoveViewUpStop = function() if pitchRate > 0 then pitchRate = 0 end end
_G.MoveViewDownStart = function(speed) pitchCalls = pitchCalls + 1; pitchRate = -speed * 90 end
_G.MoveViewDownStop = function() if pitchRate < 0 then pitchRate = 0 end end
_G.GetCameraZoom = function() return camZoom end
_G.CameraZoomIn = function(yards) camZoom = camZoom - yards end
_G.CameraZoomOut = function(yards) camZoom = camZoom + yards end
_G.MoveViewLeftStart = Noop
_G.MoveViewLeftStop = Noop
_G.C_ChatInfo = {
    InChatMessagingLockdown = function() return locked end,
    SendChatMessage = function(_, kind)
        sent[#sent + 1] = kind
        if kind == "AFK" then afk = not afk end
    end,
}
_G.UnitExists = function() return false end
_G.UnitName = function() return "Grim", "Hollowell" end
-- Flight paths: a flight master's window with two nodes, and being on the taxi.
local onTaxi = false
local NODES = { { "Southshore, Hillsbrad", "CURRENT" }, { "Ironforge, Dun Morogh", "REACHABLE" } }
_G.UnitOnTaxi = function() return onTaxi end
_G.NumTaxiNodes = function() return #NODES end
_G.TaxiNodeName = function(i) return NODES[i] and NODES[i][1] end
_G.TaxiNodeGetType = function(i) return NODES[i] and NODES[i][2] end
_G.TakeTaxiNode = function() end
_G.hooksecurefunc = function(name, fn)
    local old = _G[name]
    _G[name] = function(...)
        local a, b, c = old(...)
        fn(...)
        return a, b, c
    end
end
_G.UnitLevel = function() return 42 end
_G.UnitRace = function() return "Undead", "Scourge" end
_G.UnitClass = function() return "Warlock", "WARLOCK" end
_G.RAID_CLASS_COLORS = { WARLOCK = { colorStr = "ff8788ee" } }
_G.GetGuildInfo = function() return "The Indecent Council" end
_G.GetRealZoneText = function() return "Tirisfal Glades" end
_G.GetZoneText = function() return "Tirisfal Glades" end
_G.GetSubZoneText = function() return "Brill" end
_G.date = function() return "21:47" end
local shift, ctrl, alt = false, false, false
_G.IsShiftKeyDown = function() return shift end
_G.IsControlKeyDown = function() return ctrl end
_G.IsAltKeyDown = function() return alt end
_G.GetBindingKey = function(action)
    if action == "SCREENSHOT" then return "PRINTSCREEN" end
    if action == "TOGGLEGAMEMENU" then return "ESCAPE" end
end
_G.SetOverrideBindingClick = Noop
_G.ClearOverrideBindings = Noop
_G.C_AddOns = { IsAddOnLoaded = function() return false end }
_G.DEFAULT_CHAT_FRAME = { AddMessage = function(_, text) printed[#printed + 1] = text end }
_G.strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
_G.SlashCmdList = {}
_G.Settings = Any
_G.CreateSettingsListSectionHeaderInitializer = Any
_G.MinimalSliderWithSteppersMixin = Any

-- A stand-in for EzFishing's API (EzFishing/API.lua): fishing mode and its listeners.
local fishing = { active = false, listeners = {}, session = { casts = 0, catches = 0, escapes = 0 } }
_G.EzFishingAPI = {
    Register = function(fn) fishing.listeners[#fishing.listeners + 1] = fn end,
    IsActive = function() return fishing.active end,
    Session = function() return fishing.session end,
}
local function tellFishing(kind, ...)
    for _, fn in ipairs(fishing.listeners) do fn(kind, ...) end
end
local function cast()
    if not fishing.active then
        fishing.active = true
        tellFishing("start")
    end
    tellFishing("cast")
end
local function stopFishing(reason)
    fishing.active = false
    tellFishing("stop", reason)
end

local FILES = { "Data.lua", "Core.lua", "ZoneText.lua", "Controls.lua", "Card.lua", "Motion.lua", "AFK.lua", "Fishing.lua", "Flight.lua",
    "Settings.lua" }
local ns
-- Loads the addon as the game would at login or after a /reload (saved variables kept).
local function load(reloading)
    for i = #frames, 1, -1 do
        local f = frames[i]
        if f ~= UIParent and f ~= WorldFrame then table.remove(frames, i) end
    end
    timers = {}
    fishing.listeners = {}
    ns = {}
    for _, file in ipairs(FILES) do assert(loadfile(file))("EzCinematic", ns) end
    fire("ADDON_LOADED", "EzCinematic")
    fire("PLAYER_LOGIN")
    fire("PLAYER_ENTERING_WORLD", not reloading, reloading)
end

local function catcher() return _G.EzCinematicAfkCatcher end
local function card() return _G.EzCinematicAfkCard end
local function on() return EzCinematicDB.saved ~= nil end
local function goAway()
    afk = true
    fire("PLAYER_FLAGS_CHANGED", "player")
end
local function comeBack()
    afk = false
    fire("PLAYER_FLAGS_CHANGED", "player")
end
local function key(k) catcher().scripts.OnKeyDown(catcher(), k) end
local function near(a, b) return math.abs(((a - b + 180) % 360) - 180) < 1e-6 end

---------------------------------------------------------------------------
-- Off by default
---------------------------------------------------------------------------
load(false)
eq(EzCinematicDB.afk, false, "AFK mode is off by default")
goAway()
wait(5)
check(not on(), "off: going away changes nothing")
comeBack()

-- Away time text.
eq(ns.AwayTime(65), "1:05", "away time under an hour")
eq(ns.AwayTime(3725), "1:02:05", "away time past an hour")

---------------------------------------------------------------------------
-- Away and back with a key
---------------------------------------------------------------------------
SlashCmdList.EZCINEMATIC("afk on")
eq(EzCinematicDB.afk, true, "/cine afk on")
goAway()
wait(1)
check(not on(), "waits a moment before starting")
wait(1.5)
check(on(), "starts after the delay")
check(not uiShown, "interface hidden")
eq(EzCinematicDB.afkMode, true, "afkMode saved for a /reload")
check(catcher():IsShown(), "key catcher shown")
eq(catcher().keyboard, true, "catcher takes keys")
check(card():IsShown(), "card shown")
local startYaw = yaw
wait(9)
check(yaw > 1, "camera turns")
check(math.abs(yaw - startYaw - 9 * 360 / 90) < 0.5, "turns at the set speed: " .. (yaw - startYaw))
check(near(EzCinematicDB.camYaw, yaw), "turn saved for a /reload")
check(_G.EzCinematicAfkCard.alpha and card().alpha > 0.8, "card faded in")
check(math.abs(pitch) > 1, "camera tilts: " .. pitch)
check(math.abs(pitch) <= EzCinematicDB.afkTilt + 0.5, "tilt stays within the swing: " .. pitch)
check(camZoom < 15 - 1, "camera zooms in: " .. camZoom)
check(camZoom >= 15 * (1 - EzCinematicDB.afkZoom / 100) - 1e-6, "zoom stays within its share: " .. camZoom)
check(pitch < 0, "the tilt starts toward the sky: " .. pitch)
local maxTilt, lowest = 0, 0
pitchCalls = 0
for _ = 1, 40 do
    wait(1)
    maxTilt = math.max(maxTilt, -pitch)
    lowest = math.max(lowest, pitch)
end
check(maxTilt > EzCinematicDB.afkTilt - 1, "tilt reaches its swing: " .. maxTilt)
check(maxTilt <= EzCinematicDB.afkTilt + 0.5, "tilt never passes its swing: " .. maxTilt)
check(lowest < 0.3, "never looks further down than you left it: " .. lowest)
check(pitchCalls <= 50, "few speed changes (smooth): " .. pitchCalls .. " in 40 s")

key("LALT")
check(on(), "a modifier alone doesn't wake you")
eq(catcher().propagate, true, "the modifier goes on to the game")
key("PRINTSCREEN")
check(on(), "the screenshot key doesn't wake you")
eq(catcher().propagate, true, "the screenshot key goes on to the game")
fire("SCREENSHOT_STARTED")
check(not card():IsShown(), "card out of the shot")
fire("SCREENSHOT_SUCCEEDED")
check(card():IsShown(), "card back after the shot")

shift = true
key("W")
shift = false
check(not on(), "a key wakes you")
eq(catcher().propagate, false, "that key goes no further")
check(uiShown, "interface back")
check(not catcher():IsShown(), "catcher gone")
check(not card():IsShown(), "card gone")
check(near(yaw, 0), "camera turned back: " .. yaw)
check(math.abs(camZoom - 15) < 1e-6, "zoom back exactly: " .. camZoom)
wait(1)
check(math.abs(pitch) < 0.5, "tilt eased back: " .. pitch)
eq(pitchRate, 0, "tilt stopped")
eq(sent[#sent], "AFK", "AFK cleared from the press")
check(not afk, "no longer AFK")
eq(EzCinematicDB.afkMode, nil, "afkMode cleared")
eq(EzCinematicDB.camYaw, nil, "saved turn cleared")
eq(cvars.nameplateShowEnemies, "1", "nameplates back")
fire("PLAYER_FLAGS_CHANGED", "player") -- the flag change the AFK send brings

---------------------------------------------------------------------------
-- Back with a click; back by the flag
---------------------------------------------------------------------------
goAway()
wait(3)
check(on(), "starts again on the next AFK")
catcher().scripts.OnMouseDown(catcher(), "LeftButton")
check(not on() and not afk, "a click wakes you and clears AFK")
fire("PLAYER_FLAGS_CHANGED", "player")

goAway()
wait(3)
comeBack()
check(not on(), "the flag going off ends it")
check(near(yaw, 0), "camera back after the flag")

---------------------------------------------------------------------------
-- Away and straight back: no blink
---------------------------------------------------------------------------
goAway()
wait(1)
comeBack()
wait(3)
check(not on(), "away and back within the delay: nothing")
goAway()
wait(3)
check(on(), "a later AFK still starts it")
comeBack()

---------------------------------------------------------------------------
-- Combat, Epic battle or not
---------------------------------------------------------------------------
EzCinematicDB.epicBattle = true
goAway()
wait(3)
check(on(), "on before the fight")
fire("PLAYER_REGEN_DISABLED")
check(not on() and uiShown, "combat ends AFK mode even with Epic battle")
combat = true
comeBack()
goAway()
wait(3)
check(not on(), "no start in combat")
combat = false
fire("PLAYER_REGEN_ENABLED")
wait(3)
check(not on(), "that AFK had its chance")
comeBack()

-- Epic battle still keeps cinematic mode you turned on yourself.
EzCinematic_Toggle()
fire("PLAYER_REGEN_DISABLED")
check(on(), "Epic battle keeps hand-made cinematic mode")
EzCinematic_Toggle()
EzCinematicDB.epicBattle = false

---------------------------------------------------------------------------
-- Cinematic mode already on by hand
---------------------------------------------------------------------------
EzCinematic_Toggle()
check(on(), "on by hand")
goAway()
wait(3)
check(not catcher():IsShown(), "left alone when on by hand")
comeBack()
check(on(), "coming back doesn't turn hand-made cinematic mode off")
EzCinematic_Toggle()
check(not on(), "off by hand")

---------------------------------------------------------------------------
-- "Don't start…" choices
---------------------------------------------------------------------------
EzCinematicDB.afkSkipGroup = true
group = true
goAway()
wait(3)
check(not on(), "skipped in a group")
comeBack()
group = false
goAway()
wait(3)
check(on(), "starts out of the group")
comeBack()
EzCinematicDB.afkSkipGroup = false

EzCinematicDB.afkSkipInstance, instance = true, true
goAway()
wait(3)
check(not on(), "skipped in an instance")
comeBack()
EzCinematicDB.afkSkipInstance, instance = false, false

EzCinematicDB.afkSkipResting, resting = true, true
goAway()
wait(3)
check(not on(), "skipped while resting")
comeBack()
EzCinematicDB.afkSkipResting, resting = false, false

-- A text box in use: no start (it would get your keys).
local focus = {}
_G.GetCurrentKeyBoardFocus = function() return focus end
goAway()
wait(3)
check(not on(), "no start while a text box has the keyboard")
comeBack()
_G.GetCurrentKeyBoardFocus = function() return nil end

---------------------------------------------------------------------------
-- Chat lockdown: the flag can't be cleared, so it waits for the next AFK
---------------------------------------------------------------------------
locked = true
goAway()
wait(3)
local before = #sent
key("SPACE")
check(not on(), "a key still wakes you in a lockdown")
eq(#sent, before, "nothing sent in a lockdown")
check(afk, "still AFK")
fire("PLAYER_FLAGS_CHANGED", "player") -- some other flag
wait(3)
check(not on(), "doesn't come straight back while still AFK")
locked = false
comeBack()
goAway()
wait(3)
check(on(), "the next AFK starts it")

---------------------------------------------------------------------------
-- /reload while away
---------------------------------------------------------------------------
wait(12)
check(not near(yaw, 0), "camera turned before the reload")
check(math.abs(pitch) > 1 and camZoom < 14, "tilted and zoomed before the reload")
load(true)
wait(1)
check(math.abs(pitch) < 0.5, "tilt eased back after the reload: " .. pitch)
eq(pitchRate, 0, "tilt stopped after the reload")
check(math.abs(camZoom - 15) < 1e-6, "zoom back after the reload: " .. camZoom)
check(not on(), "login restore after a /reload")
check(uiShown, "interface back after the reload")
check(near(yaw, 0), "camera turned back after the reload: " .. yaw)
eq(EzCinematicDB.camYaw, nil, "saved turn cleared after the reload")
eq(EzCinematicDB.afkMode, nil, "afkMode cleared after the reload")
fire("PLAYER_FLAGS_CHANGED", "player")
wait(3)
check(not on(), "still AFK after a reload: waits for the next AFK")
comeBack()
goAway()
wait(3)
check(on(), "next AFK after the reload starts it")

-- A relog: the camera starts behind you, so no turn back.
wait(5)
local turnedTo = yaw
load(false)
check(near(yaw, turnedTo), "no turn back after a relog")
pitch, pitchRate, camZoom = 0, 0, 15 -- a fresh camera after a relog
eq(EzCinematicDB.camYaw, nil, "saved turn cleared after a relog")
comeBack()

---------------------------------------------------------------------------
-- Turning it off while away; the still camera; the test command
---------------------------------------------------------------------------
goAway()
wait(3)
SlashCmdList.EZCINEMATIC("afk off")
check(not on(), "/cine afk off ends it")
comeBack()
SlashCmdList.EZCINEMATIC("afk on")

wait(1) -- the last tilt back settles
EzCinematicDB.afkTurn, EzCinematicDB.afkTilt, EzCinematicDB.afkZoom = 0, 0, 0
yaw, pitch, camZoom = 0, 0, 15
goAway()
wait(3)
wait(5)
check(near(yaw, 0), "turn 0 keeps the camera still")
check(math.abs(pitch) < 1e-6, "tilt 0 keeps it level")
check(math.abs(camZoom - 15) < 1e-6, "zoom 0 keeps your zoom")
comeBack()
EzCinematicDB.afkTurn, EzCinematicDB.afkTilt, EzCinematicDB.afkZoom = 90, 8, 30

-- The same top tilt speed whatever its size; a bigger tilt still reaches its size.
local function tiltRun(size, seconds)
    EzCinematicDB.afkTilt = size
    pitch, pitchRate = 0, 0
    goAway()
    wait(2.1)
    local top, highest, last = 0, 0, pitch
    for _ = 1, seconds * 10 do
        wait(0.1)
        top = math.max(top, math.abs(pitch - last) / 0.1)
        highest = math.max(highest, -pitch)
        last = pitch
    end
    comeBack()
    wait(1)
    return top, highest
end
local slowTop, slowHigh = tiltRun(12, 40)
local bigTop, bigHigh = tiltRun(30, 100)
check(math.abs(slowTop - bigTop) < 0.25, string.format("same top tilt speed at 12° and 30°: %.2f vs %.2f", slowTop, bigTop))
check(slowHigh > 11 and bigHigh > 29, string.format("each reaches its tilt: %.1f, %.1f", slowHigh, bigHigh))
EzCinematicDB.afkTilt = 12

-- The same top zoom speed (share of your distance) whatever its size; each reaches its size.
local function zoomRun(percent, seconds)
    EzCinematicDB.afkZoom = percent
    camZoom = 15
    goAway()
    wait(2.1)
    local top, closest, last = 0, 15, camZoom
    for _ = 1, seconds * 10 do
        wait(0.1)
        top = math.max(top, math.abs(camZoom - last) / 0.1 / 15 * 100)
        closest = math.min(closest, camZoom)
        last = camZoom
    end
    comeBack()
    check(math.abs(camZoom - 15) < 1e-6, "zoom back exactly after " .. percent .. "%: " .. camZoom)
    return top, closest
end
local smallTop, smallClose = zoomRun(30, 60)
local bigZoomTop, bigClose = zoomRun(60, 120)
check(math.abs(smallTop - bigZoomTop) < 0.15,
    string.format("same top zoom speed at 30%% and 60%%: %.2f vs %.2f %%/s", smallTop, bigZoomTop))
check(smallClose < 15 * 0.71 and bigClose < 15 * 0.41, string.format("each reaches its zoom: %.2f, %.2f", smallClose, bigClose))
EzCinematicDB.afkZoom = 30

-- First person: nothing to zoom in on.
camZoom = 0
goAway()
wait(10)
eq(camZoom, 0, "no zoom in first person")
comeBack()
camZoom = 15
wait(1)

SlashCmdList.EZCINEMATIC("afk test")
check(on() and catcher():IsShown(), "/cine afk test starts it")
before = #sent
key("W")
check(not on(), "test ends with a key")
eq(#sent, before, "test sends nothing (not AFK)")

-- Blocked camera turn: falls back without the way back.
goAway()
wait(3)
fire("ADDON_ACTION_BLOCKED", "EzCinematic", "FlipCameraYaw()")
local blockedAt = yaw
wait(2)
check(near(yaw, blockedAt), "no more FlipCameraYaw once blocked")
comeBack()
check(not on(), "still leaves after a block")

comeBack()

---------------------------------------------------------------------------
-- Fishing scene
---------------------------------------------------------------------------
local function fishCard() return _G.EzCinematicFishCard end
local function soundWrites()
    local n = 0
    for name, times in pairs(writes) do
        if name:find("^Sound_") then n = n + times end
    end
    return n
end

wait(3) -- the volume fade back from AFK mode lands first
load(false) -- a fresh login: the blocked camera turn above is forgotten
eq(EzCinematicDB.fishScene, false, "Fishing scene is off by default")
cast()
check(not on(), "off: a cast changes nothing")
stopFishing("idle")

SlashCmdList.EZCINEMATIC("fish on")
eq(EzCinematicDB.fishScene, true, "/cine fish on")
local function off(a, b) return ((a - b + 180) % 360) - 180 end -- signed degrees from b to a
local sound = soundWrites()
local framed = yaw
cast()
check(on(), "a cast starts the scene")
check(not uiShown, "interface hidden while fishing")
eq(EzCinematicDB.fishMode, true, "fishMode saved")
eq(EzCinematicDB.keepSound, true, "volumes left to EzFishing")
check(not catcher():IsShown(), "no key catcher: the Cast/Hook key is yours")
check(fishCard():IsShown(), "fishing card shown")
eq(fishCard().info.text, "No catch yet", "card before a catch")
wait(0.5)
check(math.abs(off(yaw, framed)) < 0.2, "the sway starts from still: " .. off(yaw, framed))
local swayMax, swayMin = 0, 0
for _ = 1, 60 do
    wait(0.5)
    local d = off(yaw, framed)
    swayMax, swayMin = math.max(swayMax, d), math.min(swayMin, d)
end
check(swayMax > 10 and swayMin < -10, "the camera sways both ways: " .. swayMin .. " to " .. swayMax)
check(swayMax <= EzCinematicDB.fishSway + 1e-6 and swayMin >= -EzCinematicDB.fishSway - 1e-6,
    "the sway stays within its swing (no full turn)")
check(EzCinematicDB.fishYaw ~= nil, "sway saved for a /reload")
cast()
check(on(), "a recast keeps it on")

fishing.session = { casts = 2, catches = 3, escapes = 1, perHour = 41.6, last = "Raw Brilliant Smallfish" }
tellFishing("stats")
eq(fishCard().info.text, "3 catches" .. ns.DOT .. "42 an hour" .. ns.DOT .. "1 got away", "card counts")
check(fishCard().detail.text:find("Last: Raw Brilliant Smallfish", 1, true), "card names the last catch")
tellFishing("lure")
check(fishCard().detail.text:find("Lure ran out", 1, true), "card says the lure ran out")
fishing.session.lure = 125
wait(1.1)
check(fishCard().detail.text:find("Lure 2:05", 1, true), "card counts the lure down")
check(not fishCard().detail.text:find("ran out", 1, true), "a new lure clears the warning")

fire("PLAYER_STARTED_MOVING")
check(not on() and uiShown, "walking off ends it")
check(near(yaw, framed), "the camera is back where you framed it: " .. off(yaw, framed))
eq(EzCinematicDB.fishYaw, nil, "sway cleared")
check(not fishCard():IsShown(), "card gone")
cast()
check(on(), "the next cast brings it back")
stopFishing("idle")
check(not on() and uiShown, "the end of fishing ends it")
eq(soundWrites(), sound, "the scene never writes a volume (EzFishing would keep it as yours)")
eq(EzCinematicDB.keepSound, nil, "keepSound cleared")

-- Combat, Epic battle or not.
EzCinematicDB.epicBattle = true
cast()
fire("PLAYER_REGEN_DISABLED")
check(not on(), "combat ends the scene even with Epic battle")
stopFishing("combat")
EzCinematicDB.epicBattle = false

-- Left by hand (the key, Esc): no comeback until this fishing ends.
cast()
EzCinematic_Toggle()
check(not on(), "left by hand")
cast()
check(not on(), "no comeback while still fishing")
stopFishing("idle")
cast()
check(on(), "the next fishing starts it again")
stopFishing("idle")

-- Cinematic mode by hand before fishing: left alone.
EzCinematic_Toggle()
cast()
eq(EzCinematicDB.fishMode, nil, "hand-made cinematic mode isn't taken over")
stopFishing("idle")
check(on(), "the end of fishing leaves hand-made cinematic mode on")
EzCinematic_Toggle()

-- Cinematic mode by hand while EzFishing's mix is on: volumes left to EzFishing too.
SlashCmdList.EZCINEMATIC("fish off")
cast()
sound = soundWrites()
EzCinematic_Toggle()
check(on(), "on by hand while fishing")
EzCinematic_Toggle()
eq(soundWrites(), sound, "by hand while fishing: no volume written")
stopFishing("idle")
SlashCmdList.EZCINEMATIC("fish on")

-- /reload in the scene.
framed = yaw
cast()
wait(10)
check(not near(yaw, framed), "swayed before the reload")
sound = soundWrites()
load(true)
fishing.active = false
check(not on() and uiShown, "login restore after a /reload while fishing")
check(near(yaw, framed), "sway put back after the reload: " .. off(yaw, framed))
eq(EzCinematicDB.fishMode, nil, "fishMode cleared after the reload")
eq(EzCinematicDB.keepSound, nil, "keepSound cleared after the reload")
eq(soundWrites(), sound, "the reload restore writes no volume")
cast()
check(on(), "fishing after the reload starts it")
SlashCmdList.EZCINEMATIC("fish off")
check(not on(), "/cine fish off ends it")
stopFishing("idle")

-- The same top speed whatever the size, and no jump when it changes mid-scene.
local function topSpeed(swing, seconds)
    EzCinematicDB.fishSway = swing
    cast()
    wait(8) -- past the ease-in
    local top, last = 0, yaw
    for _ = 1, seconds * 10 do
        wait(0.1)
        top = math.max(top, math.abs(off(yaw, last)) / 0.1)
        last = yaw
    end
    stopFishing("idle")
    return top
end
local slow, wide = topSpeed(15, 40), topSpeed(45, 100)
check(math.abs(slow - wide) < 0.3, string.format("same top speed at 15° and 45°: %.2f vs %.2f", slow, wide))
check(slow < 3.5, string.format("gentle: %.2f degrees a second", slow))
EzCinematicDB.fishSway = 15
cast()
wait(20)
EzCinematicDB.fishSway = 45
local top, last = 0, yaw
for _ = 1, 200 do
    wait(0.1)
    top = math.max(top, math.abs(off(yaw, last)) / 0.1)
    last = yaw
end
check(top < 5, string.format("resizing mid-scene doesn't jump: %.2f degrees a second", top))
stopFishing("idle")

-- Sway off: the camera stays still.
SlashCmdList.EZCINEMATIC("fish on")
EzCinematicDB.fishSway = 0
framed = yaw
cast()
wait(10)
check(near(yaw, framed), "sway 0 keeps the camera still")
stopFishing("idle")

-- The game blocks FlipCameraYaw: no sway.
EzCinematicDB.fishSway = 15
fire("ADDON_ACTION_BLOCKED", "EzCinematic", "FlipCameraYaw()")
framed = yaw
cast()
wait(10)
check(on() and near(yaw, framed), "blocked camera turn: the scene stays, without the sway")
stopFishing("idle")

---------------------------------------------------------------------------
-- Flight scene
---------------------------------------------------------------------------
load(false) -- a fresh login: the blocked camera turn above is forgotten
EzCinematicDB.fishScene = false
local function flightCard() return _G.EzCinematicFlightCard end
local ROUTE = "Southshore, Hillsbrad>Ironforge, Dun Morogh"
local function takeOff()
    TakeTaxiNode(2)
    onTaxi = true
    fire("PLAYER_CONTROL_LOST")
    wait(0.3)
end
local function land()
    onTaxi = false
    fire("PLAYER_CONTROL_GAINED")
end

eq(EzCinematicDB.flight, false, "Flight scene is off by default")
takeOff()
check(not on(), "off: a flight changes nothing")
wait(40)
land()
eq(EzCinematicDB.flightTimes and EzCinematicDB.flightTimes[ROUTE], 40, "a route's time is learned even with the scene off")
EzCinematicDB.flightTimes = nil

SlashCmdList.EZCINEMATIC("flight on")
eq(EzCinematicDB.flight, true, "/cine flight on")
yaw, pitch, camZoom = 0, 0, 15
sound = soundWrites()
takeOff()
check(on(), "a flight starts the scene")
check(not uiShown, "interface hidden in flight")
eq(EzCinematicDB.flightMode, true, "flightMode saved")
eq(EzCinematicDB.keepSound, nil, "cinematic sound mix in flight")
check(not catcher():IsShown(), "no key catcher in flight")
check(flightCard():IsShown(), "flight card shown")
eq(flightCard().title.text, "Ironforge", "card: where to")
check(flightCard().info.text:find("Flying from Southshore", 1, true), "card: where from")
check(flightCard().info.text:find("in the air 0:00", 1, true), "card: first flight counts up: " .. flightCard().info.text)
wait(20)
check(not near(yaw, 0), "the camera turns in flight")
check(pitch < -1 and camZoom < 15, "and tilts and zooms")
check(flightCard().info.text:find("in the air 0:[12]%d"), "card counts up: " .. flightCard().info.text)
wait(75)
land()
check(not on() and uiShown, "landing ends it")
check(near(yaw, 0) and math.abs(camZoom - 15) < 1e-6, "camera back after landing")
check(not flightCard():IsShown(), "flight card gone")
eq(EzCinematicDB.flightTimes[ROUTE], 95, "the route's time is learned")
check(soundWrites() > sound, "the sound mix faded in and back")
wait(3)

-- The same route again: a countdown.
takeOff()
wait(10)
check(flightCard().info.text:find("1:25 left", 1, true), "known route counts down: " .. flightCard().info.text)

-- A /reload in the air: back on after it, same route and start.
load(true)
check(not on(), "the login restore ends it")
wait(1.5)
check(on(), "still flying after the reload: the scene starts again")
check(flightCard().info.text:find("1:2", 1, true), "same route and start after the reload: " .. flightCard().info.text)

-- Landing seen without PLAYER_CONTROL_GAINED.
onTaxi = false
wait(1.1)
check(not on(), "no longer on the taxi ends it")
wait(3)

-- Left by hand: stays off until landing.
takeOff()
EzCinematic_Toggle()
check(not on(), "left by hand in flight")
fire("PLAYER_CONTROL_LOST")
wait(1)
check(not on(), "no comeback during that flight")
land()
takeOff()
check(on(), "the next flight starts it again")

-- Combat, even with Epic battle.
EzCinematicDB.epicBattle = true
fire("PLAYER_REGEN_DISABLED")
check(not on(), "combat ends the Flight scene")
EzCinematicDB.epicBattle = false
land()

-- Cinematic mode by hand: left alone.
EzCinematic_Toggle()
takeOff()
eq(EzCinematicDB.flightMode, nil, "hand-made cinematic mode isn't taken over")
land()
check(on(), "landing leaves hand-made cinematic mode on")
EzCinematic_Toggle()

-- A flight with no route picked (a quest flight): no card title, still the scene.
onTaxi = true
fire("PLAYER_CONTROL_LOST")
wait(0.3)
check(on(), "a flight without a picked route starts it too")
eq(flightCard().title.text, "In flight", "card without a route")
SlashCmdList.EZCINEMATIC("flight off")
check(not on(), "/cine flight off ends it")
land()

print(string.format("%d checks, %d failed", checks, failed))
if failed > 0 then os.exit(1) end
