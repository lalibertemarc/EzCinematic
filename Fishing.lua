-- EzCinematic: Fishing scene (needs EzFishing). Your cast puts you in cinematic mode: the
-- interface, names and nameplates step aside and the graphics go up, leaving you, the water and
-- the bobber. It ends when EzFishing's fishing mode does (a while after your last cast, or the
-- pole comes off), when you walk off, or when combat starts (Epic battle or not); the next cast
-- brings it back. Unlike AFK mode there's no key catcher and no full turn: your Cast/Hook key and
-- double right-click stay yours, and the camera only sways gently left and right of the view you
-- framed (db.fishSway degrees), so the bobber stays in sight. The volumes are EzFishing's (its splash mix) and
-- are never touched here. A small card at the bottom says where you fish and what you caught.
-- Cinematic mode you turned on yourself is left alone.
local _, ns = ...

local active    -- the scene is on (it turned cinematic mode on)
local dismissed -- cinematic mode ended some other way (the key, Esc) while fishing: no comeback
                -- until EzFishing's fishing mode ends
local lureOut   -- EzFishing said the lure ran out (until a lure is on again)

local function API() return EzFishingAPI end

---------------------------------------------------------------------------
-- Camera sway: swing * sin(phase), eased in over F.swayRamp so it starts from still. Its top speed
-- is always F.swaySpeed degrees a second, whatever the swing: a wider sway takes longer to go
-- across instead of going faster (the phase moves at swaySpeed / swing radians a second). A swing
-- changed mid-scene eases to its new size (F.swayResize degrees a second), with no jump.
-- FlipCameraYaw a little each frame, counted (`swayed`, db.fishYaw for a /reload), and turned back
-- by exactly that when the scene ends. Nothing when the game won't let FlipCameraYaw run.
---------------------------------------------------------------------------
local F = ns.FISH
local swayed, swayTime, phase, size = 0, 0, 0, 0

local function Sway(elapsed)
    local swing = tonumber(ns.db.fishSway) or 0
    if not ns.CanFlipCamera() then return end
    if swing <= 0 and size <= 0 and math.abs(swayed) < 1e-4 then return end
    swayTime = swayTime + elapsed
    -- The size eases toward the setting; the speed along the wave follows the size.
    local grow = F.swayResize * elapsed
    size = size + math.max(-grow, math.min(grow, swing - size))
    if size > 0.01 then phase = phase + F.swaySpeed / size * elapsed end
    local ramp = math.min(swayTime / F.swayRamp, 1)
    ramp = ramp * ramp * (3 - 2 * ramp) -- smoothstep
    local want = size * ramp * math.sin(phase)
    local step = want - swayed
    if math.abs(step) < 1e-4 then return end
    FlipCameraYaw(step)
    swayed = want
    ns.db.fishYaw = swayed
end

local function SwayBack(degrees)
    degrees = tonumber(degrees) or 0
    if math.abs(degrees) > 1e-4 and ns.CanFlipCamera() then FlipCameraYaw(-degrees) end
end

local function StopSway()
    SwayBack(swayed)
    swayed = 0
    if ns.db then ns.db.fishYaw = nil end
end

---------------------------------------------------------------------------
-- Card (Card.lua): where, how many, the last catch and the lure.
---------------------------------------------------------------------------
local card = ns.NewCard("EzCinematicFishCard")
local DOT = ns.DOT

local function Plural(n, one, many) return n .. " " .. (n == 1 and one or many) end

function card:Refresh()
    local api = API()
    local s = api and api.Session and api.Session() or {}
    local catches, escapes = tonumber(s.catches) or 0, tonumber(s.escapes) or 0
    local info
    if catches == 0 then
        info = "No catch yet"
    else
        info = Plural(catches, "catch", "catches")
        if s.perHour then info = info .. DOT .. string.format("%d an hour", math.floor(s.perHour + 0.5)) end
    end
    if escapes > 0 then info = info .. DOT .. escapes .. " got away" end
    local parts = {}
    if type(s.last) == "string" then parts[#parts + 1] = "Last: " .. s.last end
    local lure = tonumber(s.lure)
    if lure then
        lureOut = nil
        parts[#parts + 1] = "Lure " .. ns.AwayTime(lure)
    elseif lureOut then
        parts[#parts + 1] = ns.CARD.badColor .. "Lure ran out|r"
    end
    self:SetLines(ns.PlaceText(), info, table.concat(parts, DOT))
end

-- Once a second while the scene is on: the lure's time left.
local driver = CreateFrame("Frame", nil, WorldFrame) -- keeps updating with the interface hidden
local tick = 0
local function OnUpdate(_, elapsed)
    Sway(elapsed)
    tick = tick - elapsed
    if tick > 0 then return end
    tick = 1
    if card:IsShown() then card:Refresh() end
end

---------------------------------------------------------------------------
-- Start / leave
---------------------------------------------------------------------------
local function Cleanup()
    active = false
    ns.db.fishMode = nil
    driver:SetScript("OnUpdate", nil)
    card:Close()
    StopSway()
end

local function Start()
    local db = ns.db
    ns.CloseControls()
    if not ns.EnterCinematic(true) then return end -- true: the volumes stay EzFishing's
    active = true
    db.fishMode = true
    if db.fishCard then
        card:Refresh()
        card:Open()
    end
    tick = 1
    swayed, swayTime, phase = 0, 0, 0
    size = tonumber(db.fishSway) or 0
    db.fishYaw = nil
    driver:SetScript("OnUpdate", OnUpdate)
end

local function Leave()
    if not active then return end
    Cleanup()
    ns.ExitCinematic()
end

-- Cinematic mode is ending, for any reason (Core's Restore). Ended some other way than by the
-- scene itself while you're still fishing: it waits for the fishing to end.
function ns.StopFishScene()
    if active then
        Cleanup()
        local api = API()
        if api and api.IsActive and api.IsActive() then dismissed = true end
    end
    if ns.db then ns.db.fishMode = nil end
end

function ns.FishSceneActive() return active == true end

local function CanStart(db)
    return db.fishScene and not active and not dismissed and not db.saved and not InCombatLockdown()
end

-- EzFishingAPI.Register's listener.
local function OnFishing(kind)
    local db = ns.db
    if not db then return end
    if kind == "cast" then
        if CanStart(db) then Start() end
    elseif kind == "stop" then
        dismissed, lureOut = nil, nil
        Leave()
    elseif kind == "lure" then
        lureOut = true
        if card:IsShown() then card:Refresh() end
    elseif kind == "stats" then
        if card:IsShown() then card:Refresh() end
    end
end

-- The options page's checkbox and /cine fish on|off.
function ns.FishChanged(on)
    if not on then Leave() end
end

function ns.FishCommand(cmd)
    local db = ns.db
    if not API() then return ns.Print("The Fishing scene needs EzFishing.") end
    local arg = cmd:match("^fish%s+(%a+)$")
    if arg == "on" then
        db.fishScene = true
    elseif arg == "off" then
        db.fishScene = false
    elseif cmd == "fish" then
        db.fishScene = not db.fishScene
    else
        return ns.Print("/cine fish [on|off]")
    end
    if ns.fishSetting then ns.fishSetting:NotifyUpdate() end
    ns.FishChanged(db.fishScene)
    ns.Print(db.fishScene and "Fishing scene on: your next cast hides the interface. It comes back when you walk off or stop fishing."
        or "Fishing scene off.")
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_STARTED_MOVING")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:SetScript("OnEvent", function(_, event, _, isReloadingUi)
    if event == "PLAYER_LOGIN" then
        -- EzFishing is an optional dependency: loaded by now if it's going to be.
        local api = API()
        if api and api.Register then api.Register(OnFishing) end
    elseif event == "PLAYER_ENTERING_WORLD" then
        -- A /reload in the scene: the camera keeps its sway through it; put it back. After a relog
        -- the camera starts fresh.
        local db = ns.db
        if not db or active then return end
        if db.fishYaw and isReloadingUi then SwayBack(db.fishYaw) end
        db.fishYaw = nil
    elseif event == "PLAYER_STARTED_MOVING" then
        -- Walking off: the scene ends at once rather than when EzFishing's mode times out. Your
        -- next cast starts it again.
        Leave()
    end
end)
