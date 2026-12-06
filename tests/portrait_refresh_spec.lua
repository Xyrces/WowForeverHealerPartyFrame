-- Portrait-style refresh passes Forever's native masking flag through both
-- paths without replacing native portrait preferences or unit appearance.
local state = assert(loadfile("tests/wow_ui_fake.lua"))()()
state.units.player = {guid="healer",name="Healer",class="PRIEST"}
state.units.party1 = {guid="tank",name="Tank",class="WARRIOR",health=75,maxHealth=100,power=0,maxPower=100}
state.subgroupCount = 1
local ns, checks = {}, 0
local function load(name) assert(loadfile("WowfPartyFrames/"..name..".lua"))("WowfPartyFrames", ns) end
local function eq(actual,expected,message)
    checks=checks+1
    assert(actual==expected,(message or "unexpected value")..": "..tostring(actual).." ~= "..tostring(expected))
end
load("Bootstrap"); load("Profiles"); load("Assignments")
ns.db=ns.Profiles:Init({controlStyle="buttons"})
ns.Assignments:Init(ns.db); ns.Assignments:BeginSession(false)
ns.Spells={Get=function(_,id) return {id=id,icon=id,rank="Rank 1"} end}
ns.Rates={SetUnits=function() end,Get=function() return nil,nil,nil,"unavailable" end}
ns.Auras={GetDebuffs=function() return {},true end,GetAssignedBuff=function() return {state="missing"} end,Paint=function() end}
load("FrameVisuals"); load("CleanseGeometry"); load("PreviewData"); load("Frames")
local nativeCalls,fallbackCalls=0,0
local nativeContext
SetPortraitTexture=function(texture,unit,disableMasking)
    fallbackCalls=fallbackCalls+1
    texture.portraitUnit,texture.disableNativeMask=unit,disableMasking
end
local replacePortrait=false
UnitFramePortrait_Update=function(context)
    nativeCalls=nativeCalls+1; nativeContext=context
    if replacePortrait then context.portrait:SetAtlas("native-class-preference");return end
    SetPortraitTexture(context.portrait,context.unit,context.disablePortraitMask)
end
eq(ns.Frames:Create(),true)
local card=ns.Frames.cards[1]
ns.Frames:RefreshAll(true)
eq(nativeContext.unit,"party1","native renderer receives current member")
eq(nativeContext.portrait,card.portrait)
eq(nativeContext.disablePortraitMask,true,"Buttons requests an unmasked native portrait")
eq(card.portrait.disableNativeMask,true)
ns.db.controlStyle="quadrants";ns.Frames:ApplyProfiles();ns.Frames:RefreshAll(false)
eq(nativeContext.disablePortraitMask,false,"Quadrants restores native circular cropping")
eq(card.portrait.disableNativeMask,false)
ns.db.controlStyle="buttons";ns.Frames:ApplyProfiles()
replacePortrait=true
local before=fallbackCalls
ns.Frames:RefreshAll(false)
eq(card.portrait.atlas,"native-class-preference","native portrait preference stays authoritative")
eq(fallbackCalls,before,"native replacement is not overwritten by a forced character portrait")
UnitFramePortrait_Update=nil
ns.Frames:RefreshAll(false)
eq(card.portrait.disableNativeMask,true,"helper-absent fallback remains square")
eq(card.portrait.portraitUnit,"party1")
UnitFramePortrait_Update=function() error("native helper unavailable") end
ns.db.controlStyle="quadrants";ns.Frames:ApplyProfiles();ns.Frames:RefreshAll(false)
eq(card.portrait.disableNativeMask,false,"helper-failure fallback restores circular cropping")
ns.db.controlStyle="buttons";ns.Frames:ApplyProfiles();ns.Frames:RefreshAll(false)
eq(card.portrait.disableNativeMask,true,"helper-failure fallback honors Buttons")
state.combat=true
ns.Frames:RefreshAll(false)
eq(card.portrait.disableNativeMask,true,"ordinary combat refresh keeps configured geometry")
print("portrait_refresh_spec: "..checks.." checks passed")
