local _, ns = ...
local Visuals = {}
ns.Visuals = Visuals
-- Shared by live frames and preview; no separate mockup geometry.
ns.Layout = {width=270, height=128, pitch=138, portrait=82, portraitInner=74,
    portraitX=184, healSize=36, healGap=2, healInset=4, auraSize=16, auraPitch=17, auraX=44,
    debuffY=-76, buffY=-96, barX=5, barWidth=174,
    infoY=-15, locationY=-116, historyHeight=12}
local L = ns.Layout
local MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
local PORTRAIT_ART = "Interface\\CharacterFrame\\UI-Player-Portrait"
local SQUARE_RIM = "Interface\\AddOns\\WowfPartyFrames\\Media\\portrait-square-rim.tga"
local ROLE_ATLASES = {TANK="roleicon-tiny-tank", HEALER="roleicon-tiny-healer", DAMAGER="roleicon-tiny-dps"}

function Visuals:PaintIdentityIcons(card, roleToken, markerIndex)
    local role = not ns.IsSecret(roleToken) and type(roleToken) == "string" and ROLE_ATLASES[roleToken]
    -- Sprite-cell selection is done by the client, including for secret
    -- indices. No addon arithmetic or table lookup inspects the marker.
    local marker = type(markerIndex) == "number"
    if marker and not ns.IsSecret(markerIndex) then
        marker = markerIndex >= 1 and markerIndex <= 8 and markerIndex == math.floor(markerIndex)
    end
    card.roleIcon:Hide()
    card.markerIcon:Hide()
    if role then card.roleIcon:SetAtlas(role); card.roleIcon:Show() end
    if marker then
        local ok = pcall(card.markerIcon.SetSpriteSheetCell, card.markerIcon, markerIndex, 4, 4)
        marker = ok
        card.markerIcon:SetShown(ok)
    end
    local count = (role and 1 or 0) + (marker and 1 or 0)
    local maximum = L.barWidth - count * 14
    card.memberInfo:SetWidth(maximum)
    local width = card.memberInfo.GetStringWidth and card.memberInfo:GetStringWidth()
    if ns.IsSecret(width) or type(width) ~= "number" or width < 0 or width ~= width then width = maximum end
    local x = L.barX + math.min(width, maximum) + 2
    if role then
        card.roleIcon:ClearAllPoints()
        card.roleIcon:SetPoint("TOPLEFT", card, "TOPLEFT", x, L.infoY + 1)
        x = x + 14
    end
    if marker then
        card.markerIcon:ClearAllPoints()
        card.markerIcon:SetPoint("TOPLEFT", card, "TOPLEFT", x, L.infoY + 1)
    end
end

local function text(parent, x, y, width, size, alignment)
    local font = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    font:SetFont(FONT, size or 10, "OUTLINE")
    font:SetPoint("TOPLEFT", x, y)
    if width then font:SetWidth(width) end
    font:SetJustifyH(alignment or "LEFT")
    font:SetWordWrap(false)
    font:SetShadowColor(0, 0, 0, 0.9)
    font:SetShadowOffset(1, -1)
    return font
end

local function circleMask(parent, texture, size, relative)
    local mask = parent:CreateMaskTexture()
    mask:SetTexture(MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetSize(size, size)
    mask:SetPoint("CENTER", relative or texture, "CENTER")
    texture:AddMaskTexture(mask)
    return mask
end

local function portraitRim(parent, size, layer)
    local rim = parent:CreateTexture(nil, layer)
    rim:SetTexture(PORTRAIT_ART)
    -- Circular rim, excluding the bars: pixels (4,2)-(72,70) of 256x128.
    rim:SetTexCoord(72/256, 4/256, 2/128, 70/128)
    rim:SetSize(size, size)
    rim:SetPoint("CENTER")
    rim.roundMask = circleMask(parent, rim, size)
    rim.maskAttached = true
    return rim
end

local function statusBar(parent, y, height, r, g, b)
    local bar = CreateFrame("StatusBar", nil, parent)
    bar:SetPoint("TOPLEFT", L.barX, y)
    bar:SetSize(L.barWidth, height)
    bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    bar:SetStatusBarColor(r, g, b)
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(0)
    local background = bar:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints()
    background:SetColorTexture(0.018, 0.021, 0.025, 0.94)
    return bar
end

local function barTrim(card)
    local trim = CreateFrame("Frame", nil, card)
    card.barTrim = trim
    trim:SetPoint("TOPLEFT", 0, -27 - L.historyHeight)
    trim:SetSize(L.barWidth + 10, 33)
    trim:SetFrameLevel(card.health:GetFrameLevel() + 2)
    trim:EnableMouse(false)
    -- The native player sheet has the same silver trim at higher resolution
    -- than the tiny party sheet. Use its health/power rows, omitting the name
    -- box. Mirror the caps and stretch only the straight center section.
    for _, slice in ipairs({{193,185,0,10}, {185,73,10,L.barWidth-7}, {73,67,L.barWidth+3,7}}) do
        local art = trim:CreateTexture(nil, "ARTWORK")
        art:SetTexture(PORTRAIT_ART)
        art:SetTexCoord(slice[1]/256, slice[2]/256, 33/128, 60/128)
        art:SetSize(slice[4], 33)
        art:SetPoint("TOPLEFT", slice[3], 0)
    end
    card.health.text = text(trim, 5, -4, L.barWidth, 11, "CENTER")
    card.power.text = text(trim, 5, -18, L.barWidth, 10, "CENTER")
end

function Visuals:DecorateSpellButton(button, size)
    button:SetSize(size, size)
    button.border = button:CreateTexture(nil, "BACKGROUND")
    button.border:SetAllPoints()
    button.border:SetColorTexture(0.42, 0.34, 0.19, 1)
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetPoint("TOPLEFT", 1, -1)
    button.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    button.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    if button.kind == "heals" and button.card then
        button.portraitMask = circleMask(button, button.icon, L.portraitInner, button.card.portraitArea)
        button.maskAttached = true
    else
        button.rim = button:CreateTexture(nil, "OVERLAY")
        button.rim:SetTexture("Interface\\Buttons\\UI-Quickslot2")
        button.rim:SetSize(size * 1.65, size * 1.65)
        button.rim:SetPoint("CENTER")
        button.glow = button:CreateTexture(nil, "OVERLAY")
        button.glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
        button.glow:SetBlendMode("ADD")
        button.glow:SetVertexColor(1, 0.73, 0.15)
        button.glow:SetSize(size * 1.8, size * 1.8)
        button.glow:SetPoint("CENTER")
        button.glow:SetAlpha(0)
    end
    button.cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
    button.cooldown:SetAllPoints(button.icon)
    button.cooldown:SetDrawEdge(false)
    button.cooldown:SetDrawBling(false)
    button.cooldown:SetHideCountdownNumbers(true)
    button.cooldown:EnableMouse(false)
    if button.kind == "heals" then button.cooldown:Hide() end
    local overlay = CreateFrame("Frame", nil, button)
    overlay:SetAllPoints()
    overlay:SetFrameLevel(button.cooldown:GetFrameLevel() + 2)
    overlay:EnableMouse(false)
    button.count = text(overlay, 0, 0, size, 8, "RIGHT")
    button.timer = text(overlay, -2, -(size - 7), size + 4, 7, "CENTER")
    button.rank = text(overlay, 0, -(size - 8), size, 8, "CENTER")
    return button
end

function Visuals:DecorateUnit(card)
    card:SetSize(L.width, L.height)
    card.health = statusBar(card, -32 - L.historyHeight, 12, 0.10, 0.75, 0.12)
    card.power = statusBar(card, -46 - L.historyHeight, 10, 0.12, 0.28, 0.88)
    barTrim(card)
    local area = CreateFrame("Frame", nil, card)
    card.portraitArea = area
    area:SetSize(L.portrait, L.portrait)
    area:SetPoint("TOPLEFT", L.portraitX, -1)
    area:SetFrameLevel(card.health:GetFrameLevel() + 4)
    area:EnableMouse(false)
    card.targetRing = portraitRim(area, L.portrait + 3, "BACKGROUND")
    card.targetRing:SetVertexColor(1, 0.8, 0.2)
    card.targetRing:SetBlendMode("ADD")
    card.targetRing:SetAlpha(0)
    card.portrait = area:CreateTexture(nil, "ARTWORK")
    card.portrait:SetSize(L.portraitInner, L.portraitInner)
    card.portrait:SetPoint("CENTER")
    card.portraitMask = circleMask(area, card.portrait, L.portraitInner)
    card.portraitMaskAttached = true
    card.portraitRim = portraitRim(area, L.portrait, "OVERLAY")
    card.name = text(card, L.barX, 0, L.barWidth - 40, 12)
    card.roleIcon = card:CreateTexture(nil, "OVERLAY")
    card.roleIcon:SetSize(12, 12)
    card.roleIcon:Hide()
    card.markerIcon = card:CreateTexture(nil, "OVERLAY")
    card.markerIcon:SetSize(12, 12)
    card.markerIcon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
    card.markerIcon:Hide()
    card.status = text(card, L.barX + L.barWidth - 36, -2, 36, 9, "RIGHT")
    card.status:SetTextColor(0.82, 0.8, 0.72)
    card.memberInfo = text(card, L.barX, L.infoY, L.barWidth, 9)
    card.memberInfo:SetTextColor(0.78, 0.78, 0.74)
    card.presetLabel = text(card, L.portraitX, -87, L.portrait, 9, "CENTER")
    card.presetLabel:SetTextColor(0.88, 0.78, 0.53)
    card.location = text(card, L.barX, L.locationY, L.barWidth, 8)
    card.location:SetTextColor(0.7, 0.77, 0.85)
    card.debuffLabel = text(card, L.barX, L.debuffY - 4, 35, 8, "RIGHT")
    card.debuffLabel:SetText("Debuffs")
    card.debuffLabel:SetTextColor(0.9, 0.8, 0.72)
    card.buffLabel = text(card, L.barX, L.buffY - 4, 35, 8, "RIGHT")
    card.buffLabel:SetText("Buffs")
    card.buffLabel:SetTextColor(0.9, 0.86, 0.7)
    card.debuffs = {}
    for index = 1, 8 do
        local button = CreateFrame("Button", nil, card)
        self:DecorateSpellButton(button, L.auraSize)
        button:SetPoint("TOPLEFT", L.auraX + (index - 1) * L.auraPitch, L.debuffY)
        button.rim:SetTexture("Interface\\Buttons\\UI-Debuff-Overlays")
        button.rim:SetTexCoord(0.296875, 0.5703125, 0, 0.515625)
        button.rim:SetSize(L.auraSize + 3, L.auraSize + 3)
        button.rim:SetVertexColor(0.8, 0.2, 0.15)
        card.debuffs[index] = button
    end
    local guides = CreateFrame("Frame", nil, area)
    guides:SetAllPoints()
    guides:SetFrameLevel(area:GetFrameLevel() + 10)
    guides:EnableMouse(false)
    card.portraitDividers = {}
    for index = 1, 2 do
        local divider = guides:CreateTexture(nil, "OVERLAY")
        divider:SetColorTexture(0.78, 0.64, 0.36, 0.95)
        divider:SetPoint("CENTER")
        divider:SetSize(index == 1 and 1 or L.portraitInner, index == 1 and L.portraitInner or 1)
        divider:SetAlpha(0)
        card.portraitDividers[index] = divider
    end
    return card
end

function Visuals:ApplyControlStyle(card)
    local round = ns.db and ns.db.controlStyle == "quadrants"
    card.controlStyle = round and "quadrants" or "buttons"
    if ns.PartyStatus then ns.PartyStatus:ApplyControlStyle(card) end
    if ns.AuraDetails then ns.AuraDetails:ApplyControlStyle(card) end
    if round and not card.portraitMaskAttached then
        card.portrait:AddMaskTexture(card.portraitMask)
        card.portraitMaskAttached=true
    elseif not round and card.portraitMaskAttached then
        card.portrait:RemoveMaskTexture(card.portraitMask)
        card.portraitMaskAttached=false
    end
    for _,rim in ipairs({card.portraitRim,card.targetRing}) do
        if round then
            rim:SetTexture(PORTRAIT_ART)
            rim:SetTexCoord(72/256,4/256,2/128,70/128)
            if not rim.maskAttached then rim:AddMaskTexture(rim.roundMask);rim.maskAttached=true end
        else
            rim:SetTexture(SQUARE_RIM);rim:SetTexCoord(0,1,0,1)
            if rim.maskAttached then rim:RemoveMaskTexture(rim.roundMask);rim.maskAttached=false end
        end
    end
    for index, button in ipairs(card.heals or {}) do
        if round and not button.maskAttached then
            button.icon:AddMaskTexture(button.portraitMask)
            button.maskAttached = true
        elseif not round and button.maskAttached then
            button.icon:RemoveMaskTexture(button.portraitMask)
            button.maskAttached = false
        end
        button.rank:ClearAllPoints()
        button.rank:SetPoint("TOPLEFT", 0, round and index > 2 and -1 or -(L.healSize - 10))
        button.rank:SetFont(FONT, 10, "OUTLINE")
    end
    self:SetPortraitHover(card, false)
end

function Visuals:SetPortraitHover(card, show)
    local round = card.controlStyle == "quadrants"
    local alpha = show and 1 or 0
    card.portrait:SetAlpha(show and not round and 0 or 1)
    card.portraitRim:SetAlpha(1)
    for _, button in ipairs(card.heals or {}) do
        button.icon:SetAlpha(alpha)
        button.rank:SetAlpha(alpha)
        button.border:SetAlpha(show and not round and 1 or 0)
    end
    for _, divider in ipairs(card.portraitDividers or {}) do divider:SetAlpha(round and alpha or 0) end
    if ns.HealAuraDisplay then
        ns.HealAuraDisplay:SetVisible(card, card.heals and card.heals[1] and card.heals[1].activeLayer, show)
    end
end
