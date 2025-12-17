local ns = select(2, ...); local addon = ns.addon
local A = LibStub("AceAddon-3.0"):GetAddon(addon)
local M = A:NewModule("AggroTracker", "AceEvent-3.0", "AceTimer-3.0")
local p = ns:CreateDefaultLogger("AggroTracker")

local MAX_BUTTONS = 10
local buttons = {}
local container

function M:OnInitialize()
    p:f3("OnInitialize()")
    self:CreateUI()
    -- self:CreateDebugUI()
end

function M:OnEnable()
    p:f3("OnEnable()")
    self:RegisterEvent("NAME_PLATE_UNIT_ADDED")
    self:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
    self:RegisterEvent("UNIT_THREAT_LIST_UPDATE")
    self:RegisterEvent("PLAYER_REGEN_DISABLED")
    self:RegisterEvent("PLAYER_REGEN_ENABLED")
    
    -- Update loop for cast bars and health
    self.updateTimer = self:ScheduleRepeatingTimer("UpdateDisplay", 0.1)
end

function M:OnDisable()
    self:CancelTimer(self.updateTimer)
end

function M:CreateDebugUI()
    -- A simple standalone button to test if clicks work at all in this layer
    -- We use SecureActionButtonTemplate so we can perform secure actions like targeting
    local f = CreateFrame("Button", "AggroTrackerDebug", UIParent, "SecureActionButtonTemplate, BackdropTemplate")
    f:SetSize(150, 40)
    f:SetPoint("CENTER", -300, 0) -- To the left of center
    f:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8", 
        edgeFile = "Interface\\Buttons\\WHITE8X8", 
        edgeSize = 2
    })
    f:SetBackdropColor(0, 0.5, 0, 0.8)
    f:SetBackdropBorderColor(0, 1, 0, 1)
    
    f:EnableMouse(true)
    f:RegisterForClicks("AnyUp", "AnyDown")
    
    -- Secure Attributes to target nearest enemy
    f:SetAttribute("type", "macro")
    f:SetAttribute("macrotext", "/targetenemy")
    
    local t = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    t:SetPoint("CENTER")
    t:SetText("Debug: Target Nearest")
    
    -- Use PostClick for visual feedback since OnClick might be consumed by the Secure template
    f:SetScript("PostClick", function()
        print("|cff00ff00AggroTracker Debug:|r Debug Button Clicked! Attempting to target nearest enemy.")
        -- Visual feedback on the main container to prove interaction
        if container then
             local bg = container.bg
             if bg then bg:SetColorTexture(1, 0, 0, 0.5) end
             C_Timer.After(0.2, function() 
                if bg then bg:SetColorTexture(0, 0, 0, 0.5) end
             end)
        end
    end)
end

function M:CreateUI()
    if container then return end
    
    container = CreateFrame("Frame", "AggroTrackerFrame", UIParent)
    container:SetSize(200, 300)
    container:SetPoint("CENTER", 300, 0)
    container:SetMovable(true)
    container:SetResizable(true) -- Enable resizing
    
    if container.SetResizeBounds then
        container:SetResizeBounds(200, 50, 500, 500)
    else
        container:SetMinResize(200, 50)
        container:SetMaxResize(500, 500) 
    end
    
    container:EnableMouse(false) -- Disable mouse on container to ensure it doesn't block children
    container:SetFrameLevel(1) -- Low frame level for container
    
    -- Restrict drag to title bar to avoid eating button clicks
    local titleBar = CreateFrame("Frame", nil, container)
    titleBar:SetHeight(20)
    titleBar:SetPoint("TOPLEFT")
    titleBar:SetPoint("TOPRIGHT")
    titleBar:EnableMouse(true) -- Enable mouse only on title bar for dragging
    titleBar:RegisterForDrag("LeftButton")
    titleBar:SetScript("OnDragStart", function() container:StartMoving() end)
    titleBar:SetScript("OnDragStop", function() container:StopMovingOrSizing() end)
    
    -- Store bg for debug flashing
    local bg = container:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0, 0, 0, 0.5)
    container.bg = bg

    -- Resize Grip
    local resizeButton = CreateFrame("Button", nil, container)
    resizeButton:SetSize(16, 16)
    resizeButton:SetPoint("BOTTOMRIGHT")
    resizeButton:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    resizeButton:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    resizeButton:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    resizeButton:SetScript("OnMouseDown", function() container:StartSizing("BOTTOMRIGHT") end)
    resizeButton:SetScript("OnMouseUp", function() container:StopMovingOrSizing() end)
    resizeButton:SetFrameLevel(100) -- Ensure it is above the list buttons
    
    -- ScrollFrame to handle overflow (basic clipping)
    container:SetClipsChildren(true)
    
    local title = container:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("CENTER", titleBar)
    title:SetText("Aggro Tracker")
    
    for i = 1, MAX_BUTTONS do
        -- Use SecureActionButtonTemplate (Simpler than SecureUnitButtonTemplate, matches our working debug button)
        -- Removing SecureHandlerClickTemplate as it is causing errors and overcomplicating simple targeting
        local btn = CreateFrame("Button", "AggroTrackerButton"..i, container, "SecureActionButtonTemplate, BackdropTemplate")
        btn:SetHeight(30)
        btn:SetPoint("TOPLEFT", 5, -30 - (i-1)*35)
        btn:SetPoint("TOPRIGHT", -5, -30 - (i-1)*35)
        btn:SetFrameLevel(20) -- Ensure higher than container
        
        -- Secure Attributes
        -- Left Click: Target Macro
        btn:SetAttribute("type1", "macro") 
        btn:SetAttribute("macrotext1", "/cleartarget")
        
        -- Right Click: We leave secure attributes empty so it falls through to PostClick for pure Lua logic (Marking)
        
        btn:RegisterForClicks("AnyUp", "AnyDown") 
        btn:EnableMouse(true)
        btn:SetFrameStrata("HIGH")
        
        -- PostClick Handler for Raid Marking
        -- Left Click: Skull (8)
        -- Right Click: Cross (7)
        btn:SetScript("PostClick", function(self, button, down)
             -- Only execute on button release (up) to avoid double-toggling
             if down then return end
             
             local unit = "nameplate"..i
             -- SetRaidTarget works on unitIDs if they exist, even if not targeted
             if UnitExists(unit) then
                 if button == "LeftButton" then
                     -- Toggle Skull
                     SetRaidTarget(unit, 8)
                 elseif button == "RightButton" then
                     -- Toggle Cross
                     SetRaidTarget(unit, 7)
                 end
             end
        end)

        -- Visuals
        btn:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            edgeSize = 2,
        })
        btn:SetBackdropColor(0.1, 0.1, 0.1, 0.8)
        btn:SetBackdropBorderColor(0, 0, 0, 1)
        
        -- Number Label
        local indexText = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        indexText:SetPoint("LEFT", 5, 0)
        indexText:SetText(tostring(i))
        indexText:SetTextColor(1, 1, 1, 0.5)
        btn.indexText = indexText
        
        -- Health Bar (Background for the button content)
        local healthBar = CreateFrame("StatusBar", nil, btn)
        healthBar:SetAllPoints()
        healthBar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
        healthBar:SetStatusBarColor(1, 0, 0, 0.9) -- Brighter Red
        healthBar:SetMinMaxValues(0, 100)
        healthBar:SetValue(100)
        healthBar:SetFrameLevel(btn:GetFrameLevel() - 1) -- Behind text, above backdrop
        healthBar:EnableMouse(false) -- Ensure it doesn't block clicks
        btn.healthBar = healthBar

        local text = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        text:SetPoint("LEFT", 25, 5) -- Moved to right to make space for index
        text:SetText("Unit "..i)
        btn.text = text
        
        local castBar = CreateFrame("StatusBar", nil, btn)
        castBar:SetHeight(5)
        castBar:SetPoint("BOTTOMLEFT", 0, 0)
        castBar:SetPoint("BOTTOMRIGHT", 0, 0)
        castBar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
        castBar:SetStatusBarColor(1, 0.7, 0)
        castBar:SetMinMaxValues(0, 1)
        castBar:SetValue(0)
        castBar:Hide()
        castBar:EnableMouse(false) -- Ensure it doesn't block clicks
        btn.castBar = castBar

        local castText = castBar:CreateFontString(nil, "OVERLAY", "SystemFont_Tiny")
        castText:SetPoint("CENTER")
        btn.castText = castText

        -- Raid Icon
        local raidIcon = btn:CreateTexture(nil, "OVERLAY")
        raidIcon:SetSize(20, 20)
        raidIcon:SetPoint("RIGHT", btn, "RIGHT", -5, 0)
        raidIcon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
        raidIcon:Hide()
        btn.raidIcon = raidIcon

        buttons[i] = btn
        
        -- Initially hide (alpha 0, prevent clicks if possible, but safe in combat)
        btn:SetAlpha(0)
    end
end

function M:NAME_PLATE_UNIT_ADDED(event, unit)
    -- We rely on the periodic update to refresh the list state
end

function M:NAME_PLATE_UNIT_REMOVED(event, unit)
    -- We rely on the periodic update to refresh the list state
end

function M:UNIT_THREAT_LIST_UPDATE(event, unit)
    -- Trigger update?
end

function M:PLAYER_REGEN_DISABLED()
    container:Show()
    -- CRITICAL: Reset positions before combat lockdown prevents us from moving frames.
    -- This ensures buttons aren't stuck in "Compact" positions from OOC state.
    for i = 1, MAX_BUTTONS do
        local btn = buttons[i]
        btn:ClearAllPoints()
        btn:SetPoint("TOPLEFT", 5, -30 - (i-1)*35)
        btn:SetPoint("TOPRIGHT", -5, -30 - (i-1)*35)
    end
end

function M:PLAYER_REGEN_ENABLED()
    -- Optional: Hide when out of combat
    -- container:Hide()
end

function M:UpdateDisplay()
    local yOffset = -30
    local combatLocked = InCombatLockdown()
    
    for i = 1, MAX_BUTTONS do
        local btn = buttons[i]
        local unit = "nameplate"..i
        
        if not combatLocked then
             -- Simple visual stack for OOC (Optional, but user asked for it)
        end

        if UnitExists(unit) then
            local name = UnitName(unit)
            local canAttack = UnitCanAttack("player", unit)
            local inCombat = UnitAffectingCombat(unit)
            local isPlayer = UnitIsPlayer(unit)
            
            -- Filter logic
            if canAttack and inCombat and not isPlayer then
                btn:SetAlpha(1)
                btn.text:SetText(name)
                
                -- CRITICAL: Fallback logic for nameplate targeting failure.
                -- Use /targetexact [Name] which we confirmed works (at least OOC).
                -- Limitation: This cannot update during combat for NEW enemies sharing the slot.
                if not combatLocked then
                   btn:SetAttribute("macrotext1", "/targetexact " .. name)
                end
                
                -- Update Health Bar
                local health = UnitHealth(unit)
                local maxHealth = UnitHealthMax(unit)
                local isDead = UnitIsDead(unit) or health <= 0
                
                if isDead then
                     btn.text:SetText(name .. " (DEAD)")
                     btn.healthBar:SetValue(100)
                     btn.healthBar:SetMinMaxValues(0, 100)
                     btn.healthBar:SetStatusBarColor(0.5, 0, 0, 0.8) -- Deep Red background for visibility
                     btn:SetAlpha(0.6)
                     btn:SetBackdropBorderColor(0, 0, 0, 1)
                elseif maxHealth > 0 then
                    btn.healthBar:SetMinMaxValues(0, maxHealth)
                    btn.healthBar:SetValue(health)
                    btn.healthBar:SetStatusBarColor(1, 0, 0, 0.9)

                    -- Target Selection Border
                    if UnitIsUnit("target", unit) then
                        btn:SetBackdropBorderColor(1, 1, 1, 1) -- White border for target
                    else
                        btn:SetBackdropBorderColor(0, 0, 0, 1) -- Black border normally
                    end
                end
                
                -- Update CastBar
                local name, text, texture, startTime, endTime, isTradeSkill, castID, notInterruptible = UnitCastingInfo(unit)
                if not name then
                    name, text, texture, startTime, endTime, isTradeSkill, notInterruptible = UnitChannelInfo(unit)
                end
                
                -- Update Raid Icon
                local raidIndex = GetRaidTargetIndex(unit)
                if raidIndex then
                    btn.raidIcon:Show()
                    SetRaidTargetIconTexture(btn.raidIcon, raidIndex)
                else
                    btn.raidIcon:Hide()
                end

                if name then
                    btn.castBar:Show()
                    local now = GetTime()
                    local duration = (endTime/1000) - (startTime/1000)
                    local value = now - (startTime/1000)
                    btn.castBar:SetMinMaxValues(0, duration)
                    btn.castBar:SetValue(value)
                    btn.castText:SetText(text)
                    if notInterruptible then
                        btn.castBar:SetStatusBarColor(0.5, 0.5, 0.5)
                    else
                        btn.castBar:SetStatusBarColor(1, 0.7, 0)
                    end
                else
                    btn.castBar:Hide()
                end
            else
                 btn:SetAlpha(0.2) -- Dim non-combatants
                 btn.text:SetText(name .. " (Passive)")
                 btn.castBar:Hide()
                 btn.healthBar:SetValue(0)
                 btn:SetBackdropBorderColor(0, 0, 0, 1)
                 
                 -- Show icon even on passive mobs if marked, otherwise hide
                 local raidIndex = GetRaidTargetIndex(unit)
                 if raidIndex then
                    btn.raidIcon:Show()
                    SetRaidTargetIconTexture(btn.raidIcon, raidIndex)
                 else
                    btn.raidIcon:Hide()
                 end
            end
        else
            btn:SetAlpha(0) -- Hide empty slots
            btn:SetBackdropBorderColor(0, 0, 0, 1)
            btn.raidIcon:Hide() -- CRITICAL: Clear icon on hidden buttons
        end
    end
    
    -- Compact Layout (OOC Only)
    if not combatLocked then
        local currentY = -30
        for i = 1, MAX_BUTTONS do
            local btn = buttons[i]
            if btn:GetAlpha() > 0.1 then -- If visible
                btn:ClearAllPoints()
                btn:SetPoint("TOPLEFT", 5, currentY)
                btn:SetPoint("TOPRIGHT", -5, currentY)
                currentY = currentY - 35
            end
        end
    end
end
