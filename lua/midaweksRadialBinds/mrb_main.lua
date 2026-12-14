-- MIDAWEK'S COOLER RADIAL BINDS
if SERVER then return end
MCRB = MCRB or {}

MCRB.Binds = {
    "Command", "Bind", "Toggle", "Instant", "Falling Edge", "Burst", "Dual Edge"
    --[[
    Command - when selected, pressing the bind key will activate this one.
    Bind - when selected, pressing the bind key will use it with + and -
    Toggle - when selected, pressing the bind key will toggle + and -
    Instant - when selected, this command will trigger instantly. It will then act like CMD.
    Falling Edge - command triggers on falling edge
    Burst - command triggers for X seconds
    Dual Edge - command triggers on rising and falling edge
    ]]
}

MCRB.Actions = { "Command", "Key" }

MCRB.MinSlots = 2
MCRB.MaxSlots = 12
MCRB.DefaultSlots = 6

function MCRB:NewWheel(name)
    local slots = {}
    for i = 1, MCRB.MaxSlots do
        slots[i] = false
    end

    return {
        Name = name,
        SlotCount = MCRB.DefaultSlots,
        Slots = slots
    }
end

function MCRB:DefaultWheels()
    return {
        MCRB:NewWheel("Wheel1"),
        MCRB:NewWheel("Wheel2"),
        MCRB:NewWheel("Wheel3")
    }
end

MCRB.Wheels = MCRB.Wheels or MCRB:DefaultWheels()
MCRB.LastWheel = MCRB.LastWheel or "Wheel1"

MCRB.SelectedMenu = 1
MCRB.Hovered = nil
MCRB.SelectedBind = nil
MCRB.HeldBind = nil

MCRB.Open = false
MCRB.Fade = 0

MCRB.MouseAng = 0
MCRB.MouseRad = 0


MCRB.Colour = CreateConVar("mcrb_colour", "000000", 128, "The colour of the radial binds")
MCRB.SelectedColour = CreateConVar("mcrb_selected_colour", "FFFFFF", 128, "The colour of radial bind when selected")
MCRB.FontColour = CreateConVar("mcrb_font_colour", "FFFFFF", 128, "The colour of the radial binds")
MCRB.FontSelectedColour = CreateConVar("mcrb_font_selected_colour", "2F2F2F", 128, "The colour of the radial binds")
MCRB.Font = CreateConVar("mcrb_font", "Bahnschrift", 128, "The font used in radial binds")

function MCRB:CreateFonts()
    surface.CreateFont("mcrbRadialBinds16", {
        font = MCRB.Font:GetString(),
        size = ScreenScale(16),
        weight = 0,
        antialias = true,
        extended = true, -- Required for non-latin fonts
    })

    surface.CreateFont("mcrbRadialBinds16Shadow", {
        font = MCRB.Font:GetString(),
        size = ScreenScale(16),
        blursize = 5,
        weight = 0,
        antialias = true,
        extended = true, -- Required for non-latin fonts
    })
end

MCRB:CreateFonts()

cvars.AddChangeCallback("mcrb_font", function(convar_name, value_old, value_new)
    MCRB:CreateFonts()
end)

cvars.AddChangeCallback("mcrb_colour", function(convar_name, value_old, value_new)
    chat.AddText(Color(0, 255, 0), "[MCRB] Color updated to: " .. value_new)
end)

cvars.AddChangeCallback("mcrb_selected_colour", function(convar_name, value_old, value_new)
    chat.AddText(Color(0, 255, 0), "[MCRB] Selected color updated to: " .. value_new)
end)

cvars.AddChangeCallback("mcrb_font_colour", function(convar_name, value_old, value_new)
    chat.AddText(Color(0, 255, 0), "[MCRB] Font color updated to: " .. value_new)
end)

cvars.AddChangeCallback("mcrb_font_selected_colour", function(convar_name, value_old, value_new)
    chat.AddText(Color(0, 255, 0), "[MCRB] Selected font color updated to: " .. value_new)
end)


local function RadiusSpoke(x, y, angle, rad)
    x = x + (math.cos(angle) * rad)
    y = y + (math.sin(angle) * rad)

    return x, y
end
MCRB.mat_ring = Material("sgm/playercircle")
MCRB.segmentfadetime = 0.25
MCRB.fadetime = 0.1

function MCRB:HexToColor(hex)
    hex = hex:gsub("#", "")

    if string.len(hex) == 6 then
        return Color(
            tonumber("0x" .. string.sub(hex, 1, 2)),
            tonumber("0x" .. string.sub(hex, 3, 4)),
            tonumber("0x" .. string.sub(hex, 5, 6)),
            255
        )
    end

    return Color(255, 255, 255, 255)
end

function MCRB:IsEmptySlot(bind)
    if ! bind then return true end

    if bind.Action == "Key" then
        return ! bind.Key or bind.Key <= BUTTON_CODE_NONE
    end

    return ! bind.Command or string.Trim(bind.Command) == ""
end

function MCRB:NormaliseName(name)
    return string.lower(string.Trim(string.gsub(name, "%s+", " ")))
end

function MCRB:FindWheel(name)
    local wanted = MCRB:NormaliseName(name)

    for i, wheel in ipairs(MCRB.Wheels) do
        if MCRB:NormaliseName(wheel.Name) == wanted then
            return i
        end
    end
end

function MCRB:GetLastWheel()
    return MCRB:FindWheel(MCRB.LastWheel) or 1
end

function MCRB:FindWheelFromArgs(args)
    if #args == 0 then
        return MCRB:GetLastWheel()
    end

    local index = MCRB:FindWheel(table.concat(args, " "))
    if index then return index end

    -- keys bound to +commands get their key code appended as the last argument
    if tonumber(args[#args]) then
        if #args == 1 then
            return MCRB:GetLastWheel()
        end

        return MCRB:FindWheel(table.concat(args, " ", 1, #args - 1))
    end
end

function MCRB:SetWheel(index)
    local wheel = MCRB.Wheels[index]
    if ! wheel then return end

    MCRB.SelectedMenu = index
    MCRB:UpdateHovered()

    if MCRB.LastWheel != wheel.Name then
        MCRB.LastWheel = wheel.Name
        MCRB:Save()
    end
end

function MCRB:OpenWheel(index)
    if ! MCRB.Wheels[index] then return end

    MCRB:SetWheel(index)
    MCRB.Open = true
end

function MCRB:CycleWheel(step)
    if ! MCRB.Open then return end

    local count = #MCRB.Wheels
    if count == 0 then return end

    local index = MCRB.SelectedMenu + step
    if index > count then
        index = 1
    elseif index < 1 then
        index = count
    end

    MCRB:SetWheel(index)
end

function MCRB:GetSlotAngle(i, count)
    return (i * (360 / count)) - 90
end

function MCRB:UpdateHovered()
    local wheel = MCRB.Wheels[MCRB.SelectedMenu]

    MCRB.Hovered = nil

    if ! wheel or MCRB.MouseRad == 0 then return end

    local count = wheel.SlotCount
    local arc = 360 / count

    for i = 1, count do
        local d = (MCRB.MouseAng - MCRB:GetSlotAngle(i, count) + 180 + 360) % 360 - 180

        if math.abs(d) <= arc / 2 then
            local bind = wheel.Slots[i]

            if ! MCRB:IsEmptySlot(bind) then
                MCRB.Hovered = bind
                MCRB.SelectedBind = bind
            end

            return
        end
    end
end

hook.Add("HUDPaint", "MCRB_HUD", function()
    local wheel = MCRB.Wheels[MCRB.SelectedMenu]

    if ! wheel then return end

    if MCRB.Open then
        MCRB.Fade = math.Approach(MCRB.Fade, 1, FrameTime() / MCRB.fadetime)
    else
        MCRB.Fade = math.Approach(MCRB.Fade, 0, FrameTime() / MCRB.fadetime)
    end

    local a = MCRB.Fade * 255

    if a <= 0 then return end

    local ss = ScreenScale(1)

    local col_base = MCRB:HexToColor(MCRB.Colour:GetString())
    local col_selected = MCRB:HexToColor(MCRB.SelectedColour:GetString())

    local col_fg = MCRB:HexToColor(MCRB.FontColour:GetString())
    local col_fg_h = MCRB:HexToColor(MCRB.FontSelectedColour:GetString())

    local segments = wheel.SlotCount

    local x = ScrW() / 2
    local y = ScrH() / 2

    local rad = ss * 100

    for i = 1, segments do
        local bind = wheel.Slots[i]

        if MCRB:IsEmptySlot(bind) then continue end

        local angle = MCRB:GetSlotAngle(i, segments)

        local selected = MCRB.Hovered == bind

        bind.SegmentFade = bind.SegmentFade or 0

        local size = rad * (1 + (bind.SegmentFade * 0.1))

        local inf_x, inf_y = RadiusSpoke(x, y, math.rad(angle), size)

        if selected then
            bind.SegmentFade = math.Approach(bind.SegmentFade, 1,
                FrameTime() / MCRB.segmentfadetime)
        else
            bind.SegmentFade = math.Approach(bind.SegmentFade, 0,
                FrameTime() / MCRB.segmentfadetime)
        end

        surface.SetFont("mcrbRadialBinds16")
        local inf_w, inf_h = surface.GetTextSize(bind.PrintName)

        local tb_w = inf_w + (ss * 4)


        if selected then
            surface.SetDrawColor(col_selected.r, col_selected.g, col_selected.b, a * 0.5)
        else
            surface.SetDrawColor(col_base.r, col_base.g, col_base.b, a * 0.8)
        end
        surface.DrawRect(inf_x - (tb_w / 2), inf_y - (ss * 0.5), tb_w, inf_h + (ss * 1))

        surface.SetTextColor(0, 0, 0, a)
        surface.SetFont("mcrbRadialBinds16Shadow")
        surface.SetTextPos(inf_x - (inf_w / 2), inf_y)
        surface.DrawText(bind.PrintName)

        if selected then
            surface.SetTextColor(col_fg_h)
        else
            surface.SetTextColor(col_fg)
        end
        surface.SetFont("mcrbRadialBinds16")
        surface.SetTextPos(inf_x - (inf_w / 2), inf_y)
        surface.DrawText(bind.PrintName)
    end

    surface.SetFont("mcrbRadialBinds16")
    local name_w, name_h = surface.GetTextSize(wheel.Name)

    surface.SetTextColor(0, 0, 0, a)
    surface.SetFont("mcrbRadialBinds16Shadow")
    surface.SetTextPos(x - (name_w / 2), y - (name_h / 2))
    surface.DrawText(wheel.Name)

    surface.SetTextColor(col_fg.r, col_fg.g, col_fg.b, a)
    surface.SetFont("mcrbRadialBinds16")
    surface.SetTextPos(x - (name_w / 2), y - (name_h / 2))
    surface.DrawText(wheel.Name)

    local pick_x, pick_y = RadiusSpoke(x, y, math.rad(MCRB.MouseAng), MCRB.MouseRad)
    local pick_s = ss * 8
    surface.SetMaterial(MCRB.mat_ring)
    surface.SetDrawColor(255, 255, 255, a)
    surface.DrawTexturedRect(pick_x - (pick_s / 2), pick_y - (pick_s / 2), pick_s, pick_s)
end)

function MCRB:Tap(bind)
    if bind.Action == "Key" then
        MCRB:KeyTap(bind.Key)
    else
        LocalPlayer():ConCommand(bind.Command)
    end
end

function MCRB:Press(bind)
    if bind.Action == "Key" then
        MCRB:KeyDown(bind.Key)
    else
        LocalPlayer():ConCommand("+" .. bind.Command)
    end
end

function MCRB:Release(bind)
    if bind.Action == "Key" then
        MCRB:KeyUp(bind.Key)
    else
        LocalPlayer():ConCommand("-" .. bind.Command)
    end
end

local function closeWheel()
    MCRB.Open = false

    local bind = MCRB.Hovered
    if bind and bind.BindType == "Instant" then
        MCRB:Tap(bind)
    end
end

concommand.Add("+mcrb_wheel", function(ply, cmd, args)
    local index = MCRB:FindWheelFromArgs(args)

    if ! index then
        chat.AddText(Color(255, 0, 0), "[MCRB] No wheel named \"" .. table.concat(args, " ") .. "\".")
        return
    end

    MCRB:OpenWheel(index)
end)

concommand.Add("-mcrb_wheel", closeWheel)

concommand.Add("+arc_radial_menu", function(ply, cmd, args)
    MCRB:OpenWheel(1)
end)

concommand.Add("-arc_radial_menu", closeWheel)

concommand.Add("+arc_radial_menu_2", function(ply, cmd, args)
    MCRB:OpenWheel(2)
end)

concommand.Add("-arc_radial_menu_2", closeWheel)

concommand.Add("+arc_radial_menu_3", function(ply, cmd, args)
    MCRB:OpenWheel(3)
end)

concommand.Add("-arc_radial_menu_3", closeWheel)

concommand.Add("mcrb_wheel_next", function()
    MCRB:CycleWheel(1)
end)

concommand.Add("mcrb_wheel_prev", function()
    MCRB:CycleWheel(-1)
end)

hook.Add("InputMouseApply", "MCRB_Mouse", function(cmd, x, y, ang)
    if ! MCRB.Open then return end

    if math.abs(x) + math.abs(y) <= 0 then return end

    cmd:SetMouseX(0)
    cmd:SetMouseY(0)

    local mousex = math.cos(math.rad(MCRB.MouseAng)) * MCRB.MouseRad
    local mousey = math.sin(math.rad(MCRB.MouseAng)) * MCRB.MouseRad

    mousex = mousex + x
    mousey = mousey + y

    local newang = math.deg(math.atan2(mousey, mousex))
    local newrad = math.sqrt(math.pow(mousex, 2) + math.pow(mousey, 2))
    -- local newrad = Vector(mousex, mousey):Length()

    newrad = math.min(newrad, ScreenScale(100))

    MCRB.MouseRad = newrad
    MCRB.MouseAng = newang

    MCRB:UpdateHovered()

    -- MCRB.SelectAngle = math.NormalizeAngle(MCRB.SelectAngle)

    return true
end)

hook.Add("PlayerBindPress", "MCRB_Scroll", function(ply, bind, pressed)
    if ! MCRB.Open then return end

    if bind == "invnext" then
        MCRB:CycleWheel(1)
        return true
    elseif bind == "invprev" then
        MCRB:CycleWheel(-1)
        return true
    end
end)
-- Commands for actual binds
local function bindPressed()
    local selection = MCRB.SelectedBind

    if ! selection then return end

    if selection.BindType == "Command" or selection.BindType == "Instant" then
        MCRB:Tap(selection)
    elseif selection.BindType == "Toggle" then
        selection.BindToggle = selection.BindToggle or false

        if selection.BindToggle then
            MCRB:Release(selection)
        else
            MCRB:Press(selection)
        end

        selection.BindToggle = ! selection.BindToggle
    elseif selection.BindType == "Bind" then
        MCRB:Press(selection)
        MCRB.HeldBind = selection
    elseif selection.BindType == "Dual Edge" then
        MCRB:Tap(selection)
    elseif selection.BindType == "Burst" then
        MCRB:Press(selection)

        timer.Simple(selection.BurstLength or 0.1, function()
            MCRB:Release(selection)
        end)
    end
end

local function bindReleased()
    local held = MCRB.HeldBind

    if held then
        MCRB:Release(held)
        MCRB.HeldBind = nil
    end

    local selection = MCRB.SelectedBind

    if ! selection then return end

    if selection.BindType == "Falling Edge" then
        MCRB:Tap(selection)
    elseif selection.BindType == "Dual Edge" then
        MCRB:Tap(selection)
    end
end

concommand.Add("+mcrb_bind", bindPressed)
concommand.Add("-mcrb_bind", bindReleased)
concommand.Add("+arc_radial_bind", bindPressed)
concommand.Add("-arc_radial_bind", bindReleased)

concommand.Add("mcrb_customize", function()
    MCRB:OpenMenu()
end)

concommand.Add("mcrb_import_data", function()
    MCRB:Load()
    chat.AddText(Color(0, 255, 0), "[MCRB] Data loaded from file.")
end)

concommand.Add("mcrb_import_legacy_data", function()
    if MCRB.DataManager:LoadLegacy() then
        MCRB:Save()
        chat.AddText(Color(0, 255, 0), "[MCRB] Legacy files imported and converted to new format!")
    else
        chat.AddText(Color(255, 0, 0), "[MCRB] No legacy files found to import.")
    end
end)
