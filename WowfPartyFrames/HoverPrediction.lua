local _, ns = ...
local Hover = {}
ns.HoverPrediction = Hover

local TOP_GAP, CAP_WIDTH = 5, 2
local cards = setmetatable({}, {__mode="k"})
local styles = {
    -- The native trim covers the bottom five units of the underlying status
    -- bar. Inset into its visible interior, leaving the metal untouched.
    healthbar = {label="Inside health bar", height=4, point="BOTTOMLEFT", fillPoint="BOTTOMRIGHT", gap=5},
    strip = {label="High-contrast strip", height=4, point="TOPLEFT", fillPoint="TOPRIGHT", gap=TOP_GAP},
    replace = {label="Replace history on hover", height=12, point="TOPLEFT", fillPoint="TOPRIGHT", gap=TOP_GAP},
}
local function secret(value)
    return issecretvalue and issecretvalue(value) or false
end

local function amount(value)
    if secret(value) or type(value) ~= "number" then return 0 end
    if value ~= value or value == math.huge or value < 0 then return 0 end
    return value
end

function Hover:GetStyle()
    local style = ns.db and ns.db.hoverPreviewStyle
    if not secret(style) and type(style) == "string" and styles[style] then return style end
    return "healthbar"
end

function Hover:GetStyleLabel()
    return styles[self:GetStyle()].label
end

local function makeBar(state, r, g, b)
    local bar = CreateFrame("StatusBar", nil, state.holder)
    state.bars[#state.bars + 1] = bar
    bar:EnableMouse(false)
    bar:SetFrameLevel(state.level)
    bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    bar:SetStatusBarColor(r, g, b, 1)
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(0)
    return bar
end

local function configure(card, style)
    local state, layout = card.hoverPrediction, styles[style]
    local height = style == "replace" and (ns.Layout.historyHeight or layout.height) or layout.height
    state.style, state.height = style, height
    local holder, health = state.holder, card.health
    holder:ClearAllPoints()
    holder:SetSize(ns.Layout.barWidth, height)
    holder:SetPoint("BOTTOMLEFT", health, layout.point, 0, layout.gap)
    for _, bar in ipairs(state.bars) do
        bar:ClearAllPoints()
        bar:SetSize(ns.Layout.barWidth, height)
    end
    -- Both direct healing and shields begin at the native current-HP endpoint.
    -- The renderer handles protected fill geometry; Lua never reads it back.
    state.direct:SetPoint("BOTTOMLEFT", health:GetStatusBarTexture(), layout.fillPoint, 0, layout.gap)
    state.hot:SetPoint("BOTTOMLEFT", state.direct:GetStatusBarTexture(), "BOTTOMRIGHT", 0, 0)
    state.absorb:SetPoint("BOTTOMLEFT", health:GetStatusBarTexture(), layout.fillPoint, 0, layout.gap)
    for _, gap in ipairs(state.hotGaps) do gap:SetHeight(height) end
    state.overflowCap:SetHeight(height)
    -- In-bar artwork also sits beneath a side cap. Move both clipping bounds
    -- and the indicator inward equally, preserving the same overflow test.
    local capInset = style == "healthbar" and 3 or 0
    state.overflowClip:ClearAllPoints()
    state.overflowClip:SetPoint("TOPLEFT", state.absorb:GetStatusBarTexture(), "TOPLEFT", -CAP_WIDTH-capInset, 0)
    state.overflowClip:SetPoint("BOTTOMRIGHT", state.absorb:GetStatusBarTexture(), "BOTTOMRIGHT", -CAP_WIDTH-capInset, 0)
    state.overflowCap:ClearAllPoints()
    state.overflowCap:SetPoint("TOPRIGHT", holder, "TOPRIGHT", -capInset, 0)
    -- Keep the original numbers and metal trim above all preview decorations.
    if card.barTrim then card.barTrim:SetFrameLevel(state.level + 3) end
end

function Hover:SetStyle(style)
    if secret(style) or type(style) ~= "string" or not styles[style] then
        return false, "Choose a valid healing preview style."
    end
    if InCombatLockdown and InCombatLockdown() then
        return false, "Change the healing preview style after combat."
    end
    ns.db = ns.db or {}
    ns.db.hoverPreviewStyle = style
    for card in pairs(cards) do
        self:Clear(card)
        if card.hoverPrediction.supported then configure(card, style) end
    end
    return true
end

function Hover:Clear(card)
    local state = card and card.hoverPrediction
    if not state then return end
    state.button, state.unit, state.estimate = nil, nil, nil
    if state.holder then state.holder:SetAlpha(0) end
    if state.overflowCap then state.overflowCap:SetAlpha(0) end
    for _, bar in ipairs(state.bars) do bar:SetValue(0) end
end

function Hover:Create(card)
    if card.hoverPrediction then return card.hoverPrediction.supported end
    -- Do not cache a failure here: a later out-of-combat setup may retry.
    if InCombatLockdown and InCombatLockdown() then return false end
    local state = {bars={}, hotGaps={}, supported=false}
    card.hoverPrediction = state
    cards[card] = true
    local ok = pcall(function()
        local health = card.health
        state.level = health:GetFrameLevel() + 3
        local holder = CreateFrame("Frame", nil, health)
        state.holder = holder
        holder:EnableMouse(false)
        holder:SetFrameLevel(state.level)
        holder:SetClipsChildren(true)
        holder:SetAlpha(0)
        -- The opaque planning band covers history only in the selected modes;
        -- history keeps collecting underneath it and needs no restoration.
        local backing = holder:CreateTexture(nil, "BACKGROUND")
        backing:SetAllPoints(holder)
        backing:SetColorTexture(0.018, 0.025, 0.045, 1)
        state.backing = backing
        -- Native fill anchors track protected current health. No geometry is
        -- read back, and no target health arithmetic occurs in addon code.
        state.direct = makeBar(state, 0.40, 0.91, 1)
        state.hot = makeBar(state, 0.25, 0.76, 0.90)
        state.absorb = makeBar(state, 0.82, 0.68, 1)

        -- Fixed public spacing, clipped by the native HoT fill. The gaps do
        -- not require inspecting or calculating that fill's protected width.
        local hotClip = CreateFrame("Frame", nil, state.hot)
        state.hotClip = hotClip
        hotClip:EnableMouse(false)
        hotClip:SetAllPoints(state.hot:GetStatusBarTexture())
        hotClip:SetFrameLevel(state.level + 1)
        hotClip:SetClipsChildren(true)
        for x = 4, ns.Layout.barWidth, 6 do
            local gap = CreateFrame("Frame", nil, hotClip)
            gap:EnableMouse(false)
            gap:SetWidth(2)
            gap:SetPoint("BOTTOMLEFT", state.hot, "BOTTOMLEFT", x, 0)
            local texture = gap:CreateTexture(nil, "OVERLAY")
            texture:SetAllPoints(gap)
            texture:SetColorTexture(0.018, 0.025, 0.045, 1)
            state.hotGaps[#state.hotGaps + 1] = gap
        end
        local pattern = state.absorb:CreateTexture(nil, "OVERLAY")
        pattern:SetTexture("Interface\\RaidFrame\\Shield-Overlay", "REPEAT", "REPEAT")
        pattern:SetAllPoints(state.absorb:GetStatusBarTexture())
        if pattern.SetHorizTile then pattern:SetHorizTile(true) end
        if pattern.SetVertTile then pattern:SetVertTile(true) end
        state.absorbPattern = pattern

        -- A fixed two-pixel shift exposes an inside-edge cap only when the
        -- shield fill extends beyond maximum HP, including at full health.
        -- No comparison, division, or geometry query of protected HP is used.
        local overflowClip = CreateFrame("Frame", nil, holder)
        state.overflowClip = overflowClip
        overflowClip:EnableMouse(false)
        overflowClip:SetFrameLevel(state.level + 1)
        overflowClip:SetClipsChildren(true)
        local cap = CreateFrame("Frame", nil, overflowClip)
        state.overflowCap = cap
        cap:EnableMouse(false)
        cap:SetFrameLevel(state.level + 1)
        cap:SetWidth(CAP_WIDTH)
        cap:SetAlpha(0)
        local capTexture = cap:CreateTexture(nil, "OVERLAY")
        capTexture:SetAllPoints(cap)
        capTexture:SetColorTexture(0.94, 0.86, 1, 1)

        local seam = CreateFrame("Frame", nil, holder)
        seam:EnableMouse(false)
        seam:SetFrameLevel(state.level + 2)
        seam:SetPoint("BOTTOMLEFT", holder, "TOPLEFT", 0, -1)
        seam:SetSize(ns.Layout.barWidth, 1)
        local seamTexture = seam:CreateTexture(nil, "OVERLAY")
        seamTexture:SetAllPoints(seam)
        seamTexture:SetColorTexture(0.01, 0.015, 0.025, 1)
        state.seam = seam
        configure(card, self:GetStyle())
    end)
    state.supported = ok
    if not ok then self:Clear(card) end
    return ok
end

function Hover:Show(button, unit, previewMax)
    local card = button and button.card
    local state = card and card.hoverPrediction
    if not state or not state.supported then return false end
    self:Clear(card)
    if secret(button.spellID) or type(button.spellID) ~= "number" then return false end
    if not ns.SpellEstimates or type(ns.SpellEstimates.Get) ~= "function" then return false end
    local ok = pcall(function()
        local estimate = ns.SpellEstimates:Get(button.spellID)
        if secret(estimate) or type(estimate) ~= "table" then return end
        local direct, hot, absorb = amount(estimate.direct), amount(estimate.hot), amount(estimate.absorb)
        if direct + hot + absorb == 0 then return end
        local maximum
        if previewMax ~= nil then
            maximum = amount(previewMax)
            if maximum == 0 then return end
        else
            if secret(unit) or type(unit) ~= "string" or not unit:match("^party[1-4]$") then return end
            local exists = UnitExists(unit)
            if secret(exists) or not exists then return end
            local connected = UnitIsConnected and UnitIsConnected(unit)
            local dead = UnitIsDeadOrGhost and UnitIsDeadOrGhost(unit)
            -- Only known public status suppresses the preview. Protected status
            -- is not inspected and cannot turn off every combat preview.
            if not secret(connected) and connected == false then return end
            if not secret(dead) and dead == true then return end
            maximum = UnitHealthMax(unit)
            if not secret(maximum) and amount(maximum) == 0 then return end
        end
        -- Maximum health may be secret. Pass it straight to native setters;
        -- all values supplied by SpellEstimates are public spell data.
        for _, bar in ipairs(state.bars) do bar:SetMinMaxValues(0, maximum) end
        state.direct:SetValue(direct)
        state.hot:SetValue(hot)
        state.absorb:SetValue(absorb)
        state.overflowCap:SetAlpha(absorb > 0 and 1 or 0)
        state.holder:SetAlpha(1)
        state.button, state.unit, state.estimate = button, unit, estimate
    end)
    if not ok then self:Clear(card) end
    return ok and state.button ~= nil
end

Hover.Update = Hover.Show
