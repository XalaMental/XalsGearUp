-- Sources.lua
-- Xal's Gear Up - who decides what is an upgrade: Forever Gear or Pawn, your pick.
-- Each is only asked through its own functions; nothing of theirs is changed.
--
-- A source's Evaluate(link, itemID, equipLoc) answers with
--     { slot, slotName, gain, rank, from }   when it calls the item an upgrade,
--     nil                                    when it doesn't, and
--     nil, true                              when it can't say yet (data on its way).
local _, addonTable = ...
local Sources = addonTable.Sources

local MAIN, OFF = 16, 17
local SLOT_NAMES = {
    [1] = "Head", [2] = "Neck", [3] = "Shoulder", [5] = "Chest", [6] = "Waist",
    [7] = "Legs", [8] = "Feet", [9] = "Wrist", [10] = "Hands", [11] = "Ring 1",
    [12] = "Ring 2", [13] = "Trinket 1", [14] = "Trinket 2", [15] = "Back",
    [16] = "Main hand", [17] = "Off hand", [18] = "Ranged",
}

--------------------------------------------------------------------------------
-- Forever Gear
--------------------------------------------------------------------------------
local foreverGear = { key = "forevergear", name = "Forever Gear" }

function foreverGear.Present()
    return _G.ForeverGearAPI ~= nil
end

function foreverGear.Ready()
    return foreverGear.Present() and _G.ForeverGearAPI:IsReady()
end

-- Calls queue() when a profile, weight or threshold changes over there.
function foreverGear.Watch(queue)
    local api = _G.ForeverGearAPI
    if api and api.RegisterCallback then
        api:RegisterCallback("XalsGearUp", function() queue() end)
    end
end

-- Items you told Forever Gear to ignore are saved per character name; a Forever name may
-- be saved as just the first part or as both parts.
local function IgnoredInForeverGear(itemID)
    local saved = ForeverGearDB and ForeverGearDB.ignoredGear
    if type(saved) ~= "table" or not itemID then return false end
    local first = UnitName("player")
    local full = GetUnitName and GetUnitName("player", true)
    for name, list in pairs(saved) do
        if type(name) == "string" and type(list) == "table" and list[itemID] == true then
            if name == first or name == full or (first and name:sub(1, #first + 1) == first .. " ") then
                return true
            end
        end
    end
    return false
end

-- True when wearing it would take off something you are ignoring.
local function ReplacesIgnored(comparison, equipLoc)
    if comparison.combinedHands or equipLoc == "INVTYPE_2HWEAPON" then
        return IgnoredInForeverGear(GetInventoryItemID("player", MAIN))
            or IgnoredInForeverGear(GetInventoryItemID("player", OFF))
    end
    return IgnoredInForeverGear(GetInventoryItemID("player", comparison.slot))
end

-- What the button says it gains, and a number to put the best one first.
local function ForeverGearGain(score, comparison, reason)
    local empty = comparison.link == nil and (not comparison.links or #comparison.links == 0)
    if empty then return "Empty slot", math.huge end
    local old = comparison.score
    if score and old and old > 0 and score > old + 0.0001 then
        local percent = (score - old) / old * 100
        return string.format("+%.1f%%", percent), percent
    end
    if reason == "armor" then return "+Armor", 0 end
    return "Upgrade", 0
end

function foreverGear.Evaluate(link, _, equipLoc)
    local api = _G.ForeverGearAPI
    if not api:IsUpgrade(link) then return nil end
    local state, score, comparison, reason = api:GetUpgradeState(link)
    if comparison and comparison.reason == "missingEquippedItemData" then return nil, true end
    if state ~= 1 or not comparison or comparison.unavailable or not comparison.slot then return nil end
    if ReplacesIgnored(comparison, equipLoc) then return nil end

    local gain, rank = ForeverGearGain(score, comparison, reason)
    local profile = api:GetActiveProfileName()
    return {
        slot = comparison.slot,
        slotName = comparison.combinedHands and "Both hands" or SLOT_NAMES[comparison.slot] or "Gear",
        gain = gain, rank = rank,
        from = profile and ("Forever Gear: " .. profile) or "Forever Gear",
    }
end

--------------------------------------------------------------------------------
-- Pawn (its scales, so Pawn Forever's weights count when they are switched on)
--------------------------------------------------------------------------------
local pawn = { key = "pawn", name = "Pawn" }

local PAWN_SLOTS = {
    INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 },
    INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 }, INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 },
    INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 },
    INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 }, INVTYPE_CLOAK = { 15 },
    INVTYPE_WEAPON = { MAIN, OFF }, INVTYPE_2HWEAPON = { MAIN }, INVTYPE_WEAPONMAINHAND = { MAIN },
    INVTYPE_WEAPONOFFHAND = { OFF }, INVTYPE_SHIELD = { OFF }, INVTYPE_HOLDABLE = { OFF },
    INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 }, INVTYPE_THROWN = { 18 },
    INVTYPE_RELIC = { 18 },
}

function pawn.Present()
    return type(PawnIsItemAnUpgrade) == "function" and type(PawnGetItemData) == "function"
end

function pawn.Ready()
    return pawn.Present() and PawnIsReady() and true or false
end

-- Pawn redraws its tooltips when a scale is changed, shown or hidden.
function pawn.Watch(queue)
    if type(PawnResetTooltips) == "function" then
        hooksecurefunc("PawnResetTooltips", function() queue() end)
    end
end

local function CanDual()
    return CanDualWield and CanDualWield() and true or false
end

-- What an equipped item is worth on one of Pawn's scales.
local function PawnValue(slot, scale)
    local link = GetInventoryItemLink("player", slot)
    local item = link and PawnGetItemData(link)
    if not item then return 0 end
    local _, unenchanted = PawnGetSingleValueFromItem(item, scale)
    return unenchanted or 0
end

-- Which slot to wear it in. For rings and one-handers: an empty one, else the one holding
-- the item Pawn compared against, else the weaker of the two.
local function PawnSlot(equipLoc, upgrade)
    local slots = PAWN_SLOTS[equipLoc]
    if not slots then return nil end
    if equipLoc == "INVTYPE_WEAPONOFFHAND" and not CanDual() then return nil end
    if equipLoc == "INVTYPE_WEAPON" and not CanDual() then return MAIN end
    local first, second = slots[1], slots[2]
    if not second then return first end

    local firstID, secondID = GetInventoryItemID("player", first), GetInventoryItemID("player", second)
    if not firstID then return first end
    if not secondID then return second end
    local old = upgrade.ExistingItemLink and tonumber(upgrade.ExistingItemLink:match("item:(%d+)"))
    if old == firstID then return first end
    if old == secondID then return second end
    return PawnValue(second, upgrade.ScaleName) < PawnValue(first, upgrade.ScaleName) and second or first
end

-- Pawn judges every visible scale on its own, so mixing them lets one scale hand you an
-- item and another hand the old one back. So one scale decides: the visible one made for
-- this class and the spec chosen for this character (Pawn Forever's if there is one).
-- Nil when no spec is chosen yet or no visible scale matches it; then nothing is offered.
local function PawnScaleForSpec(spec)
    if not spec or not PawnCommon or not PawnCommon.Scales or type(PawnIsScaleVisible) ~= "function" then return nil end
    local _, _, classID = UnitClass("player")
    local pick, pickForever
    for name, scale in pairs(PawnCommon.Scales) do
        if scale.ClassID == classID and scale.SpecID == spec and PawnIsScaleVisible(name) then
            local forever = scale.Provider == "PawnForever"
            if not pick or (forever and not pickForever) or (forever == pickForever and name < pick) then
                pick, pickForever = name, forever
            end
        end
    end
    return pick
end

local function PawnDecidingScale()
    return PawnScaleForSpec(XalsGearUpCharDB and XalsGearUpCharDB.spec)
end

-- The specs Pawn has scales for, for this class: { { id, name }, ... } in spec order.
function pawn.Specs()
    local list = {}
    if not PawnCommon or not PawnCommon.Scales then return list end
    local _, _, classID = UnitClass("player")
    local seen = {}
    for _, scale in pairs(PawnCommon.Scales) do
        if scale.ClassID == classID and scale.SpecID and not seen[scale.SpecID] then
            seen[scale.SpecID] = true
            local ok, _, name = pcall(PawnGetSpecializationInfoForClassID, classID, scale.SpecID)
            list[#list + 1] = { id = scale.SpecID, name = (ok and name) or ("Spec " .. scale.SpecID) }
        end
    end
    table.sort(list, function(a, b) return a.id < b.id end)
    return list
end

-- True when this character has not said which spec to follow yet.
function pawn.NeedsSpec()
    return pawn.Present() and not (XalsGearUpCharDB and XalsGearUpCharDB.spec)
end

-- True when Pawn has no switched-on scale for the spec that was chosen.
function pawn.SpecHasNoScale()
    local spec = XalsGearUpCharDB and XalsGearUpCharDB.spec
    return spec ~= nil and PawnScaleForSpec(spec) == nil
end

function pawn.Evaluate(link, itemID, equipLoc)
    local item = PawnGetItemData(link)
    if not item then return nil end            -- nothing on it that Pawn scores
    if not item.Link then return nil, true end -- its stats have not arrived
    -- armor and weapons this character can't use at all
    if item.CanEquip == false then return nil end
    if C_PlayerInfo and C_PlayerInfo.CanUseItem and C_PlayerInfo.CanUseItem(itemID) == false then return nil end

    local upgrades = PawnIsItemAnUpgrade(item)
    if not upgrades then return nil end
    local deciding = PawnDecidingScale()
    if not deciding then return nil end        -- no spec chosen, or no scale for it: nothing to judge by
    local best
    for _, upgrade in pairs(upgrades) do
        if upgrade.PercentUpgrade and upgrade.ScaleName == deciding
            and (not best or upgrade.PercentUpgrade > best.PercentUpgrade) then
            best = upgrade
        end
    end
    if not best then return nil end

    local slot = PawnSlot(equipLoc, best)
    if not slot then return nil end

    local gain, rank
    local percent = best.PercentUpgrade * 100
    if not GetInventoryItemID("player", slot) then
        gain, rank = "Empty slot", math.huge
    elseif best.PercentUpgrade >= (PawnBigUpgradeThreshold or 100) then
        gain, rank = "Upgrade", percent -- too big a number to mean anything; Pawn hides it too
    else
        gain, rank = string.format("+%.1f%%", percent), percent
    end
    return {
        slot = slot,
        slotName = equipLoc == "INVTYPE_2HWEAPON" and "Both hands" or SLOT_NAMES[slot] or "Gear",
        gain = gain, rank = rank,
        from = "Pawn: " .. (best.LocalizedScaleName or best.ScaleName),
    }
end

--------------------------------------------------------------------------------
Sources.ORDER = { foreverGear, pawn }

-- The one in use: your pick, or the other if your pick isn't turned on.
function Sources.Active()
    local fallback
    for _, source in ipairs(Sources.ORDER) do
        if source.Present() then
            if source.key == XalsGearUpDB.source then return source end
            fallback = fallback or source
        end
    end
    return fallback
end
