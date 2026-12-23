-- MinimapButton.lua
-- Xal's Gear Up: the minimap button (LibDataBroker and LibDBIcon). It wears the
-- shield; clicking it opens the options.
local addonName, addonTable = ...
local MinimapButton = addonTable.MinimapButton

local NAME = addonName
local SIZE = 34
local ART = "Interface\\AddOns\\" .. addonName .. "\\Textures\\MinimapIcon_v1"

local icons

function MinimapButton:Init()
    if icons then return end
    icons = LibStub("LibDBIcon-1.0")
    local ldb = LibStub("LibDataBroker-1.1"):NewDataObject(NAME, {
        type = "launcher",
        text = "Xal's Gear Up",
        icon = ART,
        OnClick = function() addonTable.SettingsPanel:Open() end,
        OnTooltipShow = function(tooltip)
            tooltip:AddLine("Xal's Gear Up")
            tooltip:AddLine("|cff999999Click|r to open the options", 1, 1, 1)
        end,
    })
    XalsGearUpDB.minimap = XalsGearUpDB.minimap or { hide = false }
    icons:Register(NAME, ldb, XalsGearUpDB.minimap)
    -- The shield is the whole button: no border or backing of its own.
    if icons.SetButtonSize then
        icons:SetButtonSize(NAME, SIZE)
        icons:RemoveButtonBorder(NAME)
        icons:RemoveButtonBackground(NAME)
        icons:SetButtonIcon(NAME, ART, SIZE, "CENTER", 0, 0)
    end
end

function MinimapButton:IsShown()
    return not (XalsGearUpDB.minimap and XalsGearUpDB.minimap.hide)
end

function MinimapButton:SetShown(shown)
    XalsGearUpDB.minimap.hide = not shown
    if not icons then return end
    if shown then icons:Show(NAME) else icons:Hide(NAME) end
end
