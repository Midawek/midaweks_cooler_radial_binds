-- hi

local files = {
    "mrb_main.lua",
    "mcrb_menu.lua",
    "mrb_debug.lua",
    "mrb_keys.lua"
}

if SERVER then
    for _, x in pairs(files) do
        AddCSLuaFile("midaweksRadialBinds/" .. x)
        print("[MCRB] AddedCSLuaFile " .. x)
    end

    include("midaweksRadialBinds/mrb_keys.lua")
end

if CLIENT then
    for _, x in pairs(files) do
        include("midaweksRadialBinds/" .. x)
        print("[MCRB] Included " .. x)
    end
end
