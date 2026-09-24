-- MCRB Menu System - In-Game Radial Editor
if not CLIENT then return end

MCRB = MCRB or {}

MCRB.DataManager = MCRB.DataManager or {}

MCRB.DataManager.legacyFiles = {
    old = "arcticradialbinds.json",
    [1] = "arcticradialbinds1.json",
    [2] = "arcticradialbinds2.json",
    [3] = "arcticradialbinds3.json"
}

MCRB.DataManager.newFiles = {
    [1] = "midaweksradialbinds1.json",
    [2] = "midaweksradialbinds2.json",
    [3] = "midaweksradialbinds3.json"
}

function MCRB.DataManager:ConvertLegacyBindType(bindType)
    if type(bindType) == "number" then
        local bindTypeMap = {
            [0] = "Command",
            [1] = "Bind",
            [2] = "Toggle",
            [3] = "Instant",
            [4] = "Falling Edge",
            [5] = "Burst",
            [6] = "Dual Edge"
        }
        return bindTypeMap[bindType] or "Command"
    end
    return bindType
end

function MCRB.DataManager:LoadLegacy()
    local loaded = false

    for i = 1, 3 do
        local filename = self.legacyFiles[i]
        if file.Exists(filename, "DATA") then
            local serial = file.Read(filename, "DATA")
            local data = util.JSONToTable(serial)

            local converted = {}
            for _, v in pairs(data) do
                v.BindType = self:ConvertLegacyBindType(v.BindType)
                table.insert(converted, v)
            end

            MCRB.Radials[i] = converted
            loaded = true
        end
    end

    if not loaded and file.Exists(self.legacyFiles.old, "DATA") then
        local serial = file.Read(self.legacyFiles.old, "DATA")
        local data = util.JSONToTable(serial)

        for i = 1, 3 do
            if data[i] then
                local converted = {}
                for _, v in pairs(data[i]) do
                    v.BindType = self:ConvertLegacyBindType(v.BindType)
                    table.insert(converted, v)
                end
                MCRB.Radials[i] = converted
            end
        end
        loaded = true
    end

    return loaded
end

function MCRB.DataManager:Load()
    for i = 1, 3 do
        local filename = self.newFiles[i]
        if file.Exists(filename, "DATA") then
            local serial = file.Read(filename, "DATA")
            local data = util.JSONToTable(serial)

            local cleaned = {}
            for _, v in pairs(data) do
                table.insert(cleaned, v)
            end

            MCRB.Radials[i] = cleaned
        end
    end
end

function MCRB.DataManager:Save()
    for i = 1, 3 do
        -- Filter out empty slots before saving
        local filteredMenu = {}
        for _, bind in pairs(MCRB.Radials[i]) do
            -- Only save if it has a command or isn't named "Empty Slot"
            if bind.Command and bind.Command ~= "" and bind.PrintName ~= "Empty Slot" then
                table.insert(filteredMenu, bind)
            end
        end
        
        local serial = util.TableToJSON(filteredMenu)
        file.Write(self.newFiles[i], serial)
    end
end

-- In-Game Radial Editor
MCRB.RadialEditor = MCRB.RadialEditor or {}

function MCRB.RadialEditor:GetEditableMenu(menuIndex)
    -- Create a copy of the menu with all 6 slots for editing
    local menu = {}
    
    -- Copy existing binds
    for _, bind in pairs(MCRB.Radials[menuIndex]) do
        table.insert(menu, table.Copy(bind))
    end
    
    -- Fill remaining slots up to 6
    while #menu < 6 do
        table.insert(menu, {
            PrintName = "Empty Slot",
            BindType = MCRB.Binds[1],
            Command = "",
            SegmentFade = 0,
            BurstLength = 0.1
        })
    end
    
    return menu
end

function MCRB.RadialEditor:Open()
    if self.frame and IsValid(self.frame) then
        self.frame:Remove()
    end

    -- Create temporary editing copies of all menus
    self.editingRadials = {}
    for i = 1, 3 do
        self.editingRadials[i] = self:GetEditableMenu(i)
    end

    self.editingMenu = 1
    self.selectedSegment = nil
    self.mouseX = 0
    self.mouseY = 0

    -- Create fullscreen transparent frame
    self.frame = vgui.Create("DFrame")
    self.frame:SetSize(ScrW(), ScrH())
    self.frame:SetPos(0, 0)
    self.frame:SetTitle("")
    self.frame:SetDraggable(false)
    self.frame:ShowCloseButton(false)
    self.frame:MakePopup()
    self.frame.Paint = function() end

    -- Main radial display panel
    self.radialPanel = vgui.Create("DPanel", self.frame)
    self.radialPanel:SetSize(ScrW(), ScrH())
    self.radialPanel:SetPos(0, 0)
    self.radialPanel.Paint = function(pnl, w, h)
        self:DrawRadialMenu(w, h)
    end

    -- Edit panel (right side)
    self.editPanel = vgui.Create("DPanel", self.frame)
    self.editPanel:SetSize(300, 400)
    self.editPanel:SetPos(ScrW() - 320, 20)
    self.editPanel.Paint = function(pnl, w, h)
        draw.RoundedBox(8, 0, 0, w, h, Color(30, 30, 30, 240))
    end

    -- Instructions panel (top)
    self.instructPanel = vgui.Create("DPanel", self.frame)
    self.instructPanel:SetSize(600, 120)
    self.instructPanel:SetPos(20, 20)
    self.instructPanel.Paint = function(pnl, w, h)
        draw.RoundedBox(8, 0, 0, w, h, Color(30, 30, 30, 240))
        draw.SimpleText("Click on a segment to edit it", "DermaLarge", 10, 10, Color(255, 255, 255))
        draw.SimpleText("Scroll mouse wheel to switch menus (Current: Menu " .. self.editingMenu .. ")", "DermaDefault", 10, 40, Color(200, 200, 200))
    end
    
    -- Close button
    local closeBtn = vgui.Create("DButton", self.instructPanel)
    closeBtn:SetPos(10, 65)
    closeBtn:SetSize(200, 40)
    closeBtn:SetText("Close and Save")
    closeBtn:SetFont("DermaLarge")
    closeBtn.DoClick = function()
        self:Close()
    end
    
    -- Customization panel (left side)
    self.customPanel = vgui.Create("DPanel", self.frame)
    self.customPanel:SetSize(300, 600)
    self.customPanel:SetPos(20, 150)
    self.customPanel.Paint = function(pnl, w, h)
        draw.RoundedBox(8, 0, 0, w, h, Color(30, 30, 30, 240))
    end
    
    self:BuildCustomizationPanel()

    self:BuildEditPanel()

    -- Handle mouse input
    self.radialPanel.OnMousePressed = function(pnl, keyCode)
        if keyCode == MOUSE_LEFT then
            self:HandleSegmentClick()
        end
    end

    -- Track mouse movement
    self.frame.Think = function()
        local x, y = input.GetCursorPos()
        self.mouseX = x
        self.mouseY = y
    end

    -- Handle mouse wheel for menu switching
    self.frame.OnMouseWheeled = function(pnl, delta)
        if delta > 0 then
            self.editingMenu = self.editingMenu + 1
            if self.editingMenu > 3 then
                self.editingMenu = 1
            end
        else
            self.editingMenu = self.editingMenu - 1
            if self.editingMenu < 1 then
                self.editingMenu = 3
            end
        end
        self.selectedSegment = nil
        self:BuildEditPanel()
    end
end

function MCRB.RadialEditor:BuildCustomizationPanel()
    if not IsValid(self.customPanel) then return end
    
    self.customPanel:Clear()
    
    local yOffset = 10
    
    -- Title
    local title = vgui.Create("DLabel", self.customPanel)
    title:SetPos(10, yOffset)
    title:SetSize(280, 25)
    title:SetFont("DermaLarge")
    title:SetText("Appearance")
    title:SetTextColor(Color(255, 255, 255))
    yOffset = yOffset + 35
    
    -- Base Color
    local baseLabel = vgui.Create("DLabel", self.customPanel)
    baseLabel:SetPos(10, yOffset)
    baseLabel:SetSize(280, 20)
    baseLabel:SetText("Base Color:")
    baseLabel:SetTextColor(Color(255, 255, 255))
    yOffset = yOffset + 20
    
    local baseMixer = vgui.Create("DColorMixer", self.customPanel)
    baseMixer:SetPos(10, yOffset)
    baseMixer:SetSize(280, 80)
    baseMixer:SetPalette(false)
    baseMixer:SetAlphaBar(false)
    baseMixer:SetWangs(true)
    baseMixer:SetColor(MCRB:HexToColor(MCRB.Colour:GetString()))
    baseMixer.ValueChanged = function(self, col)
        local hex = string.format("%02X%02X%02X", col.r, col.g, col.b)
        MCRB.Colour:SetString(hex)
    end
    yOffset = yOffset + 90
    
    -- Selected Color
    local selLabel = vgui.Create("DLabel", self.customPanel)
    selLabel:SetPos(10, yOffset)
    selLabel:SetSize(280, 20)
    selLabel:SetText("Selected Color:")
    selLabel:SetTextColor(Color(255, 255, 255))
    yOffset = yOffset + 20
    
    local selMixer = vgui.Create("DColorMixer", self.customPanel)
    selMixer:SetPos(10, yOffset)
    selMixer:SetSize(280, 80)
    selMixer:SetPalette(false)
    selMixer:SetAlphaBar(false)
    selMixer:SetWangs(true)
    selMixer:SetColor(MCRB:HexToColor(MCRB.SelectedColour:GetString()))
    selMixer.ValueChanged = function(self, col)
        local hex = string.format("%02X%02X%02X", col.r, col.g, col.b)
        MCRB.SelectedColour:SetString(hex)
    end
    yOffset = yOffset + 90
    
    -- Font Color
    local fontLabel = vgui.Create("DLabel", self.customPanel)
    fontLabel:SetPos(10, yOffset)
    fontLabel:SetSize(280, 20)
    fontLabel:SetText("Font Color:")
    fontLabel:SetTextColor(Color(255, 255, 255))
    yOffset = yOffset + 20
    
    local fontMixer = vgui.Create("DColorMixer", self.customPanel)
    fontMixer:SetPos(10, yOffset)
    fontMixer:SetSize(280, 80)
    fontMixer:SetPalette(false)
    fontMixer:SetAlphaBar(false)
    fontMixer:SetWangs(true)
    fontMixer:SetColor(MCRB:HexToColor(MCRB.FontColour:GetString()))
    fontMixer.ValueChanged = function(self, col)
        local hex = string.format("%02X%02X%02X", col.r, col.g, col.b)
        MCRB.FontColour:SetString(hex)
    end
    yOffset = yOffset + 90
    
    -- Font Selected Color
    local fontSelLabel = vgui.Create("DLabel", self.customPanel)
    fontSelLabel:SetPos(10, yOffset)
    fontSelLabel:SetSize(280, 20)
    fontSelLabel:SetText("Selected Font Color:")
    fontSelLabel:SetTextColor(Color(255, 255, 255))
    yOffset = yOffset + 20
    
    local fontSelMixer = vgui.Create("DColorMixer", self.customPanel)
    fontSelMixer:SetPos(10, yOffset)
    fontSelMixer:SetSize(280, 80)
    fontSelMixer:SetPalette(false)
    fontSelMixer:SetAlphaBar(false)
    fontSelMixer:SetWangs(true)
    fontSelMixer:SetColor(MCRB:HexToColor(MCRB.FontSelectedColour:GetString()))
    fontSelMixer.ValueChanged = function(self, col)
        local hex = string.format("%02X%02X%02X", col.r, col.g, col.b)
        MCRB.FontSelectedColour:SetString(hex)
    end
    yOffset = yOffset + 90
    
    -- Font Selector
    local fontNameLabel = vgui.Create("DLabel", self.customPanel)
    fontNameLabel:SetPos(10, yOffset)
    fontNameLabel:SetSize(280, 20)
    fontNameLabel:SetText("Font:")
    fontNameLabel:SetTextColor(Color(255, 255, 255))
    yOffset = yOffset + 20
    
    local fontEntry = vgui.Create("DTextEntry", self.customPanel)
    fontEntry:SetPos(10, yOffset)
    fontEntry:SetSize(280, 25)
    fontEntry:SetText(MCRB.Font:GetString())
    fontEntry.OnChange = function(self)
        MCRB.Font:SetString(self:GetValue())
    end
end

function MCRB.RadialEditor:GetSegmentFromMouse(centerX, centerY)
    local dx = self.mouseX - centerX
    local dy = self.mouseY - centerY
    
    local dist = math.sqrt(dx * dx + dy * dy)
    local minRad = ScreenScale(40)
    local maxRad = ScreenScale(120)
    
    if dist < minRad or dist > maxRad then
        return nil
    end
    
    local angle = math.deg(math.atan2(dy, dx))
    angle = (angle + 360) % 360
    
    local segments = 6
    local arc = 360 / segments
    local startAngle = -90 + (arc / 2)
    
    for i = 1, segments do
        local segmentAngle = (startAngle + (i - 1) * arc + 360) % 360
        local angleDiff = math.abs(((angle - segmentAngle + 180 + 360) % 360) - 180)
        
        if angleDiff <= arc / 2 then
            return i
        end
    end
    
    return nil
end

function MCRB.RadialEditor:HandleSegmentClick()
    local centerX = ScrW() / 2
    local centerY = ScrH() / 2
    
    local segment = self:GetSegmentFromMouse(centerX, centerY)
    
    if segment then
        self.selectedSegment = segment
        self:BuildEditPanel()
    end
end

local function RadiusSpoke(x, y, angle, rad)
    x = x + (math.cos(angle) * rad)
    y = y + (math.sin(angle) * rad)
    return x, y
end

function MCRB.RadialEditor:DrawRadialMenu(w, h)
    local centerX = w / 2
    local centerY = h / 2
    
    local activemenu = self.editingRadials[self.editingMenu]
    local segments = 6
    local arc = 360 / segments
    
    local ss = ScreenScale(1)
    local rad = ss * 100
    
    local hoveredSegment = self:GetSegmentFromMouse(centerX, centerY)
    
    local col_base = MCRB:HexToColor(MCRB.Colour:GetString())
    local col_selected = MCRB:HexToColor(MCRB.SelectedColour:GetString())
    local col_fg = MCRB:HexToColor(MCRB.FontColour:GetString())
    local col_fg_h = MCRB:HexToColor(MCRB.FontSelectedColour:GetString())
    
    -- Draw segments
    for i = 1, segments do
        local angle = (i * arc) - 90
        local isHovered = (hoveredSegment == i)
        local isSelected = (self.selectedSegment == i)
        
        local bind = activemenu[i]
        if not bind then continue end
        
        local size = rad * (isHovered and 1.1 or 1.0)
        local inf_x, inf_y = RadiusSpoke(centerX, centerY, math.rad(angle), size)
        
        surface.SetFont("mcrbRadialBinds16")
        local inf_w, inf_h = surface.GetTextSize(bind.PrintName)
        local tb_w = inf_w + (ss * 4)
        
        -- Draw segment background
        if isSelected then
            -- Draw selection indicator circle
            local circleSize = ss * 8
            surface.SetDrawColor(col_selected.r, col_selected.g, col_selected.b, 255)
            surface.SetMaterial(MCRB.mat_ring)
            surface.DrawTexturedRect(inf_x - (circleSize / 2), inf_y - (circleSize / 2), circleSize, circleSize)
        end
        
        if isHovered then
            surface.SetDrawColor(col_selected.r, col_selected.g, col_selected.b, 200)
        else
            surface.SetDrawColor(col_base.r, col_base.g, col_base.b, 200)
        end
        surface.DrawRect(inf_x - (tb_w / 2), inf_y - (ss * 0.5), tb_w, inf_h + (ss * 1))
        
        -- Draw text shadow
        surface.SetTextColor(0, 0, 0, 255)
        surface.SetFont("mcrbRadialBinds16Shadow")
        surface.SetTextPos(inf_x - (inf_w / 2), inf_y)
        surface.DrawText(bind.PrintName)
        
        -- Draw text
        if isHovered or isSelected then
            surface.SetTextColor(col_fg_h)
        else
            surface.SetTextColor(col_fg)
        end
        surface.SetFont("mcrbRadialBinds16")
        surface.SetTextPos(inf_x - (inf_w / 2), inf_y)
        surface.DrawText(bind.PrintName)
    end
    
    -- Draw center circle
    local centerSize = ScreenScale(80)
    surface.SetDrawColor(50, 50, 50, 200)
    surface.SetMaterial(MCRB.mat_ring)
    surface.DrawTexturedRect(centerX - (centerSize / 2), centerY - (centerSize / 2), centerSize, centerSize)
end

function MCRB.RadialEditor:BuildEditPanel()
    if not IsValid(self.editPanel) then return end
    
    self.editPanel:Clear()
    
    local yOffset = 10
    
    local title = vgui.Create("DLabel", self.editPanel)
    title:SetPos(10, yOffset)
    title:SetSize(280, 30)
    title:SetFont("DermaLarge")
    title:SetTextColor(Color(255, 255, 255))
    
    if self.selectedSegment then
        title:SetText("Edit Segment " .. self.selectedSegment)
        yOffset = yOffset + 40
        
        local bind = self.editingRadials[self.editingMenu][self.selectedSegment]
        if not bind then return end
        
        -- Bind Name
        local nameLabel = vgui.Create("DLabel", self.editPanel)
        nameLabel:SetPos(10, yOffset)
        nameLabel:SetSize(280, 20)
        nameLabel:SetText("Bind Name:")
        nameLabel:SetTextColor(Color(255, 255, 255))
        yOffset = yOffset + 20
        
        local nameEntry = vgui.Create("DTextEntry", self.editPanel)
        nameEntry:SetPos(10, yOffset)
        nameEntry:SetSize(280, 25)
        nameEntry:SetText(bind.PrintName or "")
        nameEntry.OnChange = function(self)
            bind.PrintName = self:GetValue()
        end
        yOffset = yOffset + 30
        
        -- Bind Type
        local typeLabel = vgui.Create("DLabel", self.editPanel)
        typeLabel:SetPos(10, yOffset)
        typeLabel:SetSize(280, 20)
        typeLabel:SetText("Bind Type:")
        typeLabel:SetTextColor(Color(255, 255, 255))
        yOffset = yOffset + 20
        
        local typeCombo = vgui.Create("DComboBox", self.editPanel)
        typeCombo:SetPos(10, yOffset)
        typeCombo:SetSize(280, 25)
        typeCombo:SetValue(bind.BindType or MCRB.Binds[1])
        for _, bindType in pairs(MCRB.Binds) do
            typeCombo:AddChoice(bindType)
        end
        typeCombo.OnSelect = function(self, index, value)
            bind.BindType = value
            self.editPanel:Clear()
            MCRB.RadialEditor:BuildEditPanel()
        end
        yOffset = yOffset + 30
        
        -- Command
        local cmdLabel = vgui.Create("DLabel", self.editPanel)
        cmdLabel:SetPos(10, yOffset)
        cmdLabel:SetSize(280, 20)
        cmdLabel:SetText("Command (Omit + or -):")
        cmdLabel:SetTextColor(Color(255, 255, 255))
        yOffset = yOffset + 20
        
        local cmdEntry = vgui.Create("DTextEntry", self.editPanel)
        cmdEntry:SetPos(10, yOffset)
        cmdEntry:SetSize(280, 25)
        cmdEntry:SetText(bind.Command or "")
        cmdEntry.OnChange = function(self)
            bind.Command = self:GetValue()
        end
        yOffset = yOffset + 30
        
        -- Burst Length (if applicable)
        if bind.BindType == "Burst" then
            local burstLabel = vgui.Create("DLabel", self.editPanel)
            burstLabel:SetPos(10, yOffset)
            burstLabel:SetSize(280, 20)
            burstLabel:SetText("Burst Length (Seconds):")
            burstLabel:SetTextColor(Color(255, 255, 255))
            yOffset = yOffset + 20
            
            local burstSlider = vgui.Create("DNumSlider", self.editPanel)
            burstSlider:SetPos(10, yOffset)
            burstSlider:SetSize(280, 25)
            burstSlider:SetMin(0.1)
            burstSlider:SetMax(10)
            burstSlider:SetDecimals(1)
            burstSlider:SetValue(bind.BurstLength or 0.1)
            burstSlider.OnValueChanged = function(self, value)
                bind.BurstLength = value
            end
            yOffset = yOffset + 30
        end
        
        -- Clear Slot button
        local clearBtn = vgui.Create("DButton", self.editPanel)
        clearBtn:SetPos(10, yOffset)
        clearBtn:SetSize(280, 30)
        clearBtn:SetText("Clear Slot")
        clearBtn.DoClick = function()
            bind.PrintName = "Empty Slot"
            bind.Command = ""
            bind.BindType = MCRB.Binds[1]
            self:BuildEditPanel()
        end
        
    else
        title:SetText("Select a Segment")
        yOffset = yOffset + 40
        
        local infoLabel = vgui.Create("DLabel", self.editPanel)
        infoLabel:SetPos(10, yOffset)
        infoLabel:SetSize(280, 100)
        infoLabel:SetText("Click on any segment\nin the radial menu\nto edit it.")
        infoLabel:SetTextColor(Color(200, 200, 200))
        infoLabel:SetWrap(true)
        infoLabel:SetAutoStretchVertical(true)
    end
end

function MCRB.RadialEditor:Close()
    if self.frame and IsValid(self.frame) then
        -- Apply changes from editing copy to actual radials, filtering out empty slots
        for i = 1, 3 do
            MCRB.Radials[i] = {}
            for _, bind in pairs(self.editingRadials[i]) do
                -- Only save non-empty slots
                if bind.Command and bind.Command ~= "" and bind.PrintName ~= "Empty Slot" then
                    table.insert(MCRB.Radials[i], bind)
                end
            end
        end
        
        self.frame:Close()
        MCRB.DataManager:Save()
    end
end

function MCRB:OpenMenu()
    MCRB.RadialEditor:Open()
end

function MCRB:Save()
    MCRB.DataManager:Save()
end

function MCRB:Load()
    MCRB.DataManager:Load()
end

-- Auto-load on startup
MCRB:Load()
