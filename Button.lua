-- Button.lua
-- Xal's Gear Up - the button on screen. It is an ordinary (not secure) button, so it can
-- come, go and change look at any time; wearing an item is held back during combat.
local _, addonTable = ...
local Button = addonTable.Button
local Looks = addonTable.Looks

-- from the middle of the screen; to the right, clear of where the options window opens
local DEFAULT_X, DEFAULT_Y = 300, -100

local frame
local looks = {}
local offer            -- the upgrade waiting, from Core
local offers = {}      -- every upgrade waiting (the alert button counts them)
local sampling = false -- true while the options window is open
local inCombat = false

local function Place()
    local pos = XalsGearUpDB.pos
    frame:ClearAllPoints()
    frame:SetPoint("CENTER", UIParent, "CENTER", pos and pos.x or DEFAULT_X, pos and pos.y or DEFAULT_Y)
end

local function Tooltip()
    GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
    if offer then
        GameTooltip:SetBagItem(offer.bag, offer.bagSlot)
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(offer.from .. ", " .. offer.gain, 0.62, 0.62, 0.62)
        if inCombat then
            GameTooltip:AddLine("You can wear it after combat.", 0.62, 0.62, 0.62)
        else
            GameTooltip:AddLine("Click: wear it (" .. offer.slotName .. ")", 0.33, 1, 0.33)
        end
        GameTooltip:AddLine("Right-click: skip this item", 0.85, 0.85, 0.85)
        GameTooltip:AddLine("Drag: move the button", 0.85, 0.85, 0.85)
    else
        GameTooltip:SetText("Xal's Gear Up - sample")
        GameTooltip:AddLine("Drag it where you want it. A real upgrade shows up here.", 0.85, 0.85, 0.85, true)
    end
    GameTooltip:Show()
end

function Button:Refresh()
    if not frame then return end
    local item = offer or (sampling and Looks.SAMPLE) or nil
    -- the quiet way: a small alert button instead of the pop-up
    if XalsGearUpDB.mode == "alert" then
        frame:Hide()
        addonTable.Alert:Set(offer, offers, inCombat and offer ~= nil, sampling and not offer)
        return
    end
    addonTable.Alert:Hide()
    if not item then
        if GameTooltip:IsOwned(frame) then GameTooltip:Hide() end
        frame:Hide()
        return
    end

    local kind = Looks.SIZE[XalsGearUpDB.look] and XalsGearUpDB.look or "square"
    if not looks[kind] then
        looks[kind] = Looks.Create(kind, frame)
        looks[kind]:SetPoint("CENTER", frame, "CENTER", 0, 0)
    end
    for key, look in pairs(looks) do look:SetShown(key == kind) end

    frame:SetSize(Looks.SIZE[kind][1], Looks.SIZE[kind][2])
    looks[kind]:Fill(item)
    looks[kind]:SetDimmed(inCombat and offer ~= nil)
    frame:Show()
    if GameTooltip:IsOwned(frame) then Tooltip() end
end

-- A look keeps the skin and style it was built in, so after a change they are made again.
function Button:Rebuild()
    for key, look in pairs(looks) do
        look:Hide()
        looks[key] = nil
    end
    addonTable.Alert:Rebuild()
    self:Refresh()
end

function Button:SetOffer(new, all)
    offer, offers = new, all or {}
    self:Refresh()
end

function Button:SetSampling(on)
    sampling = on and true or false
    addonTable.Alert:SetSampling(sampling)
    -- above the options window while that is open, so it can never hide behind it
    if frame then frame:SetFrameStrata(sampling and "DIALOG" or "MEDIUM") end
    self:Refresh()
end

function Button:SetCombat(on)
    inCombat = on and true or false
    self:Refresh()
end

function Button:ResetPosition()
    XalsGearUpDB.pos = nil
    if frame then Place() end
    addonTable.Alert:ResetPosition()
end

function Button:Init()
    frame = CreateFrame("Button", "XalsGearUpButton", UIParent)
    frame:SetSize(Looks.SIZE.square[1], Looks.SIZE.square[2])
    frame:SetFrameStrata("MEDIUM")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    frame:RegisterForDrag("LeftButton")
    frame:Hide()

    frame:SetScript("OnDragStart", function(self)
        GameTooltip:Hide()
        self:StartMoving()
    end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local x, y = self:GetCenter()
        local midX, midY = UIParent:GetCenter()
        if x and y and midX and midY then
            XalsGearUpDB.pos = { x = x - midX, y = y - midY }
        end
        Place()
    end)
    frame:SetScript("OnClick", function(_, mouse)
        if not offer then return end
        if mouse == "RightButton" then
            addonTable.Core:Skip(offer)
        else
            addonTable.Core:Equip(offer)
        end
    end)
    frame:SetScript("OnEnter", Tooltip)
    frame:SetScript("OnLeave", function() GameTooltip:Hide() end)

    Place()
end
