-- WhatsNew.lua
-- Xal's Gear Up
--
-- Shows a "what's new" splash automatically the FIRST time a player logs in
-- after the addon has been updated to a new version - never during normal,
-- unchanged play. Compares the addon's real installed version (read from the
-- .toc at runtime) against the last version this player actually saw, and
-- only pops up when they differ.
--
-- CHANGELOG.md gets written by hand before every release, in Dev; at that
-- same moment update WHATS_NEW below (the "date" field and the intro/sections
-- content) to match. The version NUMBER shown on the splash does NOT need
-- updating here - it's read live from the installed .toc version.
local addonName, addonTable = ...
addonTable.WhatsNew = {}
local W = addonTable.WhatsNew
local Brand = addonTable.BrandStyle

-- ── Update this block every release to match CHANGELOG.md ──────
-- (no "version" field here on purpose - see note above)
W.WHATS_NEW = {
    date = "December 23, 2026",
    intro = "A little button that wears your bag upgrades for you.",
    sections = {
        { heading = "New", items = {
            "Zone alert button: a small icon with a count that shows only while there is an upgrade in your bags. Drag it anywhere, hover to see them all.",
            "Equip pill: pops out beside the button, on the left or the right, and wears the best upgrade with one click.",
            "Forever Gear or Pawn: pick who decides what is an upgrade, and with Pawn pick the spec to follow.",
            "Bind-on-equip guard: items that lock to you when worn are held back unless you turn them on.",
            "Pop-up look: prefer a bigger button, pick Square, Name card or Medallion.",
            "Skins and styles: Glow, Stone and Scroll, with 12 skins.",
        } },
    },
}

-- ── Version check ────────────────────────────────────────────
local function GetInstalledVersion()
    local v
    if C_AddOns and C_AddOns.GetAddOnMetadata then
        v = C_AddOns.GetAddOnMetadata(addonName, "Version")
    elseif _G.GetAddOnMetadata then
        v = _G.GetAddOnMetadata(addonName, "Version")
    end
    -- The .toc's "@project-version@" token only gets replaced by the packager
    -- on a real tagged release. Testing from local files leaves it literal.
    if v == "@project-version@" then
        return "dev"
    end
    return v
end

local FW = 460
local MAX_FH = 560 -- clamp so an unusually long release note can't run off-screen

local function BuildFrame(installedVersion)
    local f = CreateFrame("Frame", "XalsGearUpWhatsNewFrame", UIParent)
    f:SetSize(FW, 360) -- placeholder height; set for real below once content is laid out
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        if type(XalsGearUpDB) == "table" then
            local point, _, relPoint, x, y = self:GetPoint()
            XalsGearUpDB.whatsNewPos = { point = point, relPoint = relPoint, x = x, y = y }
        end
    end)
    f:SetClampedToScreen(true)

    local pos = type(XalsGearUpDB) == "table" and XalsGearUpDB.whatsNewPos or nil
    if pos and pos.point then
        f:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
    else
        -- an offset no other Xal's add-on window uses
        f:SetPoint("CENTER", UIParent, "CENTER", -300, -60)
    end

    Brand.ApplyBackground(f)
    Brand.DrawBorder(f, 1)

    local data = W.WHATS_NEW
    Brand.Title(f, "What's New", 26, "TOP", f, "TOP", 0, -24)

    local discord = Brand.MakeDiscordLogoLink(f, 84)
    discord:SetPoint("TOPRIGHT", f, "TOPRIGHT", -Brand.SAFE_MARGIN, -Brand.SAFE_MARGIN)

    local verLine = Brand.FS(f, "Version " .. installedVersion .. (data.date and ("  ·  " .. data.date) or ""),
        Brand.BODY_FONT_PATH, 12, "", Brand.BODY_COLOR[1], Brand.BODY_COLOR[2], Brand.BODY_COLOR[3])
    verLine:SetPoint("TOP", f, "TOP", 0, -58)
    verLine:SetJustifyH("CENTER")

    Brand.DrawHeaderDivider(f, 30, 78, FW - 60)

    -- Each element anchors to the PREVIOUS element's real BOTTOMLEFT, so the
    -- game's own layout places every line under the true wrapped height.
    local function WrappedFS(text, width, size, r, g, b)
        local fs = Brand.FS(f, "", Brand.BODY_FONT_PATH, size, "", r, g, b)
        fs:SetWidth(width)
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(true)
        fs:SetText(text)
        return fs
    end

    local prev, prevIndent = nil, 30
    local function place(elem, indent, gap)
        if prev then
            elem:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", indent - prevIndent, -gap)
        else
            elem:SetPoint("TOPLEFT", f, "TOPLEFT", indent, -92 - Brand.StyleLayout().bodyDrop)
        end
        prev, prevIndent = elem, indent
    end

    if data.intro and data.intro ~= "" then
        place(WrappedFS(data.intro, FW - 60, 12, Brand.BODY_COLOR[1], Brand.BODY_COLOR[2], Brand.BODY_COLOR[3]), 30, 0)
    end

    for _, section in ipairs(data.sections or {}) do
        local head = Brand.FS(f, section.heading, Brand.BODY_FONT_PATH, 13, "OUTLINE",
            Brand.HEADER_COLOR[1], Brand.HEADER_COLOR[2], Brand.HEADER_COLOR[3])
        place(head, 30, 16)

        for _, item in ipairs(section.items or {}) do
            place(WrappedFS("-  " .. item, FW - 76, 12, Brand.BODY_COLOR[1], Brand.BODY_COLOR[2], Brand.BODY_COLOR[3]), 36, 8)
        end
    end

    local closeBtn = Brand.MakeCloseButton(f, function() f:Hide() end)
    closeBtn:SetPoint("BOTTOM", f, "BOTTOM", 0, 18)

    -- Relative anchors only resolve after the first draw - measure one frame
    -- after Show() and size the frame from the last element's TRUE bottom.
    local function FitHeight()
        local top = f:GetTop()
        local lastBottom = prev and prev:GetBottom()
        if top and lastBottom then
            f:SetHeight(math.min(math.max((top - lastBottom) + 64, 180), MAX_FH))
        end
    end
    f:SetScript("OnShow", function()
        C_Timer.After(0, FitHeight)
    end)

    return f
end

-- Called after login - shows the splash only when the version has genuinely
-- changed since this player last saw it.
function W:CheckAndShow()
    local installed = GetInstalledVersion()
    if not installed then return end

    local db = _G["XalsGearUpDB"]
    if not db then return end

    if db.lastSeenVersion ~= installed then
        db.lastSeenVersion = installed
        -- pcall so a bad edit to WHATS_NEW can never break the rest of login.
        local ok, frame = pcall(BuildFrame, installed)
        if ok and frame then frame:Show() end
    end
end
