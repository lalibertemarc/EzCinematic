-- EzCinematic: camera controls while cinematic mode is on. The Camera options (follow, side
-- offset, frame height) can be tuned for each shot without leaving: the Camera controls key opens
-- a small panel over the world (on WorldFrame, so it shows with the interface hidden). While it's
-- open, Up/Down pick an option, Left/Right change it (hold to keep going), Backspace turns it off,
-- Esc or the key again closes it. The panel fades out a few seconds after the last change and
-- hides for a screenshot; the keys still work, and the next one brings it back. Changes are the
-- options themselves (saved, shown on the options page), applied at once.
local _, ns = ...

local C = ns.CONTROLS
local OPTIONS = ns.CAMERA_OPTIONS

local isOpen = false
local selected = 1
local lastInput = 0       -- GetTime() of the last key or click
local held, heldDir, heldWait -- Left/Right held down: repeating

---------------------------------------------------------------------------
-- Changing a value
---------------------------------------------------------------------------
-- Moves option i one step (dir -1 or 1) within its slider's range, or to 0 with dir 0. False when
-- it was already there.
local function Step(i, dir)
    local db = ns.db
    local key = OPTIONS[i].key
    local range = ns.SLIDERS[key]
    local lo, hi, step = range[1], range[2], range[3]
    local old = tonumber(db[key]) or 0
    local new = 0
    if dir ~= 0 then new = (math.floor(old / step + 0.5) + dir) * step end
    new = tonumber(string.format("%.2f", math.max(lo, math.min(hi, new))))
    if new == old then return false end
    db[key] = new
    ns.CameraChanged()
    return true
end

---------------------------------------------------------------------------
-- Panel
---------------------------------------------------------------------------
local ROW_HEIGHT, TOP, BOTTOM = 24, 30, 28

local panel = CreateFrame("Frame", "EzCinematicControls")
ns.OnWorld(panel)
panel:SetFrameStrata("DIALOG")
panel:SetSize(C.width, TOP + #OPTIONS * ROW_HEIGHT + BOTTOM)
panel:SetPoint("BOTTOM", WorldFrame, "BOTTOM", 0, C.bottom)
panel:EnableMouse(true)
panel:SetClampedToScreen(true)
panel:Hide()

local bg = panel:CreateTexture(nil, "BACKGROUND")
bg:SetAllPoints()
bg:SetColorTexture(0, 0, 0, 0.65)

local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
title:SetPoint("TOP", 0, -9)
title:SetText("Camera")

-- X in the corner: closes like Esc (own click, not Blizzard's HideUIPanel).
local close = CreateFrame("Button", nil, panel, "UIPanelCloseButtonNoScripts")
close:SetSize(24, 24)
close:SetPoint("TOPRIGHT", -2, -2)
close:SetScript("OnClick", function() ns.CloseControls() end)

local hint = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
hint:SetPoint("BOTTOM", 0, 9)
hint:SetText("Up/Down: pick   Left/Right: change   Backspace: off   Esc: done")

local Draw, Wake

-- A < or > button on a row.
local function Arrow(row, i, dir, text)
    local b = CreateFrame("Button", nil, row)
    b:SetSize(20, ROW_HEIGHT)
    b:SetNormalFontObject("GameFontNormal")
    b:SetHighlightFontObject("GameFontHighlight")
    b:SetText(text)
    b:SetScript("OnClick", function()
        selected = i
        Step(i, dir)
        Draw()
        Wake()
    end)
    return b
end

local rows = {}
for i, option in ipairs(OPTIONS) do
    local row = CreateFrame("Button", nil, panel)
    row:SetHeight(ROW_HEIGHT)
    row:SetPoint("TOPLEFT", 8, -(TOP + (i - 1) * ROW_HEIGHT))
    row:SetPoint("TOPRIGHT", -8, -(TOP + (i - 1) * ROW_HEIGHT))
    row.mark = row:CreateTexture(nil, "BACKGROUND")
    row.mark:SetAllPoints()
    row.mark:SetColorTexture(1, 0.82, 0, 0.15)
    row.label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.label:SetPoint("LEFT", 8, 0)
    row.label:SetText(option.label)
    row.plus = Arrow(row, i, 1, ">")
    row.plus:SetPoint("RIGHT", -2, 0)
    row.value = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.value:SetWidth(70)
    row.value:SetPoint("RIGHT", row.plus, "LEFT", 0, 0)
    row.minus = Arrow(row, i, -1, "<")
    row.minus:SetPoint("RIGHT", row.value, "LEFT", 0, 0)
    row:SetScript("OnClick", function()
        selected = i
        Draw()
        Wake()
    end)
    -- The wheel changes the option under the mouse; elsewhere it still zooms the camera.
    row:EnableMouseWheel(true)
    row:SetScript("OnMouseWheel", function(_, delta)
        selected = i
        Step(i, delta > 0 and 1 or -1)
        Draw()
        Wake()
    end)
    rows[i] = row
end

function Draw()
    for i, row in ipairs(rows) do
        local key = OPTIONS[i].key
        local value = tonumber(ns.db[key]) or 0
        local on = i == selected
        row.mark:SetShown(on)
        row.label:SetTextColor(on and 1 or 0.7, on and 1 or 0.7, on and 1 or 0.7)
        row.value:SetText(ns.CAMERA_TEXT[key](value))
        if math.abs(value) < 0.001 then
            row.value:SetTextColor(0.6, 0.6, 0.6)
        else
            row.value:SetTextColor(1, 0.82, 0)
        end
    end
end

function Wake()
    lastInput = GetTime()
    panel:SetAlpha(1)
    panel:Show()
end

---------------------------------------------------------------------------
-- Keys
---------------------------------------------------------------------------
-- While open, the keys in C.keys click this button with their own name (override bindings, so
-- your own use of those keys comes back on close). Acts on the press; the release stops a held
-- Left/Right.
local keys = CreateFrame("Button", "EzCinematicControlsKeys")
keys:RegisterForClicks("AnyDown", "AnyUp")
keys:SetScript("OnClick", function(_, button, down)
    if down == false then
        if button == "Left" or button == "Right" then held = nil end
        return
    end
    if button == "Close" then return ns.CloseControls() end
    if button == "Up" then
        selected = (selected - 2) % #OPTIONS + 1
    elseif button == "Down" then
        selected = selected % #OPTIONS + 1
    elseif button == "Left" or button == "Right" then
        local dir = button == "Right" and 1 or -1
        Step(selected, dir)
        held, heldDir, heldWait = button, dir, C.repeatDelay
    elseif button == "Off" then
        Step(selected, 0)
    end
    Draw()
    Wake()
end)

-- Holding Left/Right repeats; past the range it stops. The panel fades after C.show + C.fade s
-- without input, unless the mouse is over it.
local driver = CreateFrame("Frame", nil, WorldFrame) -- keeps updating with the interface hidden
local function OnUpdate(_, elapsed)
    if held then
        heldWait = heldWait - elapsed
        if heldWait <= 0 then
            heldWait = C.repeatGap
            if Step(selected, heldDir) then
                Draw()
                Wake()
            else
                held = nil
            end
        end
    end
    if not panel:IsShown() then return end
    if held or panel:IsMouseOver() then
        Wake()
        return
    end
    local idle = GetTime() - lastInput - C.show
    if idle >= C.fade then
        panel:Hide()
    elseif idle > 0 then
        panel:SetAlpha(1 - idle / C.fade)
    end
end

---------------------------------------------------------------------------
-- Open / close
---------------------------------------------------------------------------
function ns.ControlsOpen() return isOpen end

-- Override bindings are protected in combat: Core closes the panel on PLAYER_REGEN_DISABLED,
-- before the lockdown, and it can't open in combat.
function ns.OpenControls()
    if isOpen or InCombatLockdown() then return end
    isOpen = true
    for key, name in pairs(C.keys) do
        SetOverrideBindingClick(keys, true, key, keys:GetName(), name)
    end
    -- Esc closes it; in cinematic mode Core's Esc button does that already.
    for _, key in ipairs({ GetBindingKey("TOGGLEGAMEMENU") }) do
        if not ns.db.saved then SetOverrideBindingClick(keys, true, key, keys:GetName(), "Close") end
    end
    driver:SetScript("OnUpdate", OnUpdate)
    Draw()
    Wake()
end

local ourPreview -- the panel turned the camera preview on, so closing turns it off

function ns.CloseControls()
    if not isOpen then return end
    isOpen = false
    held = nil
    if not InCombatLockdown() then ClearOverrideBindings(keys) end
    driver:SetScript("OnUpdate", nil)
    panel:Hide()
    if ourPreview then
        ourPreview = nil
        ns.SetCameraPreview(false)
        if ns.cameraPreviewSetting then ns.cameraPreviewSetting:NotifyUpdate() end
    end
end

-- The Camera controls key binding and /cine adjust. Outside cinematic mode it opens with the
-- camera preview on (off again on close), to tune the camera with your interface shown.
function EzCinematic_CameraControls()
    local db = ns.db
    if not db then return end
    if isOpen then return ns.CloseControls() end
    if InCombatLockdown() then
        return ns.Print("The camera controls can't open in combat.")
    end
    if not db.saved then
        if not db.cameraPreview then
            ourPreview = true
            ns.SetCameraPreview(true)
            if ns.cameraPreviewSetting then ns.cameraPreviewSetting:NotifyUpdate() end
        end
        ns.Print("Camera controls open, camera preview on: arrows change it, Esc or this key closes.")
    end
    ns.OpenControls()
end

-- Out of the shot: hidden before the game takes it, as Blizzard's own "Screen captured" text is.
driver:RegisterEvent("SCREENSHOT_STARTED")
driver:SetScript("OnEvent", function()
    panel:Hide()
end)
