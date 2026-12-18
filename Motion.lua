-- EzCinematic: the slow camera movement of AFK mode and the Flight scene. The camera turns around
-- your character (db.afkTurn seconds a turn), rises toward the sky and back (db.afkTilt degrees) and
-- eases in toward you and back out (db.afkZoom percent), each at a fixed gentle top speed whatever
-- its size. Everything it does is counted and undone at the end, also after a /reload (Core's login
-- restore puts the rest back; this file the camera). One scene at a time uses it.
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
-- Tilt and zoom
---------------------------------------------------------------------------
-- Tilt: the camera rises slowly from your own framing toward the horizon and the sky, db.afkTilt
-- degrees at most, and settles back; it never looks further down than you left it. Its top speed
-- is always M.tiltSpeed degrees a second, whatever the size: a bigger tilt takes longer to go up
-- and back (`tiltPhase` moves at 2 * tiltSpeed / size radians a second) instead of going faster. In WoW "view up" lifts the camera to look down at the ground, so the sky is
-- MoveViewDownStart (the camera dips and looks up) and the way back is MoveViewUpStart.
-- FlipCameraYaw has no tilting twin, so they run at a speed (a share of cameraPitchMoveSpeed,
-- degrees a second) following the wave's own speed, plus a gentle pull toward where it should be,
-- and the tilt is counted from the speeds given (`tilted`, degrees skyward). The game is only told
-- again once the speed is off by M.tiltChange of that top speed (about once a second), so
-- the motion stays smooth.
-- Coming back runs it the other way for M.tiltBack s: back within a degree or so (frame timing;
-- the game's tilt limit can stop it early). Zoom: the camera eases in by db.afkZoom percent and back
-- out (CameraZoomIn/Out, as DialogueUI does), each step counted, so coming back zooms out by exactly
-- what went in. Like the tilt, its top speed is fixed, M.zoomSpeed percent of your distance a second
-- (`zoomPhase` moves at 2 * zoomSpeed / percent): a bigger zoom takes longer, not faster.
local tilted, tiltDir, tiltSpeed, tiltPhase = 0, 0, 0, 0
local backToken          -- the running tilt back's token
local zoomFrom, zoomed   -- zoom distance at the start (nil = no zoom), yards zoomed in so far
local zoomPhase = 0

local function PitchSpeed()
    local full = tonumber(GetCVar("cameraPitchMoveSpeed")) or 90
    return full > 0 and full or 90
end

-- dir 1 = toward the sky, -1 = back down, 0 = still; speed = share of PitchSpeed().
local function Pitch(dir, speed)
    if not MoveViewDownStart then return end
    if tiltDir == 1 and dir ~= 1 then MoveViewDownStop() end
    if tiltDir == -1 and dir ~= -1 then MoveViewUpStop() end
    if dir == 1 then
        MoveViewDownStart(speed)
    elseif dir == -1 then
        MoveViewUpStart(speed)
    end
    tiltDir, tiltSpeed = dir, dir ~= 0 and speed or 0
end

local function Tilt(elapsed)
    local db = ns.db
    tilted = tilted + tiltDir * tiltSpeed * PitchSpeed() * elapsed
    db.camPitch = tilted -- for a /reload
    local swing = tonumber(db.afkTilt) or 0
    if swing <= 0 and tiltDir == 0 then return end
    local wave = 0 -- the wave's own speed, degrees a second
    if swing > 0 then
        tiltPhase = tiltPhase + 2 * M.tiltSpeed / swing * elapsed
        wave = M.tiltSpeed * math.sin(tiltPhase)
    end
    local target = swing * (1 - math.cos(tiltPhase)) / 2 -- 0 (your framing) up to swing and back
    local rate = wave + (target - tilted) * M.tiltPull -- degrees a second
    local full = PitchSpeed()
    local now = tiltDir * tiltSpeed * full -- degrees a second it moves at now
    -- Told again only once off by M.tiltChange of the top speed: small, rare steps.
    if math.abs(rate - now) < M.tiltChange * M.tiltSpeed then return end
    if math.abs(rate) < 1e-3 then
        Pitch(0)
    else
        Pitch(rate > 0 and 1 or -1, math.abs(rate) / full)
    end
end

-- Undoes `degrees` of tilt (skyward) over M.tiltBack seconds.
local function TiltBack(degrees)
    Pitch(0)
    if not MoveViewDownStart or math.abs(degrees) < 0.05 then return end
    local token = {}
    backToken = token
    Pitch(degrees > 0 and -1 or 1, math.abs(degrees) / M.tiltBack / PitchSpeed())
    C_Timer.After(M.tiltBack, function()
        if backToken ~= token then return end
        backToken = nil
        Pitch(0)
    end)
end

local function StartZoom()
    zoomFrom, zoomed, zoomPhase = nil, 0, 0
    local from = GetCameraZoom and tonumber(GetCameraZoom())
    -- First person (or nearly) has nothing to zoom in on.
    if from and from >= M.zoomMin and CameraZoomIn then zoomFrom = from end
end

local function Zoom(elapsed)
    if not zoomFrom then return end
    local percent = tonumber(ns.db.afkZoom) or 0
    if percent <= 0 then return end
    zoomPhase = zoomPhase + 2 * M.zoomSpeed / percent * elapsed
    local want = zoomFrom * percent / 100 * (1 - math.cos(zoomPhase)) / 2 -- yards in
    local step = want - zoomed
    if math.abs(step) < 0.01 then return end
    if step > 0 then CameraZoomIn(step) else CameraZoomOut(-step) end
    zoomed = want
    ns.db.camZoomed = zoomed -- for a /reload
end

local function ZoomBack(yards)
    if yards and yards > 1e-6 and CameraZoomOut then CameraZoomOut(yards) end
end

---------------------------------------------------------------------------
-- What the scenes call
---------------------------------------------------------------------------
-- Starts turning, tilting and zooming from where the camera is now.
function ns.MotionStart()
    local db = ns.db
    running, turned = true, 0
    db.camYaw, db.camPitch, db.camZoomed = nil, nil, nil
    backToken = nil
    Pitch(0)
    tilted, tiltPhase = 0, 0
    StartZoom()
    StartTurning()
end

-- Each frame while it runs.
function ns.MotionUpdate(elapsed)
    if not running then return end
    Tilt(elapsed)
    Zoom(elapsed)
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
    TiltBack(tilted)
    tilted = 0
    ns.db.camPitch = nil
    ZoomBack(zoomed)
    zoomFrom, zoomed = nil, 0
    ns.db.camZoomed = nil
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
        if db.camYaw or db.camPitch or db.camZoomed then
            if arg2 then
                -- Whatever the camera was doing may still be running through the reload.
                if MoveViewLeftStop then MoveViewLeftStop() end
                if MoveViewUpStop then MoveViewUpStop() end
                if MoveViewDownStop then MoveViewDownStop() end
                TurnBack(tonumber(db.camYaw) or 0)
                TiltBack(tonumber(db.camPitch) or 0)
                ZoomBack(tonumber(db.camZoomed))
            end
            db.camYaw, db.camPitch, db.camZoomed = nil, nil, nil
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

