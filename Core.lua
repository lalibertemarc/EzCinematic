-- EzCinematic: one key for clean screenshots.
local addonName, ns = ...

local GetCVar, SetCVar, GetCVarBool = C_CVar.GetCVar, C_CVar.SetCVar, C_CVar.GetCVarBool

local db           -- EzCinematicDB, set on ADDON_LOADED
local pendingExit  -- exit was asked for in combat; runs on PLAYER_REGEN_ENABLED
local events = CreateFrame("Frame")

local function Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99EzCinematic|r: " .. msg)
end
ns.Print = Print

-- While SetUIVisibility hides the interface, only WorldFrame and its children draw (nameplates;
-- Blizzard's ActionStatus moves itself there for the same reason): a parentless frame stays
-- unseen. Frames meant for cinematic mode go there, scaled like the interface on each show.
function ns.OnWorld(frame)
    frame:SetParent(WorldFrame)
    local function Fit()
        frame:SetScale(UIParent:GetEffectiveScale() / WorldFrame:GetEffectiveScale())
    end
    Fit()
    frame:HookScript("OnShow", Fit)
end

-- Same call the game's Alt+Z binding makes; plain Show/Hide as a fallback.
local function SetUIShown(shown)
    if SetUIVisibility then
        SetUIVisibility(shown)
    else
        UIParent:SetShown(shown)
    end
end

-- Remembers current values in db.saved. CVars this client doesn't have are skipped.
local function Snapshot(list)
    for _, name in ipairs(list) do
        local value = GetCVar(name)
        if value ~= nil then db.saved[name] = value end
    end
end

-- Remembers the names' settings, then hides them.
local function HideNames(list)
    Snapshot(list)
    for _, name in ipairs(list) do
        if db.saved[name] then SetCVar(name, "0") end
    end
end

local IS_SOUND = {}
for _, name in ipairs(ns.SOUND_CVARS) do IS_SOUND[name] = true end

-- Cinematic graphics values from Data.lua and the options page: CVar name -> number.
local function GraphicsTargets()
    local targets = {}
    for name, value in pairs(ns.GRAPHICS_CVARS) do targets[name] = tonumber(value) end
    for key, names in pairs(ns.GRAPHICS_OPTIONS) do
        for _, name in ipairs(names) do targets[name] = db[key] end
    end
    for _, name in ipairs(ns.CLUTTER_FADE_CVARS) do
        targets[name] = math.floor(db.clutterDistance * ns.CLUTTER_FADE)
    end
    if db.reflections then
        for _, name in ipairs(ns.REFLECTION_CVARS) do targets[name] = ns.REFLECTION_FULL end
    end
    return targets
end

-- Raises each graphics CVar to its cinematic value, remembering only the ones it changes.
local function BoostGraphics()
    if not db.boost then return end
    for name, value in pairs(GraphicsTargets()) do
        local current = GetCVar(name)
        if current ~= nil and (tonumber(current) or 0) < value then
            db.saved[name] = current
            SetCVar(name, tostring(value))
        end
    end
end

---------------------------------------------------------------------------
-- Camera
---------------------------------------------------------------------------
-- The Camera options set Blizzard's ActionCam CVars while cinematic mode is on, or while the
-- preview (/cine camera, the options page's "Try it now") is on, so they can be tuned live. Your
-- own values wait in db.camSaved from the first change until both are off.

-- CVar name -> value from the Camera options. Options left at 0 set nothing, and with none used
-- the motion sickness CVars stay yours too.
local function CameraTargets()
    local targets = {}
    local head, side, tilt = tonumber(db.cameraHead) or 0, tonumber(db.cameraSide) or 0, tonumber(db.cameraTilt) or 0
    if head > 0 then
        targets[ns.CAMERA_HEAD] = string.format("%.2f", head)
        for name, value in pairs(ns.CAMERA_FOLLOW) do targets[name] = value end
    end
    if side ~= 0 then targets[ns.CAMERA_SIDE] = string.format("%.2f", side) end
    if tilt > 0 then
        targets[ns.CAMERA_PITCH] = "1"
        local pad = string.format("%.2f", math.min(tilt, ns.CAMERA_PAD_MAX))
        targets[ns.CAMERA_PAD] = pad
        targets[ns.CAMERA_PAD_FLYING] = pad
        targets[ns.CAMERA_PIVOT] = "0"
    end
    if next(targets) then
        for name, value in pairs(ns.CAMERA_FREE) do targets[name] = value end
    end
    return targets
end

local function CameraActive() return db.saved ~= nil or db.cameraPreview end

-- Sets the camera CVars to what the options say now, remembering yours the first time; an option
-- turned back to 0 gives that CVar back. Says once if this client lacks one.
local cameraMissingSaid
local function ApplyCamera()
    local targets = CameraTargets()
    if not db.camSaved then
        if not next(targets) then return end
        db.camSaved = {}
        for _, name in ipairs(ns.CAMERA_CVARS) do
            local value = GetCVar(name)
            if value ~= nil then db.camSaved[name] = value end
        end
    end
    for _, name in ipairs(ns.CAMERA_CVARS) do
        local value = targets[name] or db.camSaved[name]
        if value ~= nil and GetCVar(name) ~= nil then
            if GetCVar(name) ~= value then SetCVar(name, value) end
        elseif targets[name] and not cameraMissingSaid then
            cameraMissingSaid = true
            Print("This game client has no " .. name .. " setting, so that camera option can't work here.")
        end
    end
end

local function RestoreCamera()
    if not db.camSaved then return end
    for name, value in pairs(db.camSaved) do SetCVar(name, value) end
    db.camSaved = nil
end

-- Called by the options page when a Camera slider moves: shows it at once while active.
function ns.CameraChanged()
    if db and CameraActive() then ApplyCamera() end
end

-- The preview: the camera options on their own, interface shown, for tuning them.
function ns.SetCameraPreview(on)
    db.cameraPreview = on and true or nil
    if on then
        ApplyCamera()
        if not db.camSaved then
            Print("The Camera options are all off: move a slider on the options page to see it.")
        end
    elseif not db.saved then
        RestoreCamera()
    end
end

---------------------------------------------------------------------------
-- Sound fade
---------------------------------------------------------------------------
-- Volumes glide to the cinematic mix and back instead of jumping. A channel switched off at
-- either end fades from or to silence: it is switched on before a fade-in and off after a
-- fade-out. The end values wait in db.fadeTo while a fade runs, so a /reload halfway through
-- still lands on them at the next login.
local fader = CreateFrame("Frame")
local fade -- { steps = { { cvar, from, to } }, final = { cvar = value }, elapsed, duration }

local function Volume(name) return tonumber(GetCVar(name)) or 0 end

-- Stops a running fade where it is and returns the values it was heading for.
local function StopFade()
    fader:SetScript("OnUpdate", nil)
    local final = fade and fade.final
    fade = nil
    db.fadeTo = nil
    return final
end

-- Switches go first: off ones then silence the volume being set; on ones are on already.
local function SetFinal(final)
    for _, ch in ipairs(ns.SOUND_CHANNELS) do
        if final[ch.on] then SetCVar(ch.on, final[ch.on]) end
    end
    for _, ch in ipairs(ns.SOUND_CHANNELS) do
        if final[ch.vol] then SetCVar(ch.vol, final[ch.vol]) end
    end
end

local function FinishFade()
    local final = StopFade()
    if final then SetFinal(final) end
end

-- Smoothstep: starts and ends gently, so neither end of the fade has an audible corner.
local function Ease(x) return x * x * (3 - 2 * x) end

local function OnFadeUpdate(_, elapsed)
    fade.elapsed = fade.elapsed + elapsed
    fade.wait = fade.wait - elapsed
    if fade.elapsed >= fade.duration then return FinishFade() end
    if fade.wait > 0 then return end
    fade.wait = ns.FADE_STEP
    local k = Ease(fade.elapsed / fade.duration)
    for _, step in ipairs(fade.steps) do
        SetCVar(step[1], string.format("%.3f", step[2] + (step[3] - step[2]) * k))
    end
end

-- Moves the sound CVars to `targets` (CVar -> value; missing ones are left alone) over
-- db.fadeTime seconds, starting from wherever they are now, even halfway through another fade.
local function FadeSound(targets)
    StopFade()
    local final, steps = {}, {}
    for _, ch in ipairs(ns.SOUND_CHANNELS) do
        if GetCVar(ch.vol) ~= nil and GetCVar(ch.on) ~= nil then
            local isOn = GetCVar(ch.on) == "1"
            local toVol = targets[ch.vol] or GetCVar(ch.vol)
            local toOn = (targets[ch.on] or GetCVar(ch.on)) == "1"
            final[ch.vol], final[ch.on] = toVol, toOn and "1" or "0"
            local from = isOn and Volume(ch.vol) or 0
            local to = toOn and (tonumber(toVol) or 0) or 0
            if from ~= to then
                if not isOn then
                    SetCVar(ch.vol, "0")
                    SetCVar(ch.on, "1")
                end
                steps[#steps + 1] = { ch.vol, from, to }
            end
        end
    end
    if (db.fadeTime or 0) <= 0 or #steps == 0 then return SetFinal(final) end
    fade = { steps = steps, final = final, elapsed = 0, wait = 0, duration = db.fadeTime }
    db.fadeTo = final
    fader:SetScript("OnUpdate", OnFadeUpdate)
end

-- EzSoundMixer's Music focus (volumes in percent in SOUND_CHANNELS order, `on` = bitmask of
-- enabled channels): your saved copy, else its built-in default unless you deleted it there
-- (EzSoundMixerDB.hidden). Nil when EzSoundMixer isn't loaded or has no Music focus.
local function MixerTargets()
    local sm = C_AddOns.IsAddOnLoaded("EzSoundMixer") and EzSoundMixerDB
    if type(sm) ~= "table" then return nil end
    local preset = type(sm.presets) == "table" and sm.presets[ns.SOUND_PRESET]
    if not preset and not (type(sm.hidden) == "table" and sm.hidden[ns.SOUND_PRESET]) then
        preset = ns.MIXER_DEFAULT
    end
    if type(preset) ~= "table" or type(preset.on) ~= "number" then return nil end
    local targets = {}
    for i, ch in ipairs(ns.SOUND_CHANNELS) do
        if type(preset[i]) == "number" then
            targets[ch.vol] = string.format("%.2f", preset[i] / 100)
            targets[ch.on] = math.floor(preset.on / 2 ^ (i - 1)) % 2 == 1 and "1" or "0"
        end
    end
    return targets
end

-- The cinematic mix: EzSoundMixer's Music focus when chosen and available, else the options
-- page's sliders (0 = channel off); nothing when "Change volumes" is off. Mute music goes on top.
local function SoundTargets()
    local targets = {}
    if db.changeSound then
        targets = db.useMixer and MixerTargets() or {}
        if not next(targets) then
            for _, ch in ipairs(ns.SOUND_CHANNELS) do
                local percent = tonumber(db[ch.key]) or ns.DEFAULTS[ch.key]
                targets[ch.vol] = string.format("%.2f", percent / 100)
                targets[ch.on] = percent > 0 and "1" or "0"
            end
        end
    end
    if db.muteMusic then targets.Sound_EnableMusic = "0" end
    return targets
end

-- While cinematic mode is on: fades to the mix as the options now say. Channels the mix leaves
-- alone go back to your own volumes (unmuting music with "Change volumes" off).
local function UpdateSound()
    if not db.saved or pendingExit or db.keepSound then return end
    local targets = SoundTargets()
    for _, name in ipairs(ns.SOUND_CVARS) do
        if targets[name] == nil then targets[name] = db.saved[name] end
    end
    FadeSound(targets)
end

---------------------------------------------------------------------------
-- Esc while hidden
---------------------------------------------------------------------------
-- The game's Esc shows a hidden UI before it gets to clearing the target, and ClearTarget is
-- protected, so a plain Lua handler can't step in. While cinematic mode is on, the game-menu
-- keys click this secure button instead: Esc drops the target first, then exits cinematic mode.
-- With the camera controls open, Esc closes them instead (and still drops a target).
local escButton = CreateFrame("Button", "EzCinematicEscButton", nil, "SecureActionButtonTemplate")
escButton:RegisterForClicks(GetCVarBool("ActionButtonUseKeyDown") and "AnyDown" or "AnyUp")
escButton:SetAttribute("type", "macro")
escButton:SetAttribute("macrotext", "/cleartarget")
escButton:SetScript("PreClick", function()
    if ns.ControlsOpen() then
        ns.CloseControls()
    elseif not UnitExists("target") then
        EzCinematic_Toggle()
    end
end)

-- Out of combat only, like everything else Enter/Restore do.
local function SetEscOverride(on)
    ClearOverrideBindings(escButton)
    if not on then return end
    for _, key in ipairs({ GetBindingKey("TOGGLEGAMEMENU") }) do
        SetOverrideBindingClick(escButton, true, key, escButton:GetName())
    end
end

---------------------------------------------------------------------------
-- Toggle button
---------------------------------------------------------------------------
-- The game always shows your target's name, whatever the name CVars say, so entering cinematic
-- mode drops the target. ClearTarget is protected: the key binding and `/click EzCinematicButton`
-- go through this secure button, whose "target" action with unit "none" clears it (a plain
-- action, so it also works from a user macro, where macrotext wouldn't). While cinematic mode is
-- on the action is off, so leaving keeps whatever you targeted meanwhile. Fires on release like a
-- mouse click; PostClick ignores the press.
local toggleButton = CreateFrame("Button", "EzCinematicButton", nil, "SecureActionButtonTemplate")
toggleButton:RegisterForClicks("AnyUp", "AnyDown")
toggleButton:SetAttribute("useOnKeyDown", false)
toggleButton:SetAttribute("unit", "none")
toggleButton:SetScript("PostClick", function(_, _, down)
    if not down then EzCinematic_Toggle() end
end)

-- Out of combat only.
local function SetClearOnPress(on)
    toggleButton:SetAttribute("type", on and "target" or nil)
end
SetClearOnPress(true)

-- Keys bound to "Toggle cinematic mode" click the button instead of running the binding's Lua.
-- Override bindings are protected in combat: deferred until it ends. Only reapplied when the keys
-- change, since setting them fires UPDATE_BINDINGS again.
local boundKeys = ""
local bindingsPending
local function BindToggleKeys()
    if InCombatLockdown() then
        bindingsPending = true
        return
    end
    bindingsPending = nil
    local keys = { GetBindingKey("EZCINEMATIC_TOGGLE") }
    local list = table.concat(keys, " ")
    if list == boundKeys then return end
    boundKeys = list
    ClearOverrideBindings(toggleButton)
    for _, key in ipairs(keys) do
        SetOverrideBindingClick(toggleButton, false, key, toggleButton:GetName())
    end
end

---------------------------------------------------------------------------
-- Enter / exit
---------------------------------------------------------------------------
-- quiet: started by AFK mode or the Fishing scene, which can't clear your target and say nothing
-- about it. keepSound: the volumes are left alone (the Fishing scene: EzFishing has its own mix),
-- so they're neither saved nor put back.
local function Enter(quiet, keepSound)
    if InCombatLockdown() then
        if not quiet then Print("Can't start cinematic mode in combat.") end
        return
    end
    -- While EzFishing's fishing mix is on, the volumes are its own: saving them as yours and fading
    -- over them would leave its mix as "your" volumes once both are done.
    if EzFishingAPI and EzFishingAPI.IsActive and EzFishingAPI.IsActive() then keepSound = true end
    -- Leaving cinematic mode may still be fading back to your volumes: those are yours.
    local yours = StopFade()
    db.saved = {}
    db.keepSound = keepSound or nil
    if keepSound then
        if yours then SetFinal(yours) end
    else
        Snapshot(ns.SOUND_CVARS)
        if yours then
            for name, value in pairs(yours) do db.saved[name] = value end
        end
    end
    HideNames(ns.HIDE_CVARS)
    if db.hidePlayerNames then HideNames(ns.PLAYER_NAME_CVARS) end
    BoostGraphics()
    ApplyCamera()
    if not keepSound then FadeSound(SoundTargets()) end
    SetUIShown(false)
    SetEscOverride(true)
    SetClearOnPress(false)
    if UnitExists("target") and not quiet then
        -- Started from /cine, which can't clear it.
        Print("Your target's name still shows: press Esc to clear it.")
    end
end

-- Puts back everything Enter changed. Also used after a /reload mid-cinematic.
local function Restore()
    local sound = {}
    for name, value in pairs(db.saved) do
        if IS_SOUND[name] then sound[name] = value else SetCVar(name, value) end
    end
    db.saved = nil
    -- Volumes left alone going in stay alone coming out: not even rewritten as they are, since
    -- EzFishing takes any sound change during its fishing mix as yours to put back.
    local keepSound = db.keepSound
    db.keepSound = nil
    ns.HidePlace()
    ns.CloseControls()
    if not db.cameraPreview then RestoreCamera() end
    if not keepSound then FadeSound(sound) end
    SetUIShown(true)
    SetEscOverride(false)
    SetClearOnPress(true)
    -- Last: whatever happens there, the interface is back.
    ns.StopAfk()
    ns.StopFishScene()
    ns.StopFlightScene()
end

local function Exit()
    if InCombatLockdown() then
        -- Nameplate CVars and override bindings are protected in combat. Only with Epic battle
        -- on (or a /reload mid-fight) is cinematic mode still on here.
        pendingExit = true
        Print("Leaving cinematic mode when combat ends. Press Alt+Z to see your interface now.")
        return
    end
    Restore()
end

function EzCinematic_Toggle()
    if not db then return end
    if pendingExit then return end -- already leaving once combat ends
    if db.saved then Exit() else Enter() end
end

-- For AFK mode (AFK.lua) and the Fishing and Flight scenes: true once cinematic mode is on.
function ns.EnterCinematic(keepSound)
    if not db or db.saved or pendingExit then return false end
    Enter(true, keepSound)
    return db.saved ~= nil
end

function ns.ExitCinematic()
    if db and db.saved and not pendingExit then Exit() end
end

---------------------------------------------------------------------------
-- Key binding and slash command
---------------------------------------------------------------------------
for _, binding in ipairs(ns.BINDINGS) do
    _G["BINDING_NAME_" .. binding.action] = binding.label
end
BINDING_HEADER_EZCINEMATIC = "EzCinematic"

-- "/cine <word> [on|off]": sets or flips db[key]. False (after printing usage) on anything else.
local function Switch(cmd, word, key)
    local arg = cmd:match("^" .. word .. "%s+(%a+)$")
    if arg == "on" then
        db[key] = true
    elseif arg == "off" then
        db[key] = false
    elseif cmd == word then
        db[key] = not db[key]
    else
        Print("/cine " .. word .. " [on|off]")
        return false
    end
    return true
end

SLASH_EZCINEMATIC1 = "/cine"
SLASH_EZCINEMATIC2 = "/ezcinematic"
SlashCmdList.EZCINEMATIC = function(msg)
    local cmd = strtrim(msg or ""):lower()
    if cmd == "config" or cmd == "options" then
        if ns.settingsCategory then Settings.OpenToCategory(ns.settingsCategory:GetID()) end
    elseif cmd == "" then
        EzCinematic_Toggle()
    elseif cmd:match("^epic") then
        if not Switch(cmd, "epic", "epicBattle") then return end
        Print(db.epicBattle and "Epic battle on: cinematic mode stays on when combat starts."
            or "Epic battle off: combat turns cinematic mode off.")
    elseif cmd:match("^camera") then
        local arg = cmd:match("^camera%s+(%a+)$")
        local on
        if arg == "on" or arg == "off" then
            on = arg == "on"
        elseif cmd == "camera" then
            on = not db.cameraPreview
        else
            return Print("/cine camera [on|off]")
        end
        ns.SetCameraPreview(on)
        if ns.cameraPreviewSetting then ns.cameraPreviewSetting:NotifyUpdate() end
        Print(on and "Camera preview on: move the Camera sliders (/cine config) to see them. /cine camera again puts your camera back."
            or "Camera preview off.")
    elseif cmd == "adjust" or cmd == "controls" then
        EzCinematic_CameraControls()
    elseif cmd:match("^zone") then
        if not Switch(cmd, "zone", "zoneText") then return end
        if not db.zoneText then ns.HidePlace() end
        if ns.zoneTextSetting then ns.zoneTextSetting:NotifyUpdate() end
        Print(db.zoneText and "Place names on: the zone you walk or fly into shows at the top of the screen in cinematic mode."
            or "Place names off.")
    elseif cmd:match("^afk") then
        ns.AfkCommand(cmd)
    elseif cmd:match("^fish") then
        ns.FishCommand(cmd)
    elseif cmd:match("^flight") then
        ns.FlightCommand(cmd)
    elseif cmd:match("^mute") then
        if not Switch(cmd, "mute", "muteMusic") then return end
        Print(db.muteMusic and "Music muted in cinematic mode." or "Music plays in cinematic mode.")
        UpdateSound()
    else
        Print("/cine - toggle cinematic mode, /cine epic [on|off] - stay on in combat, "
            .. "/cine mute [on|off] - no music, /cine zone [on|off] - place names, /cine camera [on|off] - try the camera options, /cine adjust - camera controls in cinematic mode, /cine afk [on|off|test] - cinematic mode while you're away, /cine fish [on|off] - cinematic mode while you fish (EzFishing), /cine flight [on|off] - cinematic mode on flight paths, /cine config - options")
    end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("UPDATE_BINDINGS")
events:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" and arg1 == addonName then
        EzCinematicDB = EzCinematicDB or {}
        db = EzCinematicDB
        ns.db = db
        for key, value in pairs(ns.DEFAULTS) do
            if db[key] == nil then db[key] = value end
        end
        -- v1.9.0's camera tilt and zoom in: replaced by the pull back (off if the zoom was off).
        if db.afkZoom == 0 then db.afkPull = 0 end
        db.afkTilt, db.afkZoom, db.camPitch, db.camZoomed = nil, nil, nil, nil
        ns.BuildSettings(db)
    elseif event == "UPDATE_BINDINGS" then
        BindToggleKeys()
    elseif event == "PLAYER_LOGIN" then
        BindToggleKeys()
        -- A /reload halfway through a sound fade: put the values it was heading for in place,
        -- unless cinematic mode is still on (restoring it below covers every sound CVar).
        local final = db.fadeTo
        db.fadeTo = nil
        if final and not db.saved then SetFinal(final) end
        -- A /reload or disconnect during cinematic mode leaves names, graphics and sound changed; undo it.
        if db.saved then
            Print("Restoring names, nameplates, graphics, camera and sound from the last cinematic session.")
            Exit()
        end
        -- A /reload during the camera preview ends it: your camera comes back.
        db.cameraPreview = nil
        if not db.saved then RestoreCamera() end
    elseif event == "PLAYER_REGEN_DISABLED" then
        -- Fires just before combat lockdown, so the UI, nameplates and Esc can still all come back
        -- now; waiting for the fight to end would leave you fighting blind. Epic battle keeps it
        -- on for filming fights: leaving then waits for combat to end.
        -- The camera controls' keys are override bindings, also locked in combat. AFK mode and the
        -- Fishing and Flight scenes always end: you're needed back, Epic battle or not.
        ns.CloseControls()
        if db and db.saved and not pendingExit and (not db.epicBattle or db.afkMode or db.fishMode or db.flightMode) then
            Print("Combat started, leaving cinematic mode.")
            Exit()
        end
        -- A press in combat would drop your target and then refuse to start.
        SetClearOnPress(false)
    elseif event == "PLAYER_REGEN_ENABLED" then
        if bindingsPending then BindToggleKeys() end
        if pendingExit then
            pendingExit = nil
            Restore()
        end
        SetClearOnPress(not (db and db.saved))
    end
end)
