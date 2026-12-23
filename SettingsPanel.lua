-- SettingsPanel.lua
-- Xal's Gear Up - settings.
--
-- The family layout: a sidebar of sections, one small page each, every setting in its own
-- card, and a window as tall as the open page. The standalone window is the main way in
-- (/gearup); the game's AddOns list has an entry that opens it.
local _, addonTable = ...
local SettingsPanel = addonTable.SettingsPanel
local Brand = addonTable.BrandStyle
local Looks = addonTable.Looks
local Button = addonTable.Button

local PANEL_NAME = "Xal's Gear Up"
local WINDOW_NAME = "XalsGearUpOptionsWindow"

local SIDEBAR_W, CONTENT_W = 132, 480 -- the style picker is 452 wide
local WIN_W = 20 + SIDEBAR_W + 34 + CONTENT_W + 20
local PAD, GAP = 14, 14
local TAB_TOP, TAB_STEP = 96, 32      -- where the sidebar tabs start and how far apart they are
local DISCORD_ROOM = 62               -- the Discord link under them: its height, bottom margin and a gap
local LABEL_SIZE, DESC_SIZE = 14, 13
local INNER_W = CONTENT_W - PAD * 2
local MAX_SKIPPED_SHOWN = 12

local window, content
local cards, refreshers, tabs = {}, {}, {}
local active = "Home"

local function Color(fs, c)
    fs:SetTextColor(c[1], c[2], c[3], 1)
end

--------------------------------------------------------------------------------
-- Cards. Everything inside one chains off card.anchor (the last thing added), so
-- the card can be sized from that element's real bottom once the page has drawn.
--------------------------------------------------------------------------------
local function NewCard(title)
    local card = CreateFrame("Frame", nil, content)
    local previous = cards[#cards]
    if previous then
        card:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", 0, -GAP)
    else
        -- a styled card's glow reaches outside it; start lower so it isn't cut off
        card:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -Brand.StyleLayout().topPad)
    end
    card:SetWidth(CONTENT_W)
    card:SetHeight(60)
    Brand.Rim(card, "inner")

    local top = card:CreateTexture(nil, "ARTWORK")
    top:SetColorTexture(0, 0, 0, 0)
    top:SetHeight(1)
    top:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -4)
    top:SetWidth(INNER_W)
    card.anchor = top

    if title then
        local head = Brand.FS(card, title, Brand.BODY_SEMIBOLD_FONT_PATH, 15, "", 1, 1, 1)
        Color(head, Brand.HEADER_COLOR)
        head:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -PAD)
        card.anchor = head
    end
    cards[#cards + 1] = card
    return card
end

local function Place(card, element, gap, x)
    element:SetPoint("TOPLEFT", card.anchor, "BOTTOMLEFT", x or 0, -gap)
    card.anchor = element
end

local function Note(card, text, gap)
    local fs = Brand.FS(card, "", Brand.BODY_FONT_PATH, DESC_SIZE, "", 1, 1, 1)
    Color(fs, Brand.DESC_COLOR)
    fs:SetWidth(INNER_W)
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(true)
    fs:SetText(text)
    Place(card, fs, gap or 8)
    return fs
end

-- The ground a button picture sits on, like the game world behind it.
local function Ground(parent, w, h)
    local ground = CreateFrame("Button", nil, parent)
    ground:SetSize(w, h)
    local tex = ground:CreateTexture(nil, "BACKGROUND")
    tex:SetAllPoints()
    tex:SetColorTexture(0.11, 0.13, 0.11, 1)
    return ground
end

local function Picture(ground, kind)
    local look = Looks.Create(kind, ground)
    look:SetPoint("CENTER", ground, "CENTER", 0, 0)
    look:Fill(Looks.SAMPLE)
end

--------------------------------------------------------------------------------
-- Pages
--------------------------------------------------------------------------------
local function HomePage()
    local card = NewCard(nil)
    local ground = Ground(card, INNER_W, 150)
    ground:EnableMouse(false)
    Picture(ground, XalsGearUpDB.look)
    Place(card, ground, 12)

    local lead = Brand.FS(card, "See an upgrade. Click it on.", Brand.TITLE_FONT_PATH, 16, "", 1, 1, 1)
    Color(lead, Brand.HEADER_COLOR)
    lead:SetWidth(INNER_W)
    lead:SetJustifyH("CENTER")
    Place(card, lead, 12)

    Note(card, "While Forever Gear or Pawn (your pick, on the Upgrades page) sees an upgrade in your bags, a button stays on your screen. Click it to wear the item, right-click to skip it, drag it to move it. One shows at a time: empty slots first, then the biggest gain. In combat it greys out until the fight is over.", 14)
end

local function UpgradesPage()
    local Sources = addonTable.Sources
    local card = NewCard("Upgrades come from")
    Note(card, "Pick who decides what is an upgrade. Each uses its own stat weights, so they can disagree on an item and on the percentage.")

    local row = CreateFrame("Frame", nil, card)
    row:SetSize(INNER_W, 28)
    Place(card, row, 12)
    local using = Sources.Active()
    local off = {}
    for i, source in ipairs(Sources.ORDER) do
        local present = source.Present()
        local button = Brand.MakeButton(row, source.name, 176, 28,
            present and function() addonTable.Core:SetSource(source.key) end or nil)
        button:SetPoint("TOPLEFT", row, "TOPLEFT", (i - 1) * 190, 0)
        button:SetSelected(source == using)
        if not present then
            button:SetBorderColor(0.4, 0.4, 0.4)
            off[#off + 1] = source.name
        end
    end

    if not using then
        Note(card, "Neither one is turned on, so there is nothing to show. Turn one on in the game's AddOns list.", 12)
    elseif #off > 0 then
        Note(card, off[1] .. " isn't turned on, so " .. using.name .. " is being used.", 12)
    end

    -- Wearing a bind-on-equip piece can't be undone, so those are kept back unless allowed.
    local bindCard = NewCard("Bind on equip")
    Note(bindCard, "Wearing a bind-on-equip item locks it to you for good. They are not offered unless you turn this on. The alert's tooltip lists any that are being held back.")
    local bindRow = CreateFrame("Frame", nil, bindCard)
    bindRow:SetSize(INNER_W, 24)
    Place(bindCard, bindRow, 12)
    local check = Brand.MakeCheckbox(bindRow, 22)
    check:SetPoint("LEFT", bindRow, "LEFT", 0, 0)
    check:SetChecked(XalsGearUpDB.allowBind)
    check.OnToggle = function(self) addonTable.Core:SetAllowBind(self:GetChecked()) end
    local bindLabel = Brand.FS(bindRow, "Offer bind-on-equip items too", Brand.BODY_FONT_PATH, LABEL_SIZE, "", 1, 1, 1)
    Color(bindLabel, Brand.TEXT_COLOR)
    bindLabel:SetPoint("LEFT", check, "RIGHT", 10, 0)

    -- Pawn keeps a scale per spec and judges each on its own, so this character follows one.
    if using and using.key == "pawn" then
        local specs = using.Specs()
        local specCard = NewCard("Spec to follow")
        Note(specCard, "Pawn has a scale for each spec. Pick the spec this character plays and only that scale decides what is an upgrade. Change it here if you change specs.")
        if #specs == 0 then
            Note(specCard, "Pawn has no scales for this class.", 12)
        else
            local grid = CreateFrame("Frame", nil, specCard)
            local half = (INNER_W - 8) / 2
            local rows = math.ceil(#specs / 2)
            grid:SetSize(INNER_W, rows * 34 - 6)
            Place(specCard, grid, 12)
            for i, spec in ipairs(specs) do
                local button = Brand.MakeButton(grid, spec.name, half, 28, function() addonTable.Core:SetSpec(spec.id) end)
                button:SetPoint("TOPLEFT", grid, "TOPLEFT", ((i - 1) % 2) * (half + 8), -math.floor((i - 1) / 2) * 34)
                button:SetSelected(spec.id == XalsGearUpCharDB.spec)
            end
            if using.NeedsSpec() then
                Note(specCard, "Nothing is offered until you pick one.", 12)
            elseif using.SpecHasNoScale() then
                Note(specCard, "Pawn doesn't have a scale switched on for that spec, so nothing is offered. Turn one on in Pawn.", 12)
            end
        end
    end
end

-- The style (shapes, XalsStyles.lua) and the skin (colors, XalsSkins.lua), both shared by
-- every Xal's addon. Picking either redraws this window right away.
local function SkinPage()
    local styleCard = NewCard("Style")
    Note(styleCard, "The shape of every Xal's Gear Up window.")
    local picker = Brand.MakeStylePicker(styleCard, function(key)
        -- this window is about to be rebuilt, so wait until the click has finished
        C_Timer.After(0, function() SettingsPanel:ApplyStyleLive(key) end)
    end)
    Place(styleCard, picker, Brand.IsStyled() and 20 or 16)

    local skinCard = NewCard("Skin")
    Note(skinCard, "The colors every Xal's Gear Up window uses. The layout never changes.")
    local Skins = Brand.GetSkins()
    if not Skins then return end

    local function HexRgb(hex)
        local h = hex:gsub("#", "")
        return tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255
    end
    local TILE_W, TILE_H, TILE_GAP = 144, 112, 10
    -- styled tiles are little framed windows and need a bit more room
    local rowStep = Brand.IsStyled() and 126 or TILE_H + TILE_GAP
    local grid = CreateFrame("Frame", nil, skinCard)
    local rows = math.ceil(#Skins.ORDER / 3)
    grid:SetSize(INNER_W, (rows - 1) * rowStep + (Brand.IsStyled() and 126 or TILE_H))
    Place(skinCard, grid, Brand.IsStyled() and 20 or 16)

    for i, key in ipairs(Skins.ORDER) do
        local p = Skins.Get(key)
        local picked = key == Brand.skinKey
        local tile = Brand.MakeSkinTile(grid, p, Skins.LABELS[key], picked)
        if not tile then
            tile = CreateFrame("Button", nil, grid)
            tile:SetSize(TILE_W, TILE_H)
            local fill = tile:CreateTexture(nil, "BACKGROUND")
            fill:SetAllPoints()
            fill:SetColorTexture(Brand.PANEL_COLOR[1], Brand.PANEL_COLOR[2], Brand.PANEL_COLOR[3], 1)
            local rim = Brand.Rim(tile, picked and "tileOn" or "tile", tile, 3, 14)

            -- a little window in that skin's colors
            local edge = tile:CreateTexture(nil, "BORDER")
            edge:SetPoint("TOPLEFT", 12, -12)
            edge:SetPoint("BOTTOMRIGHT", -12, 32)
            edge:SetColorTexture(HexRgb(p.line))
            local win = tile:CreateTexture(nil, "ARTWORK", nil, 1)
            win:SetPoint("TOPLEFT", edge, "TOPLEFT", 3, -3)
            win:SetPoint("BOTTOMRIGHT", edge, "BOTTOMRIGHT", -3, 3)
            win:SetColorTexture(HexRgb(p.window))
            local function Line(y, width, hex)
                local line = tile:CreateTexture(nil, "ARTWORK", nil, 2)
                line:SetPoint("TOPLEFT", win, "TOPLEFT", 9, -y)
                line:SetSize(width, 6)
                line:SetColorTexture(HexRgb(hex))
            end
            Line(9, 62, p.header)
            Line(23, 92, p.body)
            Line(37, 76, p.desc)

            local label = tile:CreateFontString(nil, "OVERLAY")
            label:SetFont(Brand.BODY_SEMIBOLD_FONT_PATH, 12, "")
            label:SetPoint("BOTTOM", tile, "BOTTOM", 0, 11)
            label:SetText(Skins.LABELS[key])
            local function PaintLabel()
                local c = picked and Brand.BODY_COLOR or Brand.DESC_COLOR
                label:SetTextColor(c[1], c[2], c[3], 1)
            end
            PaintLabel()
            tile:SetScript("OnEnter", function()
                rim:SetKind("tileOn")
                label:SetTextColor(Brand.HOVER_COLOR[1], Brand.HOVER_COLOR[2], Brand.HOVER_COLOR[3], 1)
            end)
            tile:SetScript("OnLeave", function()
                rim:SetKind(picked and "tileOn" or "tile")
                PaintLabel()
            end)
        end
        tile:SetScript("OnClick", function()
            if key == Brand.skinKey then return end
            C_Timer.After(0, function() SettingsPanel:ApplySkinLive(key) end)
        end)
        local col, row = (i - 1) % 3, math.floor((i - 1) / 3)
        tile:SetPoint("TOPLEFT", grid, "TOPLEFT", col * (TILE_W + TILE_GAP), -row * rowStep)
    end
end

local function LookPage()
    -- how an upgrade shows up: the pop-up with its three looks, or the small alert button
    local modeCard = NewCard("How it shows")
    Note(modeCard, "The pop-up is a button with the item on it. The zone alert button is a small icon with a number that you hover or click when you are ready.")
    local modeRow = CreateFrame("Frame", nil, modeCard)
    modeRow:SetSize(INNER_W, 28)
    Place(modeCard, modeRow, 12)
    local alertMode = XalsGearUpDB.mode == "alert"
    for i, option in ipairs({ { "popup", "Pop-up" }, { "alert", "Zone alert button" } }) do
        local button = Brand.MakeButton(modeRow, option[2], 176, 28, function()
            XalsGearUpDB.mode = option[1]
            Button:Refresh()
            SettingsPanel:Update()
        end)
        button:SetPoint("TOPLEFT", modeRow, "TOPLEFT", (i - 1) * 190, 0)
        button:SetSelected((option[1] == "alert") == alertMode)
    end

    if alertMode then
        local sizeCard = NewCard("Alert button")
        Note(sizeCard, "It is on screen while the options window is open, so you can drag it where you want it. Click wears the best upgrade, right-click skips it, hover lists them all.")
        Note(sizeCard, "The Equip pill pops out beside the button while there is something to wear. Pick the side it opens on.", 12)
        local sideRow = CreateFrame("Frame", nil, sizeCard)
        sideRow:SetSize(INNER_W, 28)
        Place(sizeCard, sideRow, 12)
        for i, option in ipairs({ { "left", "Pill on the left" }, { "right", "Pill on the right" } }) do
            local button = Brand.MakeButton(sideRow, option[2], 176, 28, function()
                XalsGearUpDB.pillSide = option[1]
                addonTable.Alert:ApplySide()
                SettingsPanel:Update()
            end)
            button:SetPoint("TOPLEFT", sideRow, "TOPLEFT", (i - 1) * 190, 0)
            button:SetSelected(option[1] == (XalsGearUpDB.pillSide == "left" and "left" or "right"))
        end

        local value = Brand.FS(sizeCard, "", Brand.BODY_FONT_PATH, LABEL_SIZE, "", 1, 1, 1)
        Color(value, Brand.TEXT_COLOR)
        Place(sizeCard, value, 14)
        local slider = Brand.MakeSlider(nil, sizeCard, INNER_W - 20)
        Place(sizeCard, slider, 10)
        slider:SetMinMaxValues(0.5, 2.0)
        slider:SetValueStep(0.1)
        slider:SetObeyStepOnDrag(true)
        local function ShowSize(v) value:SetText("Size  " .. math.floor(v * 100 + 0.5) .. "%") end
        slider:SetValue(tonumber(XalsGearUpDB.alertScale) or 1.0)
        ShowSize(slider:GetValue())
        slider:SetScript("OnValueChanged", function(_, v)
            XalsGearUpDB.alertScale = math.floor(v * 10 + 0.5) / 10
            ShowSize(XalsGearUpDB.alertScale)
            addonTable.Alert:ApplyScale()
        end)
        return
    end

    local card = NewCard("Button look")
    Note(card, "Pick one. The button on your screen changes as you click.")

    local row = CreateFrame("Frame", nil, card)
    Place(card, row, 12)

    local buttons = {}
    local function ShowPick()
        for key, button in pairs(buttons) do button:SetSelected(key == XalsGearUpDB.look) end
    end

    local half = (INNER_W - 10) / 2
    -- where each picture goes: the two small looks side by side, the wide card under them
    local spots = {
        square = { 0, 0, half, 146 },
        medallion = { half + 10, 0, half, 146 },
        card = { 0, 188, INNER_W, 108 },
    }
    for _, kind in ipairs(Looks.ORDER) do
        local x, y, w, h = unpack(spots[kind])
        local function Pick()
            XalsGearUpDB.look = kind
            ShowPick()
            Button:Refresh()
        end
        local ground = Ground(row, w, h)
        ground:SetPoint("TOPLEFT", row, "TOPLEFT", x, -y)
        ground:SetScript("OnClick", Pick)
        Picture(ground, kind)
        local button = Brand.MakeButton(row, Looks.NAMES[kind], 160, 28, Pick)
        button:SetPoint("TOP", ground, "BOTTOM", 0, -6)
        buttons[kind] = button
    end
    row:SetSize(INNER_W, 188 + 108 + 6 + 28)
    refreshers[#refreshers + 1] = ShowPick
end

local function ButtonPage()
    local card = NewCard("Position")
    Note(card, "While this window is open the button is on your screen, showing a sample when no upgrade is waiting. Drag it where you want it.")
    local reset = Brand.MakeButton(card, "Put it back where it started", 220, 28, function() Button:ResetPosition() end)
    Place(card, reset, 12)
end

local function SkippedPage()
    local Core = addonTable.Core
    local card = NewCard("Skipped items")
    Note(card, "Items you right-clicked on this character. They are not offered again until you bring them back.")

    local names = {}
    for _, link in pairs(XalsGearUpCharDB.skipped) do names[#names + 1] = link end
    table.sort(names)

    if #names == 0 then
        Note(card, "Nothing skipped.", 12)
        return
    end
    for i = 1, math.min(#names, MAX_SKIPPED_SHOWN) do
        Note(card, names[i], i == 1 and 12 or 4)
    end
    if #names > MAX_SKIPPED_SHOWN then
        Note(card, "and " .. (#names - MAX_SKIPPED_SHOWN) .. " more", 4)
    end
    local back = Brand.MakeButton(card, "Bring them all back", 200, 28, function()
        Core:ClearSkipped()
        SettingsPanel:Update()
    end)
    Place(card, back, 12)
end

local function MinimapPage()
    local MinimapButton = addonTable.MinimapButton
    local card = NewCard("Minimap button")
    local switch = Brand.MakeSwitch(card)
    Place(card, switch, 12)
    local label = Brand.FS(card, "Show the minimap button", Brand.BODY_FONT_PATH, LABEL_SIZE, "", 1, 1, 1)
    Color(label, Brand.TEXT_COLOR)
    label:SetPoint("LEFT", switch, "RIGHT", 8, 0)
    switch.OnToggle = function(self) MinimapButton:SetShown(self:GetChecked() and true or false) end
    refreshers[#refreshers + 1] = function() switch:SetChecked(MinimapButton:IsShown()) end
    Note(card, "Click it to open these options. Drag it to move it round the minimap.")
end

local SECTIONS = {
    { name = "Home", build = HomePage },
    { name = "Upgrades", build = UpgradesPage },
    { name = "Look", build = LookPage },
    { name = "Skin", build = SkinPage },
    { name = "Button", build = ButtonPage },
    { name = "Skipped", build = SkippedPage },
    { name = "Minimap", build = MinimapPage },
}

--------------------------------------------------------------------------------
-- The window
--------------------------------------------------------------------------------
-- A page is drawn on pageFrame, the scroll child of `scroll`. The scroll view is PADS wider
-- on every side than the cards, so a card's glow (12 px out) is never clipped.
local scroll, pageFrame
local PADS = 14

-- Never shorter than the sidebar plus the Discord link under it, however small the page.
local function MinHeight()
    return TAB_TOP + #SECTIONS * TAB_STEP + DISCORD_ROOM + Brand.StyleLayout().panelDrop
end

-- The thin scroll thumb beside the page; only there when the page is taller than the view.
local function UpdateBar()
    local bar = scroll and scroll.bar
    if not bar then return end
    local range = scroll.range or 0
    bar:SetShown(range > 0)
    if range <= 0 then return end
    local viewH = scroll:GetHeight()
    local trackH = math.max(1, viewH - PADS * 2)
    local thumbH = math.max(30, trackH * viewH / (viewH + range))
    bar.thumb:SetHeight(thumbH)
    bar.thumb:ClearAllPoints()
    bar.thumb:SetPoint("TOP", bar, "TOP", 0, -(scroll:GetVerticalScroll() / range) * (trackH - thumbH))
end

local function Fit()
    if not (window and content and scroll) then return end
    local total = 0
    for _, card in ipairs(cards) do
        local top, bottom = card:GetTop(), card.anchor and card.anchor:GetBottom()
        if top and bottom then card:SetHeight(math.max(40, top - bottom + PAD + 4)) end
        total = total + card:GetHeight() + GAP
    end
    local drop = Brand.StyleLayout().panelDrop
    local want = total + 96 + drop + 24
    -- a page taller than the screen scrolls
    local height = math.min(math.floor(UIParent:GetHeight() * 0.9), math.max(MinHeight(), want))
    window:SetHeight(height)
    local viewH = height - (TAB_TOP + drop - PADS) - 20
    scroll:SetHeight(viewH)
    pageFrame:SetHeight(total + PADS * 2)
    scroll.range = math.max(0, pageFrame:GetHeight() - viewH)
    if scroll:GetVerticalScroll() > scroll.range then scroll:SetVerticalScroll(scroll.range) end
    UpdateBar()
end

local function Show(name)
    active = name
    for key, tab in pairs(tabs) do tab:SetSelected(key == name) end
    if scroll then
        scroll:Hide()
        if scroll.bar then scroll.bar:Hide() end
    end
    local drop = Brand.StyleLayout().panelDrop
    scroll = CreateFrame("ScrollFrame", nil, window)
    scroll:SetPoint("TOPLEFT", window, "TOPLEFT", 20 + SIDEBAR_W + 34 - PADS, -(TAB_TOP + drop) + PADS)
    scroll:SetSize(CONTENT_W + PADS * 2, 100)
    pageFrame = CreateFrame("Frame", nil, scroll)
    pageFrame:SetSize(CONTENT_W + PADS * 2, 10)
    scroll:SetScrollChild(pageFrame)
    content = CreateFrame("Frame", nil, pageFrame)
    content:SetPoint("TOPLEFT", pageFrame, "TOPLEFT", PADS, -PADS)
    content:SetSize(CONTENT_W, 10)

    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local pos = math.max(0, math.min(self.range or 0, self:GetVerticalScroll() - delta * 60))
        self:SetVerticalScroll(pos)
        UpdateBar()
    end)
    local bar = CreateFrame("Frame", nil, window)
    bar:SetWidth(4)
    bar:SetPoint("TOPLEFT", scroll, "TOPRIGHT", -PADS + 6, -PADS)
    bar:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", -PADS + 6, PADS)
    local track = bar:CreateTexture(nil, "BACKGROUND")
    track:SetAllPoints()
    track:SetColorTexture(Brand.DIVIDER_COLOR[1], Brand.DIVIDER_COLOR[2], Brand.DIVIDER_COLOR[3], 0.5)
    bar.thumb = bar:CreateTexture(nil, "ARTWORK")
    bar.thumb:SetWidth(4)
    bar.thumb:SetColorTexture(Brand.HEADER_COLOR[1], Brand.HEADER_COLOR[2], Brand.HEADER_COLOR[3], 0.8)
    bar:Hide()
    scroll.bar = bar
    scroll.range = 0

    cards, refreshers = {}, {}
    for _, section in ipairs(SECTIONS) do
        if section.name == name then section.build() end
    end
    for _, refresh in ipairs(refreshers) do refresh() end
    -- twice: card heights are only known once the page has drawn
    C_Timer.After(0, function()
        Fit()
        C_Timer.After(0, Fit)
    end)
end

local function Build(name)
    local f = CreateFrame("Frame", name or WINDOW_NAME, UIParent)
    f:SetSize(WIN_W, MinHeight())
    f:SetFrameStrata("HIGH")
    f:SetToplevel(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        XalsGearUpDB.optionsPos = { point = point, relPoint = relPoint, x = x, y = y }
    end)
    f:SetClampedToScreen(true)

    local pos = XalsGearUpDB.optionsPos
    if pos and pos.point then
        f:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
    else
        f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 60, -110)
    end

    Brand.ApplyBackground(f)
    Brand.DrawBorder(f)

    Brand.Title(f, PANEL_NAME, 26, "TOP", f, "TOP", 0, -20)
    Brand.DrawHeaderDivider(f, 20, 62, WIN_W - 40)

    local close = Brand.MakeCloseButton(f, function() f:Hide() end)
    close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -Brand.SAFE_MARGIN, -Brand.SAFE_MARGIN)

    tabs = {}
    for i, section in ipairs(SECTIONS) do
        local tab = Brand.MakeButton(f, section.name, SIDEBAR_W, 28, function() Show(section.name) end)
        tab:SetPoint("TOPLEFT", f, "TOPLEFT", 20, -TAB_TOP - (i - 1) * TAB_STEP)
        tab:SetPlain(true)
        if tab.label then
            tab.label:ClearAllPoints()
            tab.label:SetPoint("LEFT", tab, "LEFT", Brand.StyleLayout().tabInset, 0)
        end
        tabs[section.name] = tab
    end

    local bar = Brand.VBar(f)
    bar:SetPoint("TOPLEFT", f, "TOPLEFT", 20 + SIDEBAR_W + 12, -88)
    bar:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 20 + SIDEBAR_W + 12, 20)

    local discord = Brand.MakeDiscordLogoLink(f, SIDEBAR_W - 16)
    discord:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 28, 22)

    -- the button is on screen while this window is, so it can be seen and moved
    f:SetScript("OnShow", function() Button:SetSampling(true) end)
    f:SetScript("OnHide", function() Button:SetSampling(false) end)

    f:Hide()
    return f
end

function SettingsPanel:Open()
    if not window then
        window = Build()
        if UISpecialFrames then table.insert(UISpecialFrames, WINDOW_NAME) end
    elseif window:IsShown() then
        window:Hide()
        return
    end
    window:Show()
    Show(active)
end

-- A widget keeps the colors and shape it was built with, so a new skin or style means a
-- fresh window, put back on the same page.
local rebuilds = 0
local function Rebuild()
    if window then
        window:Hide()
        window = nil
        scroll, pageFrame = nil, nil
    end
    rebuilds = rebuilds + 1
    local name = WINDOW_NAME .. rebuilds
    window = Build(name)
    if UISpecialFrames then table.insert(UISpecialFrames, name) end
    window:Show()
    Show(active)
end

function SettingsPanel:ApplySkinLive(key)
    XalsGearUpDB.skin = Brand.ApplySkin(key)
    Button:Rebuild()
    Rebuild()
end

function SettingsPanel:ApplyStyleLive(key)
    XalsGearUpDB.style = Brand.ApplyStyle(key)
    Button:Rebuild()
    Rebuild()
end

-- Opens the window on one page (never closes it).
function SettingsPanel:OpenTo(name)
    if not window then
        window = Build()
        if UISpecialFrames then table.insert(UISpecialFrames, WINDOW_NAME) end
    end
    window:Show()
    Show(name)
end

-- Redraws the open page after something it lists has changed.
function SettingsPanel:Update()
    if window and window:IsShown() then Show(active) end
end

-- The entry in the game's AddOns list opens the window rather than repeating it.
function SettingsPanel:Init()
    if not (Settings and Settings.RegisterCanvasLayoutCategory) then return end
    local panel = CreateFrame("Frame")
    panel.name = PANEL_NAME

    local title = Brand.FS(panel, PANEL_NAME, Brand.TITLE_FONT_PATH, 22, "", 1, 1, 1)
    Color(title, Brand.HEADER_COLOR)
    title:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, -16)

    local blurb = Brand.FS(panel, "A button that wears your bag upgrades in one click.",
        Brand.BODY_FONT_PATH, 13, "", 0.85, 0.85, 0.85)
    blurb:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -10)
    blurb:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
    blurb:SetJustifyH("LEFT")
    blurb:SetWordWrap(true)

    local open = Brand.MakeButton(panel, "Open Xal's Gear Up options", 260, 28, function() SettingsPanel:Open() end)
    open:SetPoint("TOPLEFT", blurb, "BOTTOMLEFT", 0, -20)

    local category = Settings.RegisterCanvasLayoutCategory(panel, PANEL_NAME)
    category.ID = PANEL_NAME
    Settings.RegisterAddOnCategory(category)
    self.category = category
end

SLASH_XALSGEARUP1 = "/gearup"
SlashCmdList.XALSGEARUP = function() SettingsPanel:Open() end
