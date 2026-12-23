-- Looks.lua
-- Xal's Gear Up - the three looks of the button: Square, Name card and Medallion.
-- One builder draws both the live button and the pictures on the settings page, so a
-- picture is exactly what the button will be.
local addonName, addonTable = ...
local Looks = addonTable.Looks
local Brand = addonTable.BrandStyle

local PATH = "Interface\\AddOns\\" .. addonName .. "\\Textures\\"
local ROUND_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local GREEN, PALE, GREY = { 0.33, 1, 0.33 }, { 0.85, 0.85, 0.85 }, { 0.42, 0.42, 0.42 }
local SHADE = 0.55 -- how dark the art goes in combat

Looks.ORDER = { "square", "card", "medallion" }
Looks.NAMES = { square = "Square", card = "Name card", medallion = "Medallion" }
Looks.SIZE = {
    square = { 96, 122 },
    card = { 286, 90 },
    medallion = { 110, 134 },
}

-- A texture that greys out with the rest of its look.
local function Art(look, file, layer, sub, w, h, x, y)
    local tex = look:CreateTexture(nil, layer, nil, sub)
    if file then tex:SetTexture(PATH .. file) end
    tex:SetSize(w, h)
    tex:SetPoint("TOPLEFT", look, "TOPLEFT", x, -y)
    look.art[#look.art + 1] = tex
    return tex
end

local function Icon(look, size, x, y, round)
    local icon = Art(look, nil, "ARTWORK", 0, size, size, x, y)
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    if round then
        local mask = look:CreateMaskTexture()
        mask:SetTexture(ROUND_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(icon)
        icon:AddMaskTexture(mask)
    end
    look.icon = icon
end

-- Four 2-wide lines round the icon, colored by the item's quality.
local function SquareEdge(look, size, x, y)
    look.edge = {}
    for _, r in ipairs({ { x, y, size, 2 }, { x, y + size - 2, size, 2 }, { x, y, 2, size }, { x + size - 2, y, 2, size } }) do
        local tex = look:CreateTexture(nil, "ARTWORK", nil, 2)
        tex:SetSize(r[3], r[4])
        tex:SetPoint("TOPLEFT", look, "TOPLEFT", r[1], -r[2])
        look.edge[#look.edge + 1] = tex
    end
end

local function Text(look, path, size, flags)
    local fs = look:CreateFontString(nil, "OVERLAY")
    fs:SetFont(path, size, flags or "")
    fs:SetWordWrap(false)
    return fs
end

local function Under(look, path, size, y)
    local fs = Text(look, path, size, "OUTLINE")
    fs:SetPoint("CENTER", look, "TOP", 0, -y)
    return fs
end

local build = {}

-- Everything that is not the item's own picture is drawn from the skin's colors and the
-- style's pieces (Brand.Rim, Brand.MakeButton), so a skin or style change reaches the
-- button too.
local function Blend(a, b, t)
    return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t }
end

-- A solid rectangle with the style's frame round it (the glow in Glow, Stone and Scroll).
local function Box(look, x, y, w, h, color)
    local fill = look:CreateTexture(nil, "BACKGROUND")
    fill:SetColorTexture(color[1], color[2], color[3], 1)
    fill:SetSize(w, h)
    fill:SetPoint("TOPLEFT", look, "TOPLEFT", x, -y)
    Brand.Rim(look, "tile", fill, 3, 14)
    return fill
end

-- A round solid, cut with the game's round mask.
local function Disk(look, size, x, y, color)
    local tex = look:CreateTexture(nil, "BACKGROUND")
    tex:SetColorTexture(color[1], color[2], color[3], 1)
    tex:SetSize(size, size)
    tex:SetPoint("TOPLEFT", look, "TOPLEFT", x, -y)
    local mask = look:CreateMaskTexture()
    mask:SetTexture(ROUND_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(tex)
    tex:AddMaskTexture(mask)
    return tex
end

function build.square(look)
    Box(look, 12, 8, 72, 72, Brand.WINDOW_BG)
    Icon(look, 58, 19, 15)
    SquareEdge(look, 58, 19, 15)
    Art(look, "Arrow", "OVERLAY", 0, 28, 28, 64, 0)
    look.gain = Under(look, Brand.BODY_SEMIBOLD_FONT_PATH, 15, 95)
    look.slot = Under(look, Brand.BODY_FONT_PATH, 12, 113)
end

function build.medallion(look)
    Disk(look, 92, 9, 6, Blend(Brand.HEADER_COLOR, Brand.WINDOW_BG, 0.35))
    Disk(look, 74, 18, 15, Brand.WINDOW_BG)
    Icon(look, 70, 20, 17, true)
    look.ring = Art(look, "RoundEdge", "ARTWORK", 2, 72, 72, 19, 16)
    Art(look, "Arrow", "OVERLAY", 0, 30, 30, 75, 4)
    look.gain = Under(look, Brand.BODY_SEMIBOLD_FONT_PATH, 15, 111)
    look.slot = Under(look, Brand.BODY_FONT_PATH, 12, 128)
end

function build.card(look)
    Box(look, 0, 0, 286, 90, Brand.PANEL_COLOR)
    Icon(look, 52, 15, 19)
    SquareEdge(look, 52, 15, 19)

    look.name = Text(look, Brand.BODY_SEMIBOLD_FONT_PATH, 13)
    look.name:SetPoint("LEFT", look, "TOPLEFT", 79, -21)
    look.name:SetWidth(194)
    look.name:SetJustifyH("LEFT")

    look.line = Text(look, Brand.BODY_FONT_PATH, 12)
    look.line:SetPoint("LEFT", look, "TOPLEFT", 79, -39)
    look.line:SetWidth(194)
    look.line:SetJustifyH("LEFT")

    -- the Equip pill is the family button; the whole look is the click target
    local pill = Brand.MakeButton(look, "Equip", 70, 24)
    pill:SetPoint("CENTER", look, "TOPLEFT", 114, -63)
    pill:EnableMouse(false)
    look.pill = pill
end

local function Paint(fs, c)
    fs:SetTextColor(c[1], c[2], c[3], 1)
end

local function QualityColor(quality)
    if quality and C_Item and C_Item.GetItemQualityColor then
        local r, g, b = C_Item.GetItemQualityColor(quality)
        if r then return { r, g, b } end
    end
    return PALE
end

-- item: { icon, name, quality, gain, slotName }
local function Fill(look, item)
    look.item = item
    look.icon:SetTexture(item.icon)
    look:Draw()
end

-- dimmed: the in-combat face.
local function Draw(look)
    local item, dim = look.item, look.dimmed
    for _, tex in ipairs(look.art) do
        tex:SetDesaturated(dim)
        local v = dim and SHADE or 1
        tex:SetVertexColor(v, v, v, 1)
    end
    -- the frame and pill are made of the skin's colors, so the combat face fades them
    look:SetAlpha(dim and 0.6 or 1)
    if not item then return end

    local quality = dim and GREY or QualityColor(item.quality)
    for _, tex in ipairs(look.edge or {}) do
        tex:SetColorTexture(quality[1], quality[2], quality[3], 1)
    end
    if look.ring then look.ring:SetVertexColor(quality[1], quality[2], quality[3], 1) end

    -- the green of "an upgrade" needs to be darker on a light skin to be read
    local gain = Brand.IS_LIGHT and { 0.1, 0.45, 0.1 } or GREEN
    if look.kind == "card" then
        look.name:SetText(item.name)
        Paint(look.name, quality)
        look.line:SetText(dim and "After combat" or (item.gain .. " \194\183 " .. item.slotName))
        Paint(look.line, dim and GREY or gain)
    else
        look.gain:SetText(item.gain)
        look.slot:SetText(item.slotName)
        Paint(look.gain, GREEN)
        Paint(look.slot, PALE)
        look.gain:SetShown(not dim)
        look.slot:SetShown(not dim)
    end
end

local function SetDimmed(look, dim)
    look.dimmed = dim and true or false
    look:Draw()
end

function Looks.Create(kind, parent)
    local look = CreateFrame("Frame", nil, parent)
    look:SetSize(Looks.SIZE[kind][1], Looks.SIZE[kind][2])
    look.kind = kind
    look.art = {}
    look.dimmed = false
    look.Fill, look.Draw, look.SetDimmed = Fill, Draw, SetDimmed
    build[kind](look)
    return look
end

-- What the settings page and the "drag me" button show when nothing real is waiting.
Looks.SAMPLE = {
    icon = "Interface\\Icons\\INV_Chest_Chain",
    name = "Sample Chain Vest",
    quality = 3,
    gain = "+8.2%",
    slotName = "Chest",
}
