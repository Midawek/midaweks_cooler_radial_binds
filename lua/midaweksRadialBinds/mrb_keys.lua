MCRB = MCRB or {}

MCRB.TapLength = 0.1

if SERVER then
    util.AddNetworkString("mcrb_key")

    net.Receive("mcrb_key", function(len, ply)
        if not IsValid(ply) then return end

        local now = CurTime()
        if (ply.MCRBKeyReset or 0) < now then
            ply.MCRBKeyReset = now + 1
            ply.MCRBKeyCount = 0
        end

        ply.MCRBKeyCount = ply.MCRBKeyCount + 1
        if ply.MCRBKeyCount > 30 then return end

        local key = net.ReadUInt(8)
        local down = net.ReadBool()

        if key <= BUTTON_CODE_NONE or key >= BUTTON_CODE_COUNT then return end

        if down then
            hook.Run("PlayerButtonDown", ply, key)
        else
            hook.Run("PlayerButtonUp", ply, key)
        end
    end)
end

if CLIENT then
    MCRB.HeldKeys = MCRB.HeldKeys or {}

    MCRB.RealIsKeyDown = MCRB.RealIsKeyDown or input.IsKeyDown
    MCRB.RealIsButtonDown = MCRB.RealIsButtonDown or input.IsButtonDown

    function input.IsKeyDown(key)
        if MCRB.HeldKeys[key] then
            return true
        end
        return MCRB.RealIsKeyDown(key)
    end

    function input.IsButtonDown(key)
        if MCRB.HeldKeys[key] then
            return true
        end
        return MCRB.RealIsButtonDown(key)
    end

    local function sendKey(key, down)
        -- only exists when the addon is installed on the server too
        if util.NetworkStringToID("mcrb_key") == 0 then return end

        net.Start("mcrb_key")
        net.WriteUInt(key, 8)
        net.WriteBool(down)
        net.SendToServer()
    end

    function MCRB:KeyDown(key)
        if not key or key <= BUTTON_CODE_NONE or key >= BUTTON_CODE_COUNT then return end
        if self.HeldKeys[key] then return end

        self.HeldKeys[key] = true
        hook.Run("PlayerButtonDown", LocalPlayer(), key)
        sendKey(key, true)
    end

    function MCRB:KeyUp(key)
        if not self.HeldKeys[key] then return end

        self.HeldKeys[key] = nil
        hook.Run("PlayerButtonUp", LocalPlayer(), key)
        sendKey(key, false)
    end

    function MCRB:KeyTap(key)
        if self.HeldKeys[key] then return end

        self:KeyDown(key)
        timer.Simple(self.TapLength, function()
            MCRB:KeyUp(key)
        end)
    end
end
