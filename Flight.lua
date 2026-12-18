-- EzCinematic: Flight scene. Take a flight path and cinematic mode turns itself on: the interface
-- and names step aside, the sound fades to your cinematic mix, and the camera moves as in AFK mode
-- (Motion.lua, the same Camera turn / tilt / zoom settings). A small card at the bottom says where
-- you're flying and how long is left. Landing brings everything back. You can't steer on a flight,
-- so there's no key catcher: your cinematic key (or Esc) still leaves, and then it stays off until
-- you land. Combat ends it too. Cinematic mode you turned on yourself is left alone.
--
-- The game has no flight-time API, so each route's time is learned the first time you fly it
-- (account-wide db.flightTimes["From>To"] = seconds): the first flight shows the time flown, later
-- ones a countdown.
local _, ns = ...

local F = ns.FLIGHT

local active     -- the scene is on (it turned cinematic mode on)
local dismissed  -- cinematic mode ended some other way during this flight: no comeback until landing
local route      -- { from, to } of the flight being taken (from the flight master's window)
local flying     -- on a flight path (from the taxi start to landing), scene or not
local since      -- GetTime() at the flight's start

local function OnTaxi() return UnitOnTaxi("player") and true or false end

---------------------------------------------------------------------------
-- Route (the flight master's window calls TakeTaxiNode with the picked node)
---------------------------------------------------------------------------
local function NodeName(i)
    local name = TaxiNodeName and TaxiNodeName(i)
    if type(name) ~= "string" or name == "" or (issecretvalue and issecretvalue(name)) then return nil end
    return name
end

local function CurrentNode()
    if not NumTaxiNodes or not TaxiNodeGetType then return nil end
    for i = 1, NumTaxiNodes() do
        if TaxiNodeGetType(i) == "CURRENT" then return NodeName(i) end
    end
end

local function Picked(index)
    local to = NodeName(index)
    if not to then return end
    route = { from = CurrentNode(), to = to, at = GetTime() }
    if ns.db then ns.db.flightRoute = route end -- for a /reload in the air
end

local function RouteKey(r)
    return r and r.from and r.to and (r.from .. ">" .. r.to) or nil
end

-- "Ironforge, Dun Morogh" -> "Ironforge"
local function Short(name)
    return name and (name:match("^([^,]+)") or name) or nil
end

---------------------------------------------------------------------------
-- Card (Card.lua): where to, time left, where you are now.
---------------------------------------------------------------------------
local card = ns.NewCard("EzCinematicFlightCard")
local DOT = ns.DOT

local function Known()
    local key = RouteKey(route)
    return key and ns.db.flightTimes and tonumber(ns.db.flightTimes[key])
end

function card:Refresh()
    local flown = GetTime() - (since or GetTime())
    local title = route and Short(route.to) or "In flight"
    local info
    local from = route and Short(route.from)
    if route then info = from and ("Flying from " .. from) or "Flying" end
    local known = Known()
    local clock
    if known then
        local left = known - flown
        clock = left > 0 and (ns.AwayTime(left) .. " left") or "Landing"
    else
        clock = "in the air " .. ns.AwayTime(flown)
    end
    info = info and (info .. DOT .. clock) or clock
    self:SetLines(title, info, ns.PlaceText())
end

---------------------------------------------------------------------------
-- Start / leave
---------------------------------------------------------------------------
local driver = CreateFrame("Frame", nil, WorldFrame) -- keeps updating with the interface hidden
local tick = 0

local Landed

local function OnUpdate(_, elapsed)
    ns.MotionUpdate(elapsed)
    tick = tick - elapsed
    if tick > 0 then return end
    tick = 1
    if not OnTaxi() then return Landed() end
    if card:IsShown() then card:Refresh() end
end

local function Cleanup()
    active = false
    ns.db.flightMode = nil
    driver:SetScript("OnUpdate", nil)
    card:Close()
    ns.MotionStop()
end

local function Start()
    local db = ns.db
    ns.CloseControls()
    if not ns.EnterCinematic() then return end
    active, tick = true, 1
    db.flightMode = true
    if db.flightCard then
        card:Refresh()
        card:Open()
    end
    ns.MotionStart()
    driver:SetScript("OnUpdate", OnUpdate)
end

local function CanStart(db)
    return db.flight and flying and not active and not dismissed and not db.saved
        and not InCombatLockdown() and OnTaxi()
end

-- The flight began: try for a few seconds (UnitOnTaxi can turn true a moment after control goes).
local function TakeOff(resumed)
    local db = ns.db
    if not db or flying then return end
    local tries = 0
    local function Try()
        if flying or not OnTaxi() then
            tries = tries + 1
            if not flying and tries < F.startTries then C_Timer.After(F.startGap, Try) end
            return
        end
        flying, dismissed = true, nil
        local saved = db.flightRoute
        if not resumed then
            -- A route picked a moment ago is this flight's; an old one isn't.
            if not (route and route.at and GetTime() - route.at < F.routeWait) then route = nil end
            since = GetTime()
            db.flightStart = since
        else
            route = type(saved) == "table" and saved or nil
            since = tonumber(db.flightStart) or GetTime()
            if since > GetTime() then since = GetTime() end -- a new game session
        end
        db.flightRoute = route
        if CanStart(db) then Start() end
    end
    Try()
end

-- Landed (control back, or no longer on the taxi): learn the route's time, then leave.
function Landed()
    if not flying then return end
    local db = ns.db
    flying, dismissed = false, nil
    local key = RouteKey(route)
    local flown = since and GetTime() - since
    if key and flown and flown >= F.minTime then
        db.flightTimes = db.flightTimes or {}
        db.flightTimes[key] = math.floor(flown + 0.5)
    end
    route, since = nil, nil
    db.flightRoute, db.flightStart = nil, nil
    if active then
        Cleanup()
        ns.ExitCinematic()
    end
end

-- Cinematic mode is ending, for any reason (Core's Restore). Ended some other way than landing
-- while still in the air: it waits for the landing.
function ns.StopFlightScene()
    if active then
        Cleanup()
        if flying then dismissed = true end
    end
    if ns.db then ns.db.flightMode = nil end
end

-- The options page's checkbox and /cine flight on|off.
function ns.FlightChanged(on)
    local db = ns.db
    if on then
        if CanStart(db) then Start() end
    elseif active then
        Cleanup()
        ns.ExitCinematic()
    end
end

function ns.FlightCommand(cmd)
    local db = ns.db
    local arg = cmd:match("^flight%s+(%a+)$")
    if arg == "on" then
        db.flight = true
    elseif arg == "off" then
        db.flight = false
    elseif cmd == "flight" then
        db.flight = not db.flight
    else
        return ns.Print("/cine flight [on|off]")
    end
    if ns.flightSetting then ns.flightSetting:NotifyUpdate() end
    ns.FlightChanged(db.flight)
    ns.Print(db.flight and "Flight scene on: on a flight path, cinematic mode turns on and the camera moves slowly around you until you land."
        or "Flight scene off.")
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
if TakeTaxiNode then hooksecurefunc("TakeTaxiNode", Picked) end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_CONTROL_LOST")
events:RegisterEvent("PLAYER_CONTROL_GAINED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:SetScript("OnEvent", function(_, event)
    local db = ns.db
    if not db then return end
    if event == "PLAYER_CONTROL_LOST" then
        TakeOff(false)
    elseif event == "PLAYER_CONTROL_GAINED" then
        if flying and not OnTaxi() then Landed() end
    elseif event == "PLAYER_ENTERING_WORLD" then
        if active or flying then return end -- a loading screen in the air changes nothing
        db.flightMode = nil
        -- A /reload in the air: Core's login restore has ended cinematic mode; still flying,
        -- the scene starts again (same route, same start).
        if OnTaxi() then
            C_Timer.After(F.resumeDelay, function()
                if OnTaxi() then TakeOff(true) end
            end)
        else
            db.flightRoute, db.flightStart = nil, nil
        end
    end
end)
