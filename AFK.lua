-- EzCinematic: AFK mode. When you go away (/afk, or the game's own auto-AFK), cinematic mode
-- turns itself on: the interface and names step aside, the music comes forward, the camera slowly
-- turns around your character and a small card at the bottom says who you are, where, and how
-- long you've been away. Any key, click or mouse wheel brings you back and clears AFK, as typing
-- /afk again would; so does the AFK flag going off on its own, or combat starting (Epic battle
-- or not). Cinematic mode you turned on yourself is left alone, going in and coming out.
--
-- Safety: the key catcher goes away before cinematic mode is restored, so even if something
-- failed, your keys (Alt+Z, Esc) work again. A /reload while away goes through Core's usual
-- login restore and turns the camera back; still away after it, AFK mode waits for your next AFK.
local addonName, ns = ...

local A = ns.AFK
local GetCVar = C_CVar.GetCVar

local active      -- AFK mode is on (it turned cinematic mode on)
local dismissed   -- cinematic mode ended (or never started) while you were still flagged AFK:
                  -- waits for the AFK flag to go off, so it never comes straight back
local waiting     -- token of the timer that starts it after A.delay
local since       -- GetTime() at the start
local turned = 0  -- degrees the camera has turned this time (FlipCameraYaw)
local flipOK = FlipCameraYaw ~= nil -- false once the game blocked it: MoveViewLeftStart instead
local moving      -- MoveViewLeftStart is turning the camera

-- True or false; nil when the game won't say (UnitIsAFK is secret in a chat lockdown).
local function IsAway()
    local away
    if IsChatAFK then away = IsChatAFK() else away = UnitIsAFK("player") end
    if issecretvalue and issecretvalue(away) then return nil end
    return away and true or false
end

-- The options page's "Don't start…" choices.
local function Skipped(db)
    if db.afkSkipInstance and IsInInstance() then return true end
    if db.afkSkipGroup and IsInGroup() then return true end
    if db.afkSkipResting and IsResting() then return true end
    return false
end

---------------------------------------------------------------------------
-- Card (Card.lua): name, who you are, where and for how long.
---------------------------------------------------------------------------
local card = ns.NewCard("EzCinematicAfkCard")
local Clean, DOT = ns.CleanText, ns.DOT

-- "First Surname" (Forever's second return is the surname).
local function Who()
    local first, last = UnitName("player")
    first, last = Clean(first) or "", Clean(last)
    return last and (first .. " " .. last) or first
end

-- "Level 42 Undead Warlock  ·  <Guild>", the class in its color.
local function About()
    local line = "Level " .. (tonumber(UnitLevel("player")) or 0)
    local race = Clean((UnitRace("player")))
    if race then line = line .. " " .. race end
    local className, classFile = UnitClass("player")
    className = Clean(className)
    if className then
        local color = classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile]
        if color and color.colorStr then className = "|c" .. color.colorStr .. className .. "|r" end
        line = line .. " " .. className
    end
    local guild = Clean((GetGuildInfo("player")))
    if guild then line = line .. DOT .. "<" .. guild .. ">" end
    return line
end

-- 4:05, or 1:04:05 past an hour.
function ns.AwayTime(seconds)
    seconds = math.max(0, math.floor(seconds))
    local h, m, s = math.floor(seconds / 3600), math.floor(seconds / 60) % 60, seconds % 60
    if h > 0 then return string.format("%d:%02d:%02d", h, m, s) end
    return string.format("%d:%02d", m, s)
end

-- "Tirisfal Glades, Brill  ·  away 4:05  ·  21:47"
local function Place()
    local line = ns.PlaceText()
    if line ~= "" then line = line .. DOT end
    return line .. "away " .. ns.AwayTime(GetTime() - (since or GetTime())) .. DOT .. date("%H:%M")
end

function card:Refresh()
    self:SetLines(Who(), About(), Place())
end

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
    ns.db.afkYaw = nil
end

---------------------------------------------------------------------------
-- Tilt and zoom
---------------------------------------------------------------------------
-- Tilt: the camera rises slowly from your own framing toward the horizon and the sky, db.afkTilt
-- degrees at most, and settles back; it never looks further down than you left it. Its top speed
-- is always A.tiltSpeed degrees a second, whatever the size: a bigger tilt takes longer to go up
-- and back (`tiltPhase` moves at 2 * tiltSpeed / size radians a second) instead of going faster. In WoW "view up" lifts the camera to look down at the ground, so the sky is
-- MoveViewDownStart (the camera dips and looks up) and the way back is MoveViewUpStart.
-- FlipCameraYaw has no tilting twin, so they run at a speed (a share of cameraPitchMoveSpeed,
-- degrees a second) following the wave's own speed, plus a gentle pull toward where it should be,
-- and the tilt is counted from the speeds given (`tilted`, degrees skyward). The game is only told
-- again once the speed is off by A.tiltChange of that top speed (about once a second), so
-- the motion stays smooth.
-- Coming back runs it the other way for A.tiltBack s: back within a degree or so (frame timing;
-- the game's tilt limit can stop it early). Zoom: the camera eases in by db.afkZoom percent and back
-- out (CameraZoomIn/Out, as DialogueUI does), each step counted, so coming back zooms out by exactly
-- what went in. Like the tilt, its top speed is fixed, A.zoomSpeed percent of your distance a second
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
    db.afkPitch = tilted -- for a /reload while away
    local swing = tonumber(db.afkTilt) or 0
    if swing <= 0 and tiltDir == 0 then return end
    local wave = 0 -- the wave's own speed, degrees a second
    if swing > 0 then
        tiltPhase = tiltPhase + 2 * A.tiltSpeed / swing * elapsed
        wave = A.tiltSpeed * math.sin(tiltPhase)
    end
    local target = swing * (1 - math.cos(tiltPhase)) / 2 -- 0 (your framing) up to swing and back
    local rate = wave + (target - tilted) * A.tiltPull -- degrees a second
    local full = PitchSpeed()
    local now = tiltDir * tiltSpeed * full -- degrees a second it moves at now
    -- Told again only once off by A.tiltChange of the top speed: small, rare steps.
    if math.abs(rate - now) < A.tiltChange * A.tiltSpeed then return end
    if math.abs(rate) < 1e-3 then
        Pitch(0)
    else
        Pitch(rate > 0 and 1 or -1, math.abs(rate) / full)
    end
end

-- Undoes `degrees` of tilt (skyward) over A.tiltBack seconds.
local function TiltBack(degrees)
    Pitch(0)
    if not MoveViewDownStart or math.abs(degrees) < 0.05 then return end
    local token = {}
    backToken = token
    Pitch(degrees > 0 and -1 or 1, math.abs(degrees) / A.tiltBack / PitchSpeed())
    C_Timer.After(A.tiltBack, function()
        if backToken ~= token then return end
        backToken = nil
        Pitch(0)
    end)
end

local function StartZoom()
    zoomFrom, zoomed, zoomPhase = nil, 0, 0
    local from = GetCameraZoom and tonumber(GetCameraZoom())
    -- First person (or nearly) has nothing to zoom in on.
    if from and from >= A.zoomMin and CameraZoomIn then zoomFrom = from end
end

local function Zoom(elapsed)
    if not zoomFrom then return end
    local percent = tonumber(ns.db.afkZoom) or 0
    if percent <= 0 then return end
    zoomPhase = zoomPhase + 2 * A.zoomSpeed / percent * elapsed
    local want = zoomFrom * percent / 100 * (1 - math.cos(zoomPhase)) / 2 -- yards in
    local step = want - zoomed
    if math.abs(step) < 0.01 then return end
    if step > 0 then CameraZoomIn(step) else CameraZoomOut(-step) end
    zoomed = want
    ns.db.afkZoomed = zoomed -- for a /reload while away
end

local function ZoomBack(yards)
    if yards and yards > 1e-6 and CameraZoomOut then CameraZoomOut(yards) end
end

-- Everything the camera did while away, undone.
local function StopCamera()
    StopTurning()
    TiltBack(tilted)
    tilted = 0
    ns.db.afkPitch = nil
    ZoomBack(zoomed)
    zoomFrom, zoomed = nil, 0
    ns.db.afkZoomed = nil
end

---------------------------------------------------------------------------
-- Key catcher: the whole screen, over the world (WorldFrame, so it works with the UI hidden).
---------------------------------------------------------------------------
local catcher = CreateFrame("Frame", "EzCinematicAfkCatcher")
ns.OnWorld(catcher)
catcher:SetFrameStrata("FULLSCREEN_DIALOG")
catcher:SetAllPoints(WorldFrame)
catcher:EnableMouse(true)
catcher:EnableMouseWheel(true)
catcher:Hide()

-- The key as bindings write it: "ALT-CTRL-SHIFT-KEY".
local function Combo(key)
    if IsShiftKeyDown() then key = "SHIFT-" .. key end
    if IsControlKeyDown() then key = "CTRL-" .. key end
    if IsAltKeyDown() then key = "ALT-" .. key end
    return key
end

local function IsScreenshotKey(key)
    local combo = Combo(key)
    for _, bound in ipairs({ GetBindingKey("SCREENSHOT") }) do
        if bound == combo then return true end
    end
    return false
end

-- Modifiers alone (Alt+Tab) and your screenshot key go on to the game; any other key wakes you,
-- and goes no further (W doesn't walk you away on that press).
catcher:SetScript("OnKeyDown", function(self, key)
    if InCombatLockdown() then return end
    if A.ignore[key] or IsScreenshotKey(key) then
        self:SetPropagateKeyboardInput(true)
        return
    end
    self:SetPropagateKeyboardInput(false)
    ns.LeaveAfk(true)
end)
catcher:SetScript("OnMouseDown", function() ns.LeaveAfk(true) end)
catcher:SetScript("OnMouseWheel", function() ns.LeaveAfk(true) end)

---------------------------------------------------------------------------
-- Start / leave
---------------------------------------------------------------------------
local driver = CreateFrame("Frame", nil, WorldFrame) -- keeps updating with the interface hidden
local tick = 0

local function OnUpdate(_, elapsed)
    Tilt(elapsed)
    Zoom(elapsed)
    if flipOK then
        local rate = Rate()
        if rate > 0 then
            local step = rate * elapsed
            FlipCameraYaw(step)
            turned = (turned + step) % 360
            ns.db.afkYaw = turned -- for a /reload while away
        end
    end
    if card:IsShown() then
        tick = tick - elapsed
        if tick <= 0 then
            tick = 1
            card.detail:SetText(Place())
        end
    end
end

local function Cleanup()
    active = false
    ns.db.afkMode = nil
    driver:SetScript("OnUpdate", nil)
    catcher:Hide()
    card:Close()
    StopCamera()
end

local function Start()
    local db = ns.db
    ns.CloseControls() -- its arrow keys would sit under the catcher
    if not ns.EnterCinematic() then return end
    active, since, turned, tick = true, GetTime(), 0, 1
    db.afkMode = true
    db.afkYaw, db.afkPitch, db.afkZoomed = nil, nil, nil
    backToken = nil
    Pitch(0)
    tilted, tiltPhase = 0, 0
    StartZoom()
    catcher:EnableKeyboard(true)
    catcher:SetPropagateKeyboardInput(false)
    catcher:Show()
    if db.afkCard then
        card:Refresh()
        card:Open()
    end
    StartTurning()
    driver:SetScript("OnUpdate", OnUpdate)
end

local function ChatLocked()
    return C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown()
end

-- Ends AFK mode and cinematic mode with it. clearFlag: woken by a key or click, so AFK goes off
-- too (sent from that press; the game wants one for chat). Interface first, flag after.
function ns.LeaveAfk(clearFlag)
    if not active then return end
    Cleanup()
    local away = IsAway()
    if away ~= false then dismissed = true end
    ns.ExitCinematic()
    if clearFlag and away and not ChatLocked() then
        local send = C_ChatInfo and C_ChatInfo.SendChatMessage or SendChatMessage
        pcall(send, "", "AFK")
    end
end

-- Cinematic mode is ending, for any reason (Core's Restore: the key, Esc, combat, the login
-- restore after a /reload).
function ns.StopAfk()
    if active then Cleanup() end
    if ns.db then ns.db.afkMode = nil end
    if IsAway() ~= false then dismissed = true end
end

-- FlipCameraYaw works (not missing, not blocked by the game): the Fishing scene's sway uses it too.
function ns.CanFlipCamera() return flipOK end

function ns.AfkActive() return active == true end

-- Starts A.delay seconds after you go away, if you still are and nothing stands in the way. A
-- start refused (cinematic mode already on, combat, a "Don't start…" choice, a text box in use)
-- waits for the next AFK.
local function Check()
    local db = ns.db
    if not db then return end
    local away = IsAway()
    if away == nil then return end
    if not away then
        dismissed, waiting = nil, nil
        if active then ns.LeaveAfk(false) end
        return
    end
    if active or dismissed or waiting or not db.afk then return end
    local token = {}
    waiting = token
    C_Timer.After(A.delay, function()
        if waiting ~= token then return end
        waiting = nil
        if active or not db.afk or not IsAway() then return end
        dismissed = true -- this AFK has had its chance, whatever happens below
        if db.saved or InCombatLockdown() or Skipped(db) then return end
        -- A text box with the keyboard would get your keys before the catcher, unseen.
        if GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() then return end
        Start()
    end)
end

-- The options page's checkbox and /cine afk on|off.
function ns.AfkChanged(on)
    if on then
        Check()
    else
        waiting = nil
        if active then ns.LeaveAfk(false) end
    end
end

function ns.AfkCommand(cmd)
    local db = ns.db
    local arg = cmd:match("^afk%s+(%a+)$")
    if arg == "test" then
        if active then return ns.LeaveAfk(false) end
        if db.saved then return ns.Print("Cinematic mode is already on.") end
        if InCombatLockdown() then return ns.Print("AFK mode can't start in combat.") end
        ns.Print("Trying AFK mode: press any key or click to come back.")
        return Start()
    end
    if arg == "on" then
        db.afk = true
    elseif arg == "off" then
        db.afk = false
    elseif cmd == "afk" then
        db.afk = not db.afk
    else
        return ns.Print("/cine afk [on|off|test]")
    end
    if ns.afkSetting then ns.afkSetting:NotifyUpdate() end
    ns.AfkChanged(db.afk)
    ns.Print(db.afk and "AFK mode on: when you go AFK, cinematic mode turns on and the camera turns slowly around you. Any key or click brings you back. /cine afk test tries it now."
        or "AFK mode off.")
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_FLAGS_CHANGED")
events:RegisterEvent("ADDON_ACTION_BLOCKED")
events:RegisterEvent("ADDON_ACTION_FORBIDDEN")
events:SetScript("OnEvent", function(_, event, arg1, arg2)
    local db = ns.db
    if not db then return end
    if event == "PLAYER_FLAGS_CHANGED" then
        Check()
    elseif event == "PLAYER_ENTERING_WORLD" then
        -- A loading screen while AFK mode is on (a boat, a portal) changes nothing.
        if active then return end
        -- A /reload while away: Core's login restore has put everything back but the camera's
        -- turn (arg2 = isReloadingUi). After a relog the camera starts behind you anyway.
        if db.afkYaw or db.afkPitch or db.afkZoomed then
            if arg2 then
                -- Whatever the camera was doing may still be running through the reload.
                if MoveViewLeftStop then MoveViewLeftStop() end
                if MoveViewUpStop then MoveViewUpStop() end
                if MoveViewDownStop then MoveViewDownStop() end
                TurnBack(tonumber(db.afkYaw) or 0)
                TiltBack(tonumber(db.afkPitch) or 0)
                ZoomBack(tonumber(db.afkZoomed))
            end
            db.afkYaw, db.afkPitch, db.afkZoomed = nil, nil, nil
        end
        db.afkMode = nil
        -- Still away after a reload: that AFK is over for AFK mode.
        if IsAway() then dismissed = true end
    elseif arg1 == addonName and type(arg2) == "string" and arg2:find("FlipCameraYaw", 1, true) then
        -- The game won't let addons turn the camera this way: ElvUI's way instead, without the
        -- exact way back.
        if flipOK then
            flipOK = false
            turned = 0
            db.afkYaw = nil
            if active then StartTurning() end
            ns.Print("The game blocked the AFK camera turn; using another way. The camera stays where it stops when you come back.")
        end
    end
end)
