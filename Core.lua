-- Core.lua
-- Xal's Gear Up - asks your upgrade source (Forever Gear or Pawn, see Sources.lua) about
-- everything in the bags, picks one upgrade to offer, and wears it on a click.
local addonName, addonTable = ...
local Core = addonTable.Core
local Button = addonTable.Button
local Sources = addonTable.Sources

local SCAN_DELAY = 0.4 -- lets a burst of bag events settle, and the source catch up
local NOT_WORN = { [""] = true, INVTYPE_NON_EQUIP_IGNORE = true, INVTYPE_BAG = true }

-- Item bind types from C_Item.GetItemInfo.
local BIND_ON_EQUIP, BIND_ON_USE = 2, 3

Core.held = {} -- upgrades kept back because they would bind when worn
local scheduled = false
local waiting = false -- some item data has not arrived from the server yet

-- The parts of an item link that stay the same as you level: the item and its suffix.
local function ItemKey(link)
    local data = link and link:match("item:([%-%d:]+)")
    if not data then return link end
    local parts = {}
    for part in (data .. ":"):gmatch("([^:]*):") do parts[#parts + 1] = part end
    return (parts[1] or "") .. ":" .. (parts[7] or "")
end

-- The offer for one bag item, or nil when it is not something to wear now.
local function Evaluate(source, link, bag, bagSlot)
    local itemID, _, _, equipLoc, icon = C_Item.GetItemInfoInstant(link)
    if not equipLoc or NOT_WORN[equipLoc] then return nil end

    local name, _, quality, _, needLevel, _, _, _, _, _, _, _, _, bindType = C_Item.GetItemInfo(link)
    if not name then
        waiting = true
        return nil
    end
    -- Items for later levels may be marked as upgrades; they can't be worn yet.
    if needLevel and needLevel > UnitLevel("player") then return nil end

    local offer, pending = source.Evaluate(link, itemID, equipLoc)
    if pending then waiting = true end
    if not offer or GetInventoryItemLink("player", offer.slot) == link then return nil end

    offer.link, offer.key, offer.bag, offer.bagSlot = link, ItemKey(link), bag, bagSlot
    offer.icon, offer.name, offer.quality = icon, name, quality

    -- Wearing a bind-on-equip piece can't be undone, so it is held back unless you allow it.
    if not XalsGearUpDB.allowBind and (bindType == BIND_ON_EQUIP or bindType == BIND_ON_USE) then
        local bound = C_Item.IsBound and C_Item.IsBound(ItemLocation:CreateFromBagAndSlot(bag, bagSlot))
        if not bound then
            Core.held[#Core.held + 1] = offer
            return nil
        end
    end
    return offer
end

-- Every upgrade in the bags, empty slots first, then the biggest gain. The first one is
-- the one the pop-up shows; the zone alert button counts and lists them all.
function Core:FindAll()
    local source = Sources.Active()
    if not source or not source.Ready() then return nil, {} end
    waiting = false
    wipe(self.held)
    local all = {}
    local lastBag = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
    for bag = 0, lastBag do
        for bagSlot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local link = C_Container.GetContainerItemLink(bag, bagSlot)
            if link and not XalsGearUpCharDB.skipped[ItemKey(link)] then
                local offer = Evaluate(source, link, bag, bagSlot)
                if offer then all[#all + 1] = offer end
            end
        end
    end
    table.sort(all, function(a, b) return a.rank > b.rank end)
    return all[1], all
end

function Core:Scan()
    scheduled = false
    local best, all = self:FindAll()
    Button:SetOffer(best, all)
end

function Core:Queue(delay)
    if scheduled then return end
    scheduled = true
    C_Timer.After(delay or SCAN_DELAY, function() Core:Scan() end)
end

-- A bind-on-equip item brings up the game's own question; answering it is left to you.
function Core:Equip(offer)
    if InCombatLockdown() or UnitIsDeadOrGhost("player") then return end
    if C_Container.GetContainerItemLink(offer.bag, offer.bagSlot) ~= offer.link then
        self:Queue(0) -- it moved in the bags since the last look
        return
    end
    C_Item.EquipItemByName(offer.link, offer.slot)
end

function Core:Skip(offer)
    XalsGearUpCharDB.skipped[offer.key] = offer.link
    self:Scan()
    addonTable.SettingsPanel:Update()
end

function Core:SetSource(key)
    XalsGearUpDB.source = key
    self:Scan()
    addonTable.SettingsPanel:Update()
end

-- Which spec Pawn's scale is followed for, per character.
function Core:SetSpec(spec)
    XalsGearUpCharDB.spec = spec
    self:Scan()
    addonTable.SettingsPanel:Update()
end

function Core:SetAllowBind(on)
    XalsGearUpDB.allowBind = on and true or false
    self:Scan()
    addonTable.SettingsPanel:Update()
end

function Core:ClearSkipped()
    wipe(XalsGearUpCharDB.skipped)
    self:Scan()
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")

events:SetScript("OnEvent", function(self, event, arg1, arg2)
    if event == "ADDON_LOADED" then
        if arg1 ~= addonName then return end
        XalsGearUpDB = XalsGearUpDB or {}
        XalsGearUpDB.look = XalsGearUpDB.look or "square"
        XalsGearUpDB.source = XalsGearUpDB.source or "forevergear"
        XalsGearUpDB.mode = XalsGearUpDB.mode or "alert" -- the zone alert button; "popup" is the other
        -- applied here, before any window is built, so everything picks them up
        XalsGearUpDB.skin = addonTable.BrandStyle.ApplySkin(XalsGearUpDB.skin)
        XalsGearUpDB.style = addonTable.BrandStyle.ApplyStyle(XalsGearUpDB.style)
        XalsGearUpCharDB = XalsGearUpCharDB or {}
        XalsGearUpCharDB.skipped = XalsGearUpCharDB.skipped or {}
    elseif event == "PLAYER_LOGIN" then
        Button:Init()
        Button:SetCombat(InCombatLockdown())
        addonTable.SettingsPanel:Init()
        addonTable.MinimapButton:Init()
        addonTable.WhatsNew:CheckAndShow()
        for _, name in ipairs({
            "PLAYER_ENTERING_WORLD", "BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED",
            "PLAYER_LEVEL_UP", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
            "GET_ITEM_INFO_RECEIVED",
        }) do
            self:RegisterEvent(name)
        end
        -- look again when profiles or weights change in either one
        for _, source in ipairs(Sources.ORDER) do
            if source.Present() then source.Watch(function() Core:Queue() end) end
        end
        Core:Queue(1.5)
        -- a character on Pawn that has not picked a spec yet gets the Upgrades page to pick one
        C_Timer.After(4, function()
            local source = Sources.Active()
            if source and source.key == "pawn" and source.NeedsSpec() and #source.Specs() > 0 then
                addonTable.SettingsPanel:OpenTo("Upgrades")
            end
        end)
    elseif event == "PLAYER_REGEN_DISABLED" then
        Button:SetCombat(true)
    elseif event == "PLAYER_REGEN_ENABLED" then
        Button:SetCombat(false)
        Core:Queue()
    elseif event == "GET_ITEM_INFO_RECEIVED" then
        -- arg2 is false when the server has no such item; asking again would never end
        if waiting and arg2 ~= false then Core:Queue() end
    else
        Core:Queue()
    end
end)
