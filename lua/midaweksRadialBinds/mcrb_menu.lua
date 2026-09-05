-- MCRB Menu System - Modular Rewrite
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
        local serial = util.TableToJSON(MCRB.Radials[i])
        file.Write(self.newFiles[i], serial)
    end
end

MCRB.HelpContent = MCRB.HelpContent or {}

MCRB.HelpContent.entries = {
    ["QUICKSTART"] = [[
Quickstart:
HANDY THREE STEP GUIDE FOR IDIOTS

1. Do the following commands:
    bind n +arc_radial_menu
    bind m +arc_radial_bind

    (n and m can be substituted for any key you like, such as "bind j +arc_radial_menu")

2. Click "Create New" under Menu 1 on this screen. Fill in the options. OMIT + AND - FROM THE COMMAND!

3. Hold N and use your mouse to select the bind you just created. Press M to execute it.
    ]],

    ["Using Binds"] = [[
Using Binds:
This is an explanation of how to use the binds you've created.

Bind +arc_radial_menu, +arc_radial_menu_2, and +arc_radial_menu_3 to access your binds.
These correspond to your three menus.

Hold the key you bound to select a bind.

Bind +arc_radial_bind to execute the bind you've selected. The way it will be executed depends on the bind type that has been assigned to it.
    ]],

    ["Bind Types"] = [[
Bind Types:
This is an explanation of the ways you can set your binds to work.
Bind type can be selected with the "Bind Type" option when customizing a bind.

Command: Pressing the bind key will trigger the command.
Bind: Pressing the bind key will trigger +command. Releasing will trigger -command.
Toggle: Pressing the bind key will alternate between triggering +command and -command.
Instant: Selecting the bind in the radial menu will instantly activate the command.
Falling Edge: Releasing the bind key will trigger the command.
Burst: The bind will immediately activate +command, then turn it off with -command after the designated time.
Dual Edge: Both pressing and releasing the bind key will trigger the command.]],

    ["Tips and Tricks"] = [[
Tips and Tricks:
This guide will help you to use your radial binds to their full potential.

    - Get creative! Almost any console commands work!
    - You can give commands arguments, like "say Sometimes I dream about cheese".
    - This mod works with ANY other mod! The possibilities are endless.
    - You can use Radial Binds to trigger alias macros.
    - Need more space? Bind the commands +arc_radial_menu_2 and +arc_radial_menu_3 to access Menu 2 and 3.
    - Binds are saved to your /data file. You can share your bind settings with other people by giving them the file named "arcticradialbinds.json".
    - Saving occurs when you close your customization menu.
    - You can share your menus with friends! Look for "arcticradialbinds" in your /data folder. There is one for each of your three menus.
    ]]
}

MCRB.UIComponents = MCRB.UIComponents or {}

function MCRB.UIComponents:CreateLabel(parent, text, dock)
    dock = dock or TOP
    local label = vgui.Create("DLabel", parent)
    label:Dock(dock)
    label:DockMargin(2, 2, 2, 2)
    label:SetText(text)
    label:SetTextColor(Color(0, 0, 0))
    return label
end

function MCRB.UIComponents:CreateTextEntry(parent, defaultText, onChange, dock)
    dock = dock or TOP
    local entry = vgui.Create("DTextEntry", parent)
    entry:Dock(dock)
    entry:DockMargin(2, 2, 2, 2)
    entry:SetText(defaultText or "")

    if onChange then
        entry.OnChange = function(self)
            onChange(self:GetValue())
        end
    end

    return entry
end

function MCRB.UIComponents:CreateComboBox(parent, value, choices, onSelect, dock)
    dock = dock or TOP
    local combo = vgui.Create("DComboBox", parent)
    combo:Dock(dock)
    combo:DockMargin(2, 2, 2, 2)
    combo:SetValue(value)

    for _, choice in pairs(choices) do
        combo:AddChoice(choice, choice)
    end

    if onSelect then
        combo.OnSelect = function(self, index, value, data)
            onSelect(value, data)
        end
    end

    return combo
end

function MCRB.UIComponents:CreateButton(parent, text, onClick, dock)
    dock = dock or TOP
    local button = vgui.Create("DButton", parent)
    button:Dock(dock)
    button:DockMargin(2, 2, 2, 2)
    button:SetText(text)
    button:SetTextColor(Color(0, 0, 0))

    if onClick then
        button.DoClick = onClick
    end

    return button
end

function MCRB.UIComponents:CreateNumSlider(parent, label, min, max, decimals, defaultValue, dock)
    dock = dock or TOP
    local slider = vgui.Create("DNumSlider", parent)
    slider:Dock(dock)
    slider:DockMargin(2, 2, 2, 2)
    slider:SetText(label)
    slider:SetMin(min)
    slider:SetMax(max)
    slider:SetDecimals(decimals)
    slider:SetDefaultValue(defaultValue)
    return slider
end

MCRB.BindEditor = MCRB.BindEditor or {}

function MCRB.BindEditor:Initialize(editPanel)
    self.editPanel = editPanel
end

function MCRB.BindEditor:Clear()
    if self.editPanel and IsValid(self.editPanel) then
        self.editPanel:Clear()
    end
end

function MCRB.BindEditor:EditBind(menuIndex, bindIndex)
    self:Clear()

    local bindData = MCRB.Radials[menuIndex][bindIndex]
    if not bindData then return end

    MCRB.UIComponents:CreateLabel(self.editPanel, "Bind Name:")
    MCRB.UIComponents:CreateTextEntry(self.editPanel, bindData.PrintName or "Unnamed", function(value)
        bindData.PrintName = value
    end)

    MCRB.UIComponents:CreateLabel(self.editPanel, "Bind Type:")
    MCRB.UIComponents:CreateComboBox(
        self.editPanel,
        bindData.BindType or MCRB.Binds[1],
        MCRB.Binds,
        function(value, data)
            bindData.BindType = data
            self:EditBind(menuIndex, bindIndex)
        end
    )

    MCRB.UIComponents:CreateLabel(self.editPanel, "Command (Omit + or -):")
    MCRB.UIComponents:CreateTextEntry(self.editPanel, bindData.Command or "", function(value)
        bindData.Command = value
    end)

    if bindData.BindType == "Burst" then
        MCRB.UIComponents:CreateLabel(self.editPanel, "Burst Length (Seconds):")
        local slider = MCRB.UIComponents:CreateNumSlider(
            self.editPanel,
            "",
            0.1,
            600,
            1,
            bindData.BurstLength or 0.1
        )
        slider.OnValueChanged = function(self, value)
            bindData.BurstLength = value
        end
    end

    MCRB.UIComponents:CreateButton(self.editPanel, "Remove Bind", function()
        table.remove(MCRB.Radials[menuIndex], bindIndex)
        self:Clear()
        if MCRB.MenuSystem then
            MCRB.MenuSystem:RebuildBindList()
        end
    end)
end

function MCRB.BindEditor:ShowHelp(helpKey)
    self:Clear()

    local text = MCRB.HelpContent.entries[helpKey]
    if not text then return end

    local display = vgui.Create("DLabel", self.editPanel)
    display:Dock(FILL)
    display:SetTextColor(Color(0, 0, 0))
    display:SetText("")

    display.Paint = function(self, w, h)
        local tline = ""
        local x = 0
        local y = 0
        surface.SetFont("DermaDefault")
        surface.SetTextColor(0, 0, 0)

        local newlined = string.Split(text, "\n")

        for _, line in pairs(newlined) do
            local words = string.Split(line, " ")

            for _, word in pairs(words) do
                local tx = surface.GetTextSize(word)

                if x + tx >= w then
                    surface.SetTextPos(0, y)
                    surface.DrawText(tline)
                    local _, ty = surface.GetTextSize(tline)
                    y = y + ty
                    tline = ""
                    x = 0
                end

                tline = tline .. word .. " "
                x = x + surface.GetTextSize(word .. " ")
            end

            surface.SetTextPos(0, y)
            surface.DrawText(tline)
            local _, ty = surface.GetTextSize(tline)
            y = y + ty
            tline = ""
            x = 0
        end
    end
end

MCRB.MenuSystem = MCRB.MenuSystem or {}

function MCRB.MenuSystem:Open()
    if self.frame and IsValid(self.frame) then
        self.frame:Remove()
    end

    self.frame = vgui.Create("DFrame")
    self.frame:SetSize(600, 350)
    self.frame:Center()
    self.frame:SetTitle("Arctic's Radial Binds")
    self.frame:MakePopup()

    self.frame.OnRemove = function()
        MCRB.DataManager:Save()
    end

    self:BuildLayout()
end

function MCRB.MenuSystem:BuildLayout()
    self.leftbar = vgui.Create("DCategoryList", self.frame)
    self.leftbar:SetSize(150, 350)
    self.leftbar:Dock(LEFT)
    self.leftbar:DockPadding(2, 2, 2, 2)

    self.editPanel = vgui.Create("DPanel", self.frame)
    self.editPanel:SetSize(440, 350)
    self.editPanel:Dock(RIGHT)
    self.editPanel:DockPadding(2, 2, 2, 2)

    MCRB.BindEditor:Initialize(self.editPanel)
    self:RebuildBindList()
end

function MCRB.MenuSystem:RebuildBindList()
    if not IsValid(self.leftbar) then return end

    self.leftbar:Clear()

    local helpCat = self.leftbar:Add("Help")
    for name, _ in pairs(MCRB.HelpContent.entries) do
        MCRB.UIComponents:CreateButton(helpCat, name, function()
            MCRB.BindEditor:ShowHelp(name)
        end)
    end

    for menuIndex = 1, 3 do
        local cat = self.leftbar:Add("Menu " .. menuIndex)
        local bindMenu = MCRB.Radials[menuIndex]

        for bindIndex, bind in pairs(bindMenu) do
            MCRB.UIComponents:CreateButton(cat, bind.PrintName or "Unnamed", function()
                MCRB.BindEditor:EditBind(menuIndex, bindIndex)
            end)
        end

        MCRB.UIComponents:CreateButton(cat, "Create New", function()
            local newBind = {
                PrintName = "New Bind",
                BindType = MCRB.Binds[1],
                Command = "",
                SegmentFade = 0,
                BurstLength = 0.1
            }

            table.insert(MCRB.Radials[menuIndex], newBind)
            self:RebuildBindList()
            MCRB.BindEditor:EditBind(menuIndex, #MCRB.Radials[menuIndex])
        end)
    end

    local utilityCat = self.leftbar:Add("Utility")
end

function MCRB.MenuSystem:Close()
    if self.frame and IsValid(self.frame) then
        self.frame:Close()
    end
end

function MCRB:OpenMenu()
    MCRB.MenuSystem:Open()
end

function MCRB:Save()
    MCRB.DataManager:Save()
end

function MCRB:Load()
    MCRB.DataManager:Load()
end

-- Auto-load on startup
MCRB:Load()
