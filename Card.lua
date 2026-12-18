-- EzCinematic: the small card at the bottom of the screen in AFK mode and the Fishing scene. Three
-- lines in the place names' font and colors, no box, on WorldFrame so it shows with the interface
-- hidden. It fades in when opened and steps out of every screenshot.
local _, ns = ...

local C = ns.CARD
local cards = {}

local function Text(frame, size, color)
    local fs = frame:CreateFontString(nil, "OVERLAY")
    if not fs:SetFont(ns.PLACE.font, size, "") then fs:SetFontObject("GameFontNormalLarge") end
    fs:SetTextColor(color[1], color[2], color[3])
    fs:SetShadowColor(0, 0, 0, 0.9)
    fs:SetShadowOffset(1, -1)
    return fs
end

local function OnUpdate(card)
    local shown = math.min(1, (GetTime() - card.openedAt) / C.fadeIn)
    card:SetAlpha(shown * ns.PLACE.alpha)
end

-- card:SetLines(title, info, detail) (nil = empty), card:Open() (fades in), card:Close().
function ns.NewCard(name)
    local card = CreateFrame("Frame", name)
    ns.OnWorld(card)
    card:SetFrameStrata("HIGH")
    card:SetSize(900, 90)
    card:SetPoint("BOTTOM", WorldFrame, "BOTTOM", 0, C.bottom)
    card:EnableMouse(false)
    card:Hide()
    card.openedAt = 0
    card.title = Text(card, C.titleSize, ns.PLACE.titleColor)
    card.title:SetPoint("TOP", card, "TOP", 0, 0)
    card.info = Text(card, C.infoSize, ns.PLACE.subColor)
    card.info:SetPoint("TOP", card.title, "BOTTOM", 0, -5)
    card.detail = Text(card, C.detailSize, C.detailColor)
    card.detail:SetPoint("TOP", card.info, "BOTTOM", 0, -5)
    card:SetScript("OnUpdate", OnUpdate)

    function card:SetLines(title, info, detail)
        self.title:SetText(title or "")
        self.info:SetText(info or "")
        self.detail:SetText(detail or "")
    end

    function card:Open()
        self.wanted = true
        self.openedAt = GetTime()
        self:SetAlpha(0)
        self:Show()
    end

    function card:Close()
        self.wanted = false
        self:Hide()
    end

    cards[#cards + 1] = card
    return card
end

-- Out of the shot, as the camera controls are; back once it's taken.
local events = CreateFrame("Frame")
events:RegisterEvent("SCREENSHOT_STARTED")
events:RegisterEvent("SCREENSHOT_SUCCEEDED")
events:RegisterEvent("SCREENSHOT_FAILED")
events:SetScript("OnEvent", function(_, event)
    for _, card in ipairs(cards) do
        if event == "SCREENSHOT_STARTED" then
            card:Hide()
        elseif card.wanted then
            if card.Refresh then card:Refresh() end
            card:Show()
        end
    end
end)

-- Text helpers shared by the cards.
function ns.CleanText(text)
    if type(text) ~= "string" or text == "" then return nil end
    if issecretvalue and issecretvalue(text) then return nil end
    return text
end

ns.DOT = "  ·  "

-- "Tirisfal Glades, Brill" (or just one of them).
function ns.PlaceText()
    local zone = ns.CleanText(GetRealZoneText()) or ns.CleanText(GetZoneText())
    local sub = ns.CleanText(GetSubZoneText())
    if sub and sub ~= zone then return (zone and zone .. ", " or "") .. sub end
    return zone or ""
end
