-- EzCinematic: place names while cinematic mode is on. Blizzard's own zone text lives under
-- UIParent, which cinematic mode hides, so this shows a quieter one of its own: the zone (and
-- subzone) you walk or fly into fades in at the top of the screen, then fades away, leaving the
-- shot clean again. The frame sits on WorldFrame, so it shows while the interface is hidden.
local _, ns = ...

local frame = CreateFrame("Frame", "EzCinematicZoneText")
ns.OnWorld(frame)
frame:SetFrameStrata("HIGH")
frame:SetSize(800, 80)
frame:SetPoint("TOP", WorldFrame, "TOP", 0, -ns.PLACE.top)
frame:EnableMouse(false)
frame:Hide()

local function Text(size, color, anchor, y)
    local fs = frame:CreateFontString(nil, "OVERLAY")
    if not fs:SetFont(ns.PLACE.font, size, "") then fs:SetFontObject("GameFontNormalHuge") end
    fs:SetTextColor(color[1], color[2], color[3])
    fs:SetShadowColor(0, 0, 0, 0.9)
    fs:SetShadowOffset(1, -1)
    fs:SetPoint("TOP", anchor, anchor == frame and "TOP" or "BOTTOM", 0, y)
    return fs
end
local title = Text(ns.PLACE.titleSize, ns.PLACE.titleColor, frame, 0)
local subtitle = Text(ns.PLACE.subSize, ns.PLACE.subColor, title, -4)

-- Fade in, hold, fade out; a new place while one shows starts over from its current alpha.
local elapsed
local function OnUpdate(_, dt)
    elapsed = elapsed + dt
    local p = ns.PLACE
    local alpha
    if elapsed < p.fadeIn then
        alpha = elapsed / p.fadeIn
    elseif elapsed < p.fadeIn + p.hold then
        alpha = 1
    elseif elapsed < p.fadeIn + p.hold + p.fadeOut then
        alpha = 1 - (elapsed - p.fadeIn - p.hold) / p.fadeOut
    else
        frame:Hide()
        return
    end
    frame:SetAlpha(alpha * p.alpha)
end
frame:SetScript("OnUpdate", OnUpdate)

local function Show(main, sub)
    title:SetText(main)
    subtitle:SetText(sub or "")
    -- Already showing: start from where its fade is, so it doesn't blink.
    local from = frame:IsShown() and frame:GetAlpha() / ns.PLACE.alpha or 0
    elapsed = from * ns.PLACE.fadeIn
    frame:SetAlpha(from * ns.PLACE.alpha)
    frame:Show()
end

function ns.HidePlace()
    frame:Hide()
end

-- Seen on every change, cinematic mode or not, so turning it on never shows where you already are.
local zone, subzone

local function Clean(text)
    if type(text) ~= "string" or text == "" then return nil end
    return text
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("ZONE_CHANGED_NEW_AREA")
events:RegisterEvent("ZONE_CHANGED")
events:RegisterEvent("ZONE_CHANGED_INDOORS")
events:SetScript("OnEvent", function()
    local newZone = Clean(GetRealZoneText()) or Clean(GetZoneText())
    local newSub = Clean(GetSubZoneText())
    if newSub == newZone then newSub = nil end
    local zoneChanged, subChanged = newZone ~= zone, newSub ~= subzone
    zone, subzone = newZone, newSub
    local db = ns.db
    if not (db and db.saved and db.zoneText) then return end
    if zoneChanged and zone then
        Show(zone, subzone)
    elseif subChanged and subzone then
        -- Same zone, a new named spot. Leaving one for open land says nothing.
        Show(subzone)
    end
end)
