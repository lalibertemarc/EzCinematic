-- EzCinematic: the slow camera movement of AFK mode and the Flight scene. The camera turns around
-- your character (db.afkTurn seconds a turn) while it pulls back to show the place and eases in
-- again (db.afkPull percent). Everything it does is counted and undone at the end, also after a
-- /reload (Core's login restore puts the rest back; this file the camera). One scene at a time
-- uses it.
local addonName, ns = ...

local M = ns.MOTION
local GetCVar = C_CVar.GetCVar

local running     -- a scene is moving the camera
local turned = 0  -- degrees the camera has turned this time (FlipCameraYaw)
local flipOK = FlipCameraYaw ~= nil -- false once the game blocked it: MoveViewLeftStart instead
local moving      -- MoveViewLeftStart is turning the camera

---------------------------------------------------------------------------
-- Camera turn
---------------------------------------------------------------------------
-- FlipCameraYaw (Blizzard's "Flip camera" binding) turns the view by a number of degrees at
-- once; a little each frame is a smooth turn whose total is known, so coming back turns the
-- camera exactly back to where you left it. Without it (blocked or missing), MoveViewLeftStart
-- turns it as ElvUI's AFK screen does, and the camera stays where it stopped.

-- Degrees a second (0 = still).
local function Rate()
    local seconds = tonumber(ns.db.afkTurn) or 0
    if seconds <= 0 then return 0 end
    return 360 / seconds
end

local function StartTurning()
    local rate = Rate()
    if rate == 0 or flipOK or not MoveViewLeftStart then return end
    -- Its speed is a share of the keyboard turn speed (degrees a second).
    local full = tonumber(GetCVar("cameraYawMoveSpeed")) or 180
    if full <= 0 then full = 180 end
    MoveViewLeftStart(rate / full)
    moving = true
end

-- Shortest way back: never more than half a turn.
local function TurnBack(degrees)
    degrees = degrees % 360
    if degrees == 0 or not flipOK then return end
    FlipCameraYaw(degrees > 180 and 360 - degrees or -degrees)
end

local function StopTurning()
    if moving then
        MoveViewLeftStop()
        moving = false
    end
    TurnBack(turned)
    turned = 0
    ns.db.camYaw = nil
end

---------------------------------------------------------------------------
-- Pull back
---------------------------------------------------------------------------
-- The camera eases out from where you left it, then in and out again between M.near yards (or your
-- own distance, if that's farther) and db.afkPull percent past it, at M.pullSpeed yards a second
-- at most: a longer way takes longer, not faster. It never comes closer than you left it.
-- There is no tilt on purpose. Looking up means the camera swings down (MoveViewDownStart), and
-- once it reaches the ground the game slides it into your character's feet; the game doesn't tell
-- the camera's angle either, so a tilt can only be guessed and drifts over a long time away.
local from           -- zoom distance at the start (nil = the zoom is left alone)
local pulled = 0     -- yards pulled back so far (CameraZoomOut/In)
local phase = 0      -- radians: 0 = nearest, pi = farthest

-- Zooms in by up to `yards`, never past `floor` yards from you, whatever the count says (the game
-- may have stopped a step out). Returns how far it went.
local function ZoomIn(yards, floor)
    local at = tonumber(GetCameraZoom())
    if at and floor then yards = math.min(yards, at - floor) end
    if yards <= 1e-6 then return 0 end
    CameraZoomIn(yards)
    return yards
end

local function StartPull()
    from, pulled, phase = nil, 0, 0
    if not (GetCameraZoom and CameraZoomIn and CameraZoomOut) then return end
    local at = tonumber(GetCameraZoom())
    -- First person stays first person.
    if at and at >= M.zoomMin then
        from = at
        ns.db.camFrom = from -- for a /reload
    end
end

local function Pull(elapsed)
    if not from then return end
    local percent = tonumber(ns.db.afkPull) or 0
    if percent <= 0 then return end
    local near = math.max(from, M.near)
    -- As far as the game lets the camera go (15 yards times this CVar).
    local limit = M.zoomBase * (tonumber(GetCVar("cameraDistanceMaxZoomFactor")) or 1) - 1
    local far = math.max(near, math.min(near * (1 + percent / 100), M.far, limit))
    -- The first way out starts at your own distance; after it, near and far.
    local low = phase < math.pi and from or near
    local span = far - low
    if span < 0.1 then return end
    phase = phase + 2 * M.pullSpeed / span * elapsed
    local step = low - from + span * (1 - math.cos(phase)) / 2 - pulled
    if math.abs(step) < 0.01 then return end
    if step > 0 then
        CameraZoomOut(step)
        pulled = pulled + step
    else
        pulled = pulled - ZoomIn(-step, from)
    end
    ns.db.camPulled = pulled -- for a /reload
end

---------------------------------------------------------------------------
-- What the scenes call
---------------------------------------------------------------------------
-- Starts turning and pulling back from where the camera is now.
function ns.MotionStart()
    local db = ns.db
    running, turned = true, 0
    db.camYaw, db.camPulled, db.camFrom = nil, nil, nil
    StartPull()
    StartTurning()
end

-- Each frame while it runs.
function ns.MotionUpdate(elapsed)
    if not running then return end
    Pull(elapsed)
    if flipOK then
        local rate = Rate()
        if rate > 0 then
            local step = rate * elapsed
            FlipCameraYaw(step)
            turned = (turned + step) % 360
            ns.db.camYaw = turned -- for a /reload
        end
    end
end

-- Everything the camera did, undone.
function ns.MotionStop()
    if not running then return end
    running = false
    StopTurning()
    if from then ZoomIn(pulled, from) end
    from, pulled = nil, 0
    ns.db.camPulled, ns.db.camFrom = nil, nil
end

-- FlipCameraYaw works (not missing, not blocked by the game): the Fishing scene's sway uses it too.
function ns.CanFlipCamera() return flipOK end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("ADDON_ACTION_BLOCKED")
events:RegisterEvent("ADDON_ACTION_FORBIDDEN")
events:SetScript("OnEvent", function(_, event, arg1, arg2)
    local db = ns.db
    if not db then return end
    if event == "PLAYER_ENTERING_WORLD" then
        -- A loading screen while it runs (a boat, a portal) changes nothing.
        if running then return end
        -- A /reload while it ran: Core's login restore has put everything back but the camera
        -- (arg2 = isReloadingUi). After a relog the camera starts behind you anyway.
        if db.camYaw or db.camPulled then
            if arg2 then
                -- Whatever the camera was doing may still be running through the reload.
                if MoveViewLeftStop then MoveViewLeftStop() end
                TurnBack(tonumber(db.camYaw) or 0)
                if db.camPulled and db.camFrom and GetCameraZoom and CameraZoomIn then
                    ZoomIn(db.camPulled, db.camFrom)
                end
            end
            db.camYaw, db.camPulled, db.camFrom = nil, nil, nil
        end
    elseif arg1 == addonName and type(arg2) == "string" and arg2:find("FlipCameraYaw", 1, true) then
        -- The game won't let addons turn the camera this way: ElvUI's way instead, without the
        -- exact way back.
        if flipOK then
            flipOK = false
            turned = 0
            db.camYaw = nil
            if running then StartTurning() end
            ns.Print("The game blocked the camera turn; using another way. The camera stays where it stops at the end.")
        end
    end
end)

