-- Alert.lua
-- Xal's Gear Up - the zone alert button: a small icon you can drag anywhere, on screen only
-- while there is an upgrade in your bags, with a number for how many. Hover to see them,
-- click to wear the best one, right-click to skip it. It is the quiet way to show an upgrade,
-- instead of the pop-up (see "How it shows" on the Look page).
local addonName, addonTable = ...
local Alert = addonTable.Alert
local Brand = addonTable.BrandStyle

local SIZE = 44
local BADGE_RATIO = 22 / 64
-- The picture (source art: Dev\mockups\XalsGearUp\ZoneAlert_source.png).
local ART = "Interface\\AddOns\\" .. addonName .. "\\Textures\\ZoneAlert.png"
local DEFAULT_X, DEFAULT_Y = 250, 200

local frame
local offer, offers = nil, {} -- the best upgrade, and all of them
local dimmed = false          -- in combat
local sample = false          -- showing a stand-in so the options window can place it

local function Scale()
    return tonumber(XalsGearUpDB.alertScale) or 1.0
end

local function Place()
    local pos = XalsGearUpDB.alertPos
    frame:ClearAllPoints()
    if pos and pos.point then
        frame:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
    else
        frame:SetPoint("CENTER", UIParent, "CENTER", DEFAULT_X, DEFAULT_Y)
    end
end

local function Tooltip()
    GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
    GameTooltip:SetText("Xal's Gear Up", Brand.HEADER_COLOR[1], Brand.HEADER_COLOR[2], Brand.HEADER_COLOR[3])
    if sample and not offer then
        GameTooltip:AddLine("Sample. Drag it where you want it. A real upgrade shows up here.", 0.85, 0.85, 0.85, true)
    else
        GameTooltip:AddLine(#offers .. (#offers == 1 and " upgrade" or " upgrades") .. " in your bags", 1, 1, 1)
        for _, o in ipairs(offers) do
            local r, g, b = 1, 1, 1
            if o.quality and C_Item and C_Item.GetItemQualityColor then
                r, g, b = C_Item.GetItemQualityColor(o.quality)
            end
            GameTooltip:AddDoubleLine(o.name, o.gain .. " \194\183 " .. o.slotName, r, g, b, 0.33, 1, 0.33)
        end
        GameTooltip:AddLine(" ")
        if dimmed then
            GameTooltip:AddLine("You can wear it after combat.", 0.62, 0.62, 0.62)
        elseif offer then
            GameTooltip:AddLine("Click: wear the first one (" .. offer.slotName .. ")", 0.33, 1, 0.33)
        end
        GameTooltip:AddLine("Right-click: skip the first one", 0.85, 0.85, 0.85)
        local held = addonTable.Core.held
        if held and #held > 0 then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(#held .. " bind-on-equip, not offered:", 0.62, 0.62, 0.62)
            for _, o in ipairs(held) do
                GameTooltip:AddLine("  " .. o.name, 0.62, 0.62, 0.62)
            end
        end
    end
    GameTooltip:AddLine("Drag: move the button", 0.85, 0.85, 0.85)
    GameTooltip:Show()
end

local function Build()
    local f = CreateFrame("Button", nil, UIParent)
    f:SetSize(SIZE, SIZE)
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    f:RegisterForDrag("LeftButton")
    f:SetScale(Scale())
    frame = f
    Place()

    -- a soft pulsing glow behind the picture, added so it reads as light
    local gc = Brand.HEADER_COLOR
    local glow = f:CreateTexture(nil, "BACKGROUND")
    glow:SetTexture("Interface\\Cooldown\\star4")
    glow:SetBlendMode("ADD")
    glow:SetSize(SIZE * 2.4, SIZE * 2.4)
    glow:SetPoint("CENTER")
    glow:SetVertexColor(gc[1], gc[2], gc[3])
    local anim = glow:CreateAnimationGroup()
    anim:SetLooping("BOUNCE")
    local alpha = anim:CreateAnimation("Alpha")
    alpha:SetFromAlpha(0.35)
    alpha:SetToAlpha(0.85)
    alpha:SetDuration(1.1)
    alpha:SetSmoothing("IN_OUT")
    f.glowAnim = anim

    local art = f:CreateTexture(nil, "ARTWORK")
    art:SetAllPoints()
    art:SetTexture(ART)

    -- the count: a round badge with a thin dark ring behind it
    local size = math.floor(SIZE * BADGE_RATIO + 0.5)
    local ring = f:CreateTexture(nil, "OVERLAY", nil, 1)
    ring:SetTexture("Interface\\COMMON\\Indicator-Gray")
    ring:SetSize(size + 4, size + 4)
    ring:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 4, -4)
    ring:SetVertexColor(Brand.BG[1], Brand.BG[2], Brand.BG[3])
    local badge = f:CreateTexture(nil, "OVERLAY", nil, 2)
    badge:SetTexture("Interface\\COMMON\\Indicator-Gray")
    badge:SetSize(size, size)
    badge:SetPoint("CENTER", ring, "CENTER", 0, 0)
    badge:SetVertexColor(gc[1], gc[2], gc[3])
    local text = Brand.FS(f, "", Brand.BODY_SEMIBOLD_FONT_PATH, 14, "OUTLINE", 1, 1, 1)
    text:SetDrawLayer("OVERLAY", 7)
    text:SetPoint("CENTER", badge, "CENTER", 0, 0)
    f.count = text

    -- the Equip pill: pops out beside the button while there is something to wear
    local pill = Brand.MakeButton(f, "Equip", 74, 26, function()
        if offer then addonTable.Core:Equip(offer) end
    end)
    local fill = pill:CreateTexture(nil, "BACKGROUND")
    fill:SetAllPoints()
    fill:SetColorTexture(Brand.PANEL_COLOR[1], Brand.PANEL_COLOR[2], Brand.PANEL_COLOR[3], 1)
    Brand.Rim(pill, "tile", fill, 3, 14)
    pill:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, XalsGearUpDB.pillSide == "left" and "ANCHOR_LEFT" or "ANCHOR_RIGHT")
        if offer then
            GameTooltip:SetText("Wear " .. offer.name, 1, 1, 1)
            GameTooltip:AddLine(offer.gain .. " \194\183 " .. offer.slotName, 0.33, 1, 0.33)
            if dimmed then GameTooltip:AddLine("You can wear it after combat.", 0.62, 0.62, 0.62) end
        else
            GameTooltip:SetText("Equip", 1, 1, 1)
            GameTooltip:AddLine("Sample. It wears the best upgrade.", 0.85, 0.85, 0.85, true)
        end
        GameTooltip:Show()
    end)
    pill:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.pill = pill
    Alert:ApplySide()

    f:SetScript("OnDragStart", function(self)
        GameTooltip:Hide()
        self:StartMoving()
    end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        XalsGearUpDB.alertPos = { point = point, relPoint = relPoint, x = x, y = y }
    end)
    f:SetScript("OnClick", function(_, mouse)
        if not offer then return end
        if mouse == "RightButton" then
            addonTable.Core:Skip(offer)
        else
            addonTable.Core:Equip(offer)
        end
    end)
    f:SetScript("OnEnter", Tooltip)
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return f
end

-- best: the first upgrade (or nil), all: every upgrade, dim: in combat, showSample: nothing
-- real is waiting but the options window is open.
function Alert:Set(best, all, dim, showSample)
    offer, offers, dimmed, sample = best, all or {}, dim and true or false, showSample and true or false
    if not offer and not sample then
        self:Hide()
        return
    end
    frame = frame or Build()
    frame.count:SetText(tostring(offer and #offers or 1))
    frame:SetAlpha(dimmed and 0.55 or 1)
    if dimmed then
        frame.glowAnim:Stop()
    elseif not frame.glowAnim:IsPlaying() then
        frame.glowAnim:Play()
    end
    frame:Show()
    if GameTooltip:IsOwned(frame) then Tooltip() end
end

function Alert:Hide()
    if frame then
        if GameTooltip:IsOwned(frame) then GameTooltip:Hide() end
        frame:Hide()
    end
end

-- A skin or style change: the button is made again in the new colors.
function Alert:Rebuild()
    if frame then
        frame:Hide()
        frame = nil
    end
end

function Alert:SetSampling(on)
    if frame then frame:SetFrameStrata(on and "DIALOG" or "MEDIUM") end
end

-- Which side of the button the Equip pill pops out on ("right" or "left").
function Alert:ApplySide()
    if not frame or not frame.pill then return end
    local pill = frame.pill
    pill:ClearAllPoints()
    if XalsGearUpDB.pillSide == "left" then
        pill:SetPoint("RIGHT", frame, "LEFT", -10, 0)
    else
        pill:SetPoint("LEFT", frame, "RIGHT", 10, 0)
    end
end

function Alert:ApplyScale()
    if frame then frame:SetScale(Scale()) end
end

function Alert:ResetPosition()
    XalsGearUpDB.alertPos = nil
    if frame then Place() end
end
