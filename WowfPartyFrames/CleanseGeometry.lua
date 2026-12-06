local _, ns = ...
local Geometry = {}
ns.CleanseGeometry = Geometry

-- Public layout constants only. None of these calculations inspect auras or
-- protected unit values. Geometry is cached and applied outside combat.
local cache = {}
local STEP, EPSILON, PADDING = 2, 0.05, 4
local RAD = math.pi / 180
local ROOT = "Interface\\AddOns\\WowfPartyFrames\\Media\\cleanse-"

-- Coordinates are relative to the 82px portrait center, y increasing down.
-- Two actions retain the FULL approved Ls (65x63, 20px arms), with 4px gaps.
local function squareRects(count, index)
    if count == 2 then
        if index == 1 then return {{0,-65,65,20},{45,-45,20,43}},55,-55 end
        return {{45,2,20,43},{0,45,65,20}},55,55
    elseif count == 3 then
        if index == 1 then return {{0,-65,65,20},{45,-45,20,23}},55,-55 end
        if index == 2 then return {{45,-18,20,36}},55,0 end
        return {{45,22,20,23},{0,45,65,20}},55,55
    end
    if index == 1 then return {{0,-65,65,20}},32.5,-55 end
    if index == 2 then return {{45,-41,20,39}},55,-21.5 end
    if index == 3 then return {{45,2,20,39}},55,21.5 end
    return {{0,45,65,20}},32.5,55
end

function Geometry:Get(style, index, count)
    style = style == "quadrants" and "quadrants" or "buttons"
    count = math.max(1, math.min(4, math.floor(tonumber(count) or 1)))
    if type(index) ~= "number" or index % 1 ~= 0 or index < 1 or index > count then return nil end
    -- One action occupies the upper-right quadrant rather than a half-circle.
    local segments = math.max(2, count)
    local key = style .. "-" .. segments .. "-" .. index
    if cache[key] then return cache[key] end
    if style == "buttons" then
        local rectangles, iconX, iconY = squareRects(segments,index)
        local result={shape="square",inner=45,outer=65,iconX=iconX,iconY=iconY,
            iconSize=18,rects={},artSize=138,artOffset=-69,textureBase=ROOT..key}
        local left,top,right,bottom=100,100,-100,-100
        for _,r in ipairs(rectangles) do
            result.rects[#result.rects+1]={x=r[1],y=r[2],width=r[3],height=r[4]}
            left=math.min(left,r[1]);top=math.min(top,r[2])
            right=math.max(right,r[1]+r[3]);bottom=math.max(bottom,r[2]+r[4])
        end
        result.imageRect={x=left,y=top,width=right-left,height=bottom-top}
        cache[key]=result
        return result
    end
    local inner = style == "quadrants" and 44 or 56
    local outer = inner + 20
    local first = -90 + (index - 1) * 180 / segments + 2
    local last = -90 + index * 180 / segments - 2
    local angle = segments == 2 and (index == 1 and -30 or 30) or (first + last) / 2
    local middle = (inner + outer) / 2
    local result = {
        inner = inner, outer = outer, startAngle = first, endAngle = last,
        iconX = middle * math.cos(angle * RAD), iconY = middle * math.sin(angle * RAD),
        iconSize = 18, rects = {}, artSize = 2 * (outer + PADDING),
        artOffset = -(outer + PADDING), textureBase = ROOT .. key,
    }
    local tangentFirst, tangentLast = math.tan(first * RAD), math.tan(last * RAD)
    local inside, outside = inner + EPSILON, outer - EPSILON
    -- Each horizontal rectangle is entirely inside the painted annular sector.
    -- Constrain its closest corner against the inner radius, its furthest
    -- corner against the outer radius, then both angular half-planes. The
    -- strip boundaries meet; only a subpixel border around the arc is omitted.
    for y = -outer, outer - STEP, STEP do
        local bottom = y + STEP
        local farY = math.max(math.abs(y), math.abs(bottom))
        if farY < outside then
            local nearY = y <= 0 and bottom >= 0 and 0 or math.min(math.abs(y), math.abs(bottom))
            local left = math.sqrt(math.max(0, inside * inside - nearY * nearY))
            local right = math.sqrt(outside * outside - farY * farY)
            if tangentFirst < 0 then left = math.max(left, y / tangentFirst)
            elseif tangentFirst > 0 then right = math.min(right, y / tangentFirst) end
            if tangentLast > 0 then left = math.max(left, bottom / tangentLast)
            elseif tangentLast < 0 then right = math.min(right, bottom / tangentLast) end
            if right > left then
                result.rects[#result.rects + 1] = {x = left, y = y, width = right - left, height = STEP}
            end
        end
    end
    cache[key] = result
    return result
end
