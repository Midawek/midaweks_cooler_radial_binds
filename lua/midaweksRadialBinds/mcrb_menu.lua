-- MCRB Menu System - In-Game Radial Editor
if not CLIENT then return end

MCRB = MCRB or {}

MCRB.DataManager = MCRB.DataManager or {}

MCRB.DataManager.file = "midaweksradialbinds.json"

MCRB.DataManager.legacyFiles = {
    old = "arcticradialbinds.json",
    [1] = "arcticradialbinds1.json",
    [2] = "arcticradialbinds2.json",
    [3] = "arcticradialbinds3.json"
}

MCRB.DataManager.oldFiles = {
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
    return bindType or "Command"
end

function MCRB.DataManager:CleanSlot(bind)
    if MCRB:IsEmptySlot(bind) then
        return false
    end

    return {
        PrintName = bind.PrintName or bind.Command or "",
        BindType = self:ConvertLegacyBindType(bind.BindType),
        Action = bind.Action or "Command",
        Command = bind.Command or "",
        Key = bind.Key,
        BurstLength = bind.BurstLength
    }
end

function MCRB.DataManager:ListToWheel(name, list)
    local wheel = MCRB:NewWheel(name)
    local count = 0

    for _, v in pairs(list) do
        local slot = self:CleanSlot(v)
        if slot and count < MCRB.MaxSlots then
            count = count + 1
            wheel.Slots[count] = slot
        end
    end

    if count > 0 then
        wheel.SlotCount = math.Clamp(count, MCRB.MinSlots, MCRB.MaxSlots)
    end

    return wheel
end

function MCRB.DataManager:ReadJSON(filename)
    if not file.Exists(filename, "DATA") then return nil end

    return util.JSONToTable(file.Read(filename, "DATA"))
end

function MCRB.DataManager:LoadOld()
    local wheels = {}
    local loaded = false

    for i = 1, 3 do
        local data = self:ReadJSON(self.oldFiles[i])
        if data then
            loaded = true
        end
        wheels[i] = self:ListToWheel("Wheel" .. i, data or {})
    end

    if loaded then
        return wheels
    end
end

function MCRB.DataManager:LoadLegacy()
    local lists = {}
    local loaded = false

    for i = 1, 3 do
        local data = self:ReadJSON(self.legacyFiles[i])
        if data then
            lists[i] = data
            loaded = true
        end
    end

    if not loaded then
        local data = self:ReadJSON(self.legacyFiles.old)
        if data then
            for i = 1, 3 do
                lists[i] = data[i]
            end
            loaded = true
        end
    end

    for i = 1, 3 do
        if lists[i] then
            local name = "Wheel" .. i
            if MCRB.Wheels[i] then
                name = MCRB.Wheels[i].Name
            end

            MCRB.Wheels[i] = self:ListToWheel(name, lists[i])
        end
    end

    return loaded
end

function MCRB.DataManager:Load()
    local data = self:ReadJSON(self.file)

    if data and data.Wheels then
        MCRB.Wheels = {}

        for _, saved in ipairs(data.Wheels) do
            local wheel = MCRB:NewWheel(saved.Name or ("Wheel" .. (#MCRB.Wheels + 1)))
            wheel.SlotCount = math.Clamp(tonumber(saved.SlotCount) or MCRB.DefaultSlots, MCRB.MinSlots, MCRB.MaxSlots)

            for i = 1, MCRB.MaxSlots do
                wheel.Slots[i] = self:CleanSlot((saved.Slots or {})[i])
            end

            table.insert(MCRB.Wheels, wheel)
        end

        if #MCRB.Wheels == 0 then
            MCRB.Wheels = MCRB:DefaultWheels()
        end

        MCRB.LastWheel = data.LastWheel or MCRB.Wheels[1].Name
        return
    end

    local old = self:LoadOld()
    if old then
        MCRB.Wheels = old
    else
        MCRB.Wheels = MCRB:DefaultWheels()
        self:LoadLegacy()
    end

    MCRB.LastWheel = MCRB.Wheels[1].Name
    self:Save()
end

function MCRB.DataManager:Save()
    local data = {
        LastWheel = MCRB.LastWheel,
        Wheels = {}
    }

    for _, wheel in ipairs(MCRB.Wheels) do
        local slots = {}
        for i = 1, MCRB.MaxSlots do
            slots[i] = self:CleanSlot(wheel.Slots[i])
        end

        table.insert(data.Wheels, {
            Name = wheel.Name,
            SlotCount = wheel.SlotCount,
            Slots = slots
        })
    end

    file.Write(self.file, util.TableToJSON(data))
end

function MCRB:IsNameTaken(wheels, name, except)
    local wanted = MCRB:NormaliseName(name)

    for _, wheel in ipairs(wheels) do
        if wheel ~= except and MCRB:NormaliseName(wheel.Name) == wanted then
            return true
        end
    end

    return false
end

-- In-Game Radial Editor
MCRB.RadialEditor = MCRB.RadialEditor or {}

function MCRB.RadialEditor:NewPlaceholder()
    return {
        PrintName = "Empty Slot",
        BindType = MCRB.Binds[1],
        Action = MCRB.Actions[1],
        Command = "",
        SegmentFade = 0,
        BurstLength = 0.1
    }
end

function MCRB.RadialEditor:GetEditableWheel(wheel)
    local copy = {
        Name = wheel.Name,
        SlotCount = wheel.SlotCount,
        Slots = {}
    }

    for i = 1, MCRB.MaxSlots do
        if MCRB:IsEmptySlot(wheel.Slots[i]) then
            copy.Slots[i] = self:NewPlaceholder()
        else
            copy.Slots[i] = table.Copy(wheel.Slots[i])
        end
    end

    return copy
end

function MCRB.RadialEditor:GetEditingWheel()
    return self.editingWheels[self.editingMenu]
end

function MCRB.RadialEditor:SetEditingMenu(index)
    local count = #self.editingWheels

    if index > count then
        index = 1
    elseif index < 1 then
        index = count
    end

    self.editingMenu = index
    self.selectedSegment = nil
    self:BuildEditPanel()
    self:BuildWheelPanel()
end

function MCRB.RadialEditor:Open()
    if self.frame and IsValid(self.frame) then
        self.frame:Remove()
    end

    -- Create temporary editing copies of all wheels
    self.editingWheels = {}
    for i, wheel in ipairs(MCRB.Wheels) do
        self.editingWheels[i] = self:GetEditableWheel(wheel)
    end

    self.editingMenu = MCRB:GetLastWheel()
    self.lastWheelCopy = self.editingWheels[self.editingMenu]
    self.selectedSegment = nil
    self.dragFrom = nil
    self.dragging = false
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

    -- Wheel panel (right side, under the edit panel)
    self.wheelPanel = vgui.Create("DPanel", self.frame)
    self.wheelPanel:SetSize(300, 340)
    self.wheelPanel:SetPos(ScrW() - 320, 440)
    self.wheelPanel.Paint = function(pnl, w, h)
        draw.RoundedBox(8, 0, 0, w, h, Color(30, 30, 30, 240))
    end

    -- Instructions panel (top)
    self.instructPanel = vgui.Create("DPanel", self.frame)
    self.instructPanel:SetSize(600, 120)
    self.instructPanel:SetPos(20, 20)
    self.instructPanel.Paint = function(pnl, w, h)
        local wheel = self:GetEditingWheel()
        draw.RoundedBox(8, 0, 0, w, h, Color(30, 30, 30, 240))
        draw.SimpleText("Click a segment to edit it, drag it onto another to swap", "DermaLarge", 10, 10, Color(255, 255, 255))
        draw.SimpleText("Scroll mouse wheel to switch wheels (Current: " .. self.editingMenu .. ". " .. wheel.Name .. ")", "DermaDefault", 10, 40, Color(200, 200, 200))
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

    self:BuildWheelPanel()

    -- Handle mouse input
    self.radialPanel.OnMousePressed = function(pnl, keyCode)
        if keyCode == MOUSE_LEFT then
            self.dragFrom = self:GetSegmentFromMouse(ScrW() / 2, ScrH() / 2)
            self.dragStartX = self.mouseX
            self.dragStartY = self.mouseY
            self.dragging = false
            pnl:MouseCapture(true)
        end
    end

    self.radialPanel.OnMouseReleased = function(pnl, keyCode)
        if keyCode == MOUSE_LEFT then
            pnl:MouseCapture(false)
            self:HandleSegmentRelease()
        end
    end

    -- Track mouse movement
    self.frame.Think = function()
        local x, y = input.GetCursorPos()
        self.mouseX = x
        self.mouseY = y

        if self.dragFrom and not self.dragging then
            if math.abs(x - self.dragStartX) + math.abs(y - self.dragStartY) > 5 then
                self.dragging = true
            end
        end
    end

    -- Handle mouse wheel for wheel switching
    self.frame.OnMouseWheeled = function(pnl, delta)
        if delta > 0 then
            self:SetEditingMenu(self.editingMenu + 1)
        else
            self:SetEditingMenu(self.editingMenu - 1)
        end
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

    local segments = self:GetEditingWheel().SlotCount
    local arc = 360 / segments

    for i = 1, segments do
        local segmentAngle = MCRB:GetSlotAngle(i, segments)
        local angleDiff = math.abs(((angle - segmentAngle + 180 + 360) % 360) - 180)

        if angleDiff <= arc / 2 then
            return i
        end
    end

    return nil
end

function MCRB.RadialEditor:HandleSegmentRelease()
    local from = self.dragFrom
    local dragging = self.dragging

    self.dragFrom = nil
    self.dragging = false

    if not from then return end

    local target = self:GetSegmentFromMouse(ScrW() / 2, ScrH() / 2)

    if dragging then
        if not target or target == from then return end

        local slots = self:GetEditingWheel().Slots
        slots[from], slots[target] = slots[target], slots[from]
        self.selectedSegment = target
    else
        self.selectedSegment = from
    end

    self:BuildEditPanel()
end

local function RadiusSpoke(x, y, angle, rad)
    x = x + (math.cos(angle) * rad)
    y = y + (math.sin(angle) * rad)
    return x, y
end

function MCRB.RadialEditor:DrawSegmentLabel(text, x, y, boxColor, textColor)
    local ss = ScreenScale(1)

    surface.SetFont("mcrbRadialBinds16")
    local inf_w, inf_h = surface.GetTextSize(text)
    local tb_w = inf_w + (ss * 4)

    surface.SetDrawColor(boxColor)
    surface.DrawRect(x - (tb_w / 2), y - (ss * 0.5), tb_w, inf_h + (ss * 1))

    -- Draw text shadow
    surface.SetTextColor(0, 0, 0, 255)
    surface.SetFont("mcrbRadialBinds16Shadow")
    surface.SetTextPos(x - (inf_w / 2), y)
    surface.DrawText(text)

    -- Draw text
    surface.SetTextColor(textColor)
    surface.SetFont("mcrbRadialBinds16")
    surface.SetTextPos(x - (inf_w / 2), y)
    surface.DrawText(text)
end

function MCRB.RadialEditor:DrawRadialMenu(w, h)
    local centerX = w / 2
    local centerY = h / 2

    local wheel = self:GetEditingWheel()
    local segments = wheel.SlotCount

    local ss = ScreenScale(1)
    local rad = ss * 100

    local hoveredSegment = self:GetSegmentFromMouse(centerX, centerY)

    local col_base = MCRB:HexToColor(MCRB.Colour:GetString())
    local col_selected = MCRB:HexToColor(MCRB.SelectedColour:GetString())
    local col_fg = MCRB:HexToColor(MCRB.FontColour:GetString())
    local col_fg_h = MCRB:HexToColor(MCRB.FontSelectedColour:GetString())

    -- Draw segments
    for i = 1, segments do
        local angle = MCRB:GetSlotAngle(i, segments)
        local isHovered = (hoveredSegment == i)
        local isSelected = (self.selectedSegment == i)

        local bind = wheel.Slots[i]

        local size = rad * (isHovered and 1.1 or 1.0)
        local inf_x, inf_y = RadiusSpoke(centerX, centerY, math.rad(angle), size)

        if isSelected then
            -- Draw selection indicator circle
            local circleSize = ss * 8
            surface.SetDrawColor(col_selected.r, col_selected.g, col_selected.b, 255)
            surface.SetMaterial(MCRB.mat_ring)
            surface.DrawTexturedRect(inf_x - (circleSize / 2), inf_y - (circleSize / 2), circleSize, circleSize)
        end

        local boxColor = Color(col_base.r, col_base.g, col_base.b, 200)
        if isHovered then
            boxColor = Color(col_selected.r, col_selected.g, col_selected.b, 200)
        end

        local textColor = col_fg
        if isHovered or isSelected then
            textColor = col_fg_h
        end

        self:DrawSegmentLabel(bind.PrintName, inf_x, inf_y, boxColor, textColor)
    end

    -- Draw center circle
    local centerSize = ScreenScale(80)
    surface.SetDrawColor(50, 50, 50, 200)
    surface.SetMaterial(MCRB.mat_ring)
    surface.DrawTexturedRect(centerX - (centerSize / 2), centerY - (centerSize / 2), centerSize, centerSize)

    -- Draw the slot being dragged under the cursor
    if self.dragging and self.dragFrom then
        local bind = wheel.Slots[self.dragFrom]
        self:DrawSegmentLabel(bind.PrintName, self.mouseX, self.mouseY, Color(col_selected.r, col_selected.g, col_selected.b, 200), col_fg_h)
    end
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

        local wheel = self:GetEditingWheel()
        local bind = wheel.Slots[self.selectedSegment]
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
        typeCombo.OnSelect = function(pnl, index, value)
            bind.BindType = value
            MCRB.RadialEditor:BuildEditPanel()
        end
        yOffset = yOffset + 30

        -- Action
        local actionLabel = vgui.Create("DLabel", self.editPanel)
        actionLabel:SetPos(10, yOffset)
        actionLabel:SetSize(280, 20)
        actionLabel:SetText("Action:")
        actionLabel:SetTextColor(Color(255, 255, 255))
        yOffset = yOffset + 20

        local actionCombo = vgui.Create("DComboBox", self.editPanel)
        actionCombo:SetPos(10, yOffset)
        actionCombo:SetSize(280, 25)
        actionCombo:SetValue(bind.Action or MCRB.Actions[1])
        for _, action in pairs(MCRB.Actions) do
            actionCombo:AddChoice(action)
        end
        actionCombo.OnSelect = function(pnl, index, value)
            bind.Action = value
            MCRB.RadialEditor:BuildEditPanel()
        end
        yOffset = yOffset + 30

        if bind.Action == "Key" then
            local keyLabel = vgui.Create("DLabel", self.editPanel)
            keyLabel:SetPos(10, yOffset)
            keyLabel:SetSize(280, 20)
            keyLabel:SetText("Key (click, then press a key):")
            keyLabel:SetTextColor(Color(255, 255, 255))
            yOffset = yOffset + 20

            local keyBinder = vgui.Create("DBinder", self.editPanel)
            keyBinder:SetPos(10, yOffset)
            keyBinder:SetSize(280, 25)
            keyBinder:SetValue(bind.Key or BUTTON_CODE_NONE)
            keyBinder.OnChange = function(pnl, num)
                bind.Key = num
            end
            yOffset = yOffset + 30
        else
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
        end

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
            wheel.Slots[self.selectedSegment] = self:NewPlaceholder()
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

function MCRB.RadialEditor:RenameWheel(wheel, name)
    name = string.Trim(name)

    if name == "" then
        chat.AddText(Color(255, 0, 0), "[MCRB] A wheel needs a name.")
        return false
    end

    if MCRB:IsNameTaken(self.editingWheels, name, wheel) then
        chat.AddText(Color(255, 0, 0), "[MCRB] A wheel named \"" .. name .. "\" already exists.")
        return false
    end

    wheel.Name = name
    return true
end

function MCRB.RadialEditor:SetSlotCount(wheel, count)
    local selected = nil
    if self.selectedSegment then
        selected = wheel.Slots[self.selectedSegment]
    end

    while wheel.SlotCount > count do
        local empty = nil
        for i = wheel.SlotCount, 1, -1 do
            if MCRB:IsEmptySlot(wheel.Slots[i]) then
                empty = i
                break
            end
        end

        if empty then
            table.remove(wheel.Slots, empty)
            table.insert(wheel.Slots, self:NewPlaceholder())
        end

        wheel.SlotCount = wheel.SlotCount - 1
    end

    wheel.SlotCount = count

    if selected then
        local index = table.KeyFromValue(wheel.Slots, selected)
        if index and index <= count then
            self.selectedSegment = index
        else
            self.selectedSegment = nil
        end
        self:BuildEditPanel()
    end
end

function MCRB.RadialEditor:BuildWheelPanel()
    if not IsValid(self.wheelPanel) then return end

    self.wheelPanel:Clear()

    local wheel = self:GetEditingWheel()
    local yOffset = 10

    local title = vgui.Create("DLabel", self.wheelPanel)
    title:SetPos(10, yOffset)
    title:SetSize(280, 30)
    title:SetFont("DermaLarge")
    title:SetText("Wheels")
    title:SetTextColor(Color(255, 255, 255))
    yOffset = yOffset + 40

    local wheelList = vgui.Create("DListView", self.wheelPanel)
    wheelList:SetPos(10, yOffset)
    wheelList:SetSize(280, 120)
    wheelList:SetMultiSelect(false)
    wheelList:AddColumn("Wheel")
    for i, w in ipairs(self.editingWheels) do
        local line = wheelList:AddLine(i .. ". " .. w.Name)
        if i == self.editingMenu then
            wheelList:SelectItem(line)
        end
    end
    wheelList.OnRowSelected = function(pnl, index, row)
        if index ~= self.editingMenu then
            self:SetEditingMenu(index)
        end
    end
    yOffset = yOffset + 130

    -- Wheel Name
    local nameLabel = vgui.Create("DLabel", self.wheelPanel)
    nameLabel:SetPos(10, yOffset)
    nameLabel:SetSize(280, 20)
    nameLabel:SetText("Wheel Name (press Enter to rename):")
    nameLabel:SetTextColor(Color(255, 255, 255))
    yOffset = yOffset + 20

    local nameEntry = vgui.Create("DTextEntry", self.wheelPanel)
    nameEntry:SetPos(10, yOffset)
    nameEntry:SetSize(280, 25)
    nameEntry:SetText(wheel.Name)
    nameEntry.OnEnter = function(pnl)
        if self:RenameWheel(wheel, pnl:GetValue()) then
            self:BuildWheelPanel()
        else
            pnl:SetText(wheel.Name)
        end
    end
    yOffset = yOffset + 30

    -- Slot count
    local slotSlider = vgui.Create("DNumSlider", self.wheelPanel)
    slotSlider:SetPos(10, yOffset)
    slotSlider:SetSize(280, 25)
    slotSlider:SetText("Slots")
    slotSlider:SetMin(MCRB.MinSlots)
    slotSlider:SetMax(MCRB.MaxSlots)
    slotSlider:SetDecimals(0)
    slotSlider:SetValue(wheel.SlotCount)
    slotSlider.Label:SetTextColor(Color(255, 255, 255))
    slotSlider.OnValueChanged = function(pnl, value)
        self:SetSlotCount(wheel, math.Clamp(math.Round(value), MCRB.MinSlots, MCRB.MaxSlots))
    end
    yOffset = yOffset + 35

    -- Add / Delete
    local addBtn = vgui.Create("DButton", self.wheelPanel)
    addBtn:SetPos(10, yOffset)
    addBtn:SetSize(135, 30)
    addBtn:SetText("Add Wheel")
    addBtn.DoClick = function()
        local n = #self.editingWheels + 1
        while MCRB:IsNameTaken(self.editingWheels, "Wheel" .. n) do
            n = n + 1
        end

        table.insert(self.editingWheels, self:GetEditableWheel(MCRB:NewWheel("Wheel" .. n)))
        self:SetEditingMenu(#self.editingWheels)
    end

    local deleteBtn = vgui.Create("DButton", self.wheelPanel)
    deleteBtn:SetPos(155, yOffset)
    deleteBtn:SetSize(135, 30)
    deleteBtn:SetText("Delete Wheel")
    deleteBtn:SetEnabled(#self.editingWheels > 1)
    deleteBtn.DoClick = function()
        Derma_Query("Delete wheel \"" .. wheel.Name .. "\"?", "Delete Wheel",
            "Delete", function()
                table.RemoveByValue(self.editingWheels, wheel)
                self:SetEditingMenu(math.min(self.editingMenu, #self.editingWheels))
            end,
            "Cancel")
    end
end

function MCRB.RadialEditor:Close()
    if self.frame and IsValid(self.frame) then
        -- Apply changes from editing copy to actual wheels, turning empty slots back into gaps
        MCRB.Wheels = {}
        for _, wheel in ipairs(self.editingWheels) do
            local slots = {}
            for i = 1, MCRB.MaxSlots do
                slots[i] = MCRB.DataManager:CleanSlot(wheel.Slots[i])
                if slots[i] then
                    slots[i].BindToggle = wheel.Slots[i].BindToggle
                end
            end

            wheel.Slots = slots
            table.insert(MCRB.Wheels, wheel)
        end

        if table.HasValue(MCRB.Wheels, self.lastWheelCopy) then
            MCRB.LastWheel = self.lastWheelCopy.Name
        else
            MCRB.LastWheel = MCRB.Wheels[1].Name
        end

        MCRB.SelectedMenu = math.min(MCRB.SelectedMenu, #MCRB.Wheels)
        MCRB.Hovered = nil
        MCRB.SelectedBind = nil
        MCRB.HeldBind = nil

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
