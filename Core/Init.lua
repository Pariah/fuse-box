-- Fuse Box: named sets of addons. This file: saved settings, events, the slash command.
-- FuseBoxDB, shared by every character:
--   sets   list of { name, on = { [addon] = true }, seen = { [addon] = true } }; an installed addon missing from seen is
--          "unsorted" in that set: nobody has decided about it there yet
--   pins   { [addon] = true }, always on, on top of F.LOCKED
--   opts   see DEFAULTS
--   mem    { [addon] = { kb, time } }, the last measurement
--   last   { [character GUID] = { from, to, state = { [addon] = bool } } }, what was on before the last switch
local ADDON, F = ...

F.name = ADDON
F.version = C_AddOns.GetAddOnMetadata(ADDON, "Version") or "?"
F.LOCKED = { Xlibris = true, [ADDON] = true }

local DEFAULTS = {
    scope = "me",     -- "me" | "all": who a switch changes
    combat = "block", -- "block" | "warn"
    inst = "warn",    -- "block" | "warn" | "allow"
    fresh = "leave",  -- "leave" | "on" | "off": unsorted addons
    needs = true,     -- ticking an addon ticks what it needs
    open = true,      -- measure when the Memory page opens
}

function F.Opt(key) return F.db.opts[key] end
function F.SetOpt(key, value)
    F.db.opts[key] = value
    F.Changed()
end

-- Something the window shows has changed. UI/Window.lua fills in F.Rebuild.
function F.Changed() if F.Rebuild then F.Rebuild() end end

local function LoadDB()
    FuseBoxDB = type(FuseBoxDB) == "table" and FuseBoxDB or {}
    local db = FuseBoxDB
    for _, k in ipairs({ "pins", "opts", "mem", "last" }) do
        if type(db[k]) ~= "table" then db[k] = {} end
    end
    for k, v in pairs(DEFAULTS) do if db.opts[k] == nil then db.opts[k] = v end end
    F.db = db
end

--------------------------------------------------------------------------------
-- Where the player is. PLAYER_REGEN_DISABLED fires just before InCombatLockdown() turns true, hence the flag.
--------------------------------------------------------------------------------
local fighting = false
function F.InCombat() return fighting or InCombatLockdown() end
function F.InInstance() return (IsInInstance()) and true or false end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:SetScript("OnEvent", function(self, event, name)
    if event == "ADDON_LOADED" then
        if name ~= ADDON then return end
        self:UnregisterEvent("ADDON_LOADED")
        LoadDB()
    elseif event == "PLAYER_LOGIN" then
        F.ReadFailures()
        if type(F.db.sets) ~= "table" then
            F.db.sets = {}
            for _, set in ipairs({ "Raiding", "Leveling", "Gold" }) do F.NewSet(set) end
        end
    else
        if event == "PLAYER_REGEN_DISABLED" then fighting = true elseif event == "PLAYER_REGEN_ENABLED" then fighting = false end
        F.Changed()
    end
end)

SLASH_FUSEBOX1, SLASH_FUSEBOX2 = "/fuse", "/fusebox"
SlashCmdList.FUSEBOX = function() F.Toggle() end
