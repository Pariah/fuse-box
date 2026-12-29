-- The installed addons, read once: the client can't gain addons while it runs.
--   F.Addons() -> list of { key, title, lod }, A to Z by title       F.Get(key) -> one of them, or nil
--   F.Needs(key) -> every addon it needs, directly or through another, installed or not
--   F.Title(key), F.IsOn(key) (this character), F.Loaded(key)
--   F.Failure(key) -> why it didn't load this session although it was on, or nil
local _, F = ...

local list, byKey, byLower

-- Titles carry colour codes, textures and atlases.
local function Plain(s)
    s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:]*:", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("|A.-|a", "")
    return strtrim(s)
end

local function Read()
    list, byKey, byLower = {}, {}, {}
    for i = 1, C_AddOns.GetNumAddOns() do
        local key, title = C_AddOns.GetAddOnInfo(i)
        title = Plain(title or "")
        local a = { key = key, title = title ~= "" and title or key, lod = C_AddOns.IsAddOnLoadOnDemand(i),
            direct = { C_AddOns.GetAddOnDependencies(i) } }
        list[#list + 1], byKey[key], byLower[key:lower()] = a, a, key
    end
    table.sort(list, function(a, b)
        local x, y = a.title:lower(), b.title:lower()
        if x ~= y then return x < y end
        return a.key < b.key
    end)
end

function F.Addons()
    if not list then Read() end
    return list
end

function F.Get(key)
    if not list then Read() end
    return byKey[key]
end

function F.Title(key)
    local a = F.Get(key)
    return a and a.title or key
end

-- TOCs may spell a folder's name in another case. Blizzard's own addons aren't in the list and are always there.
local function Resolve(dep)
    if byLower[dep:lower()] then return byLower[dep:lower()] end
    if C_AddOns.DoesAddOnExist(dep) then return nil end
    return dep
end

function F.Needs(key)
    local a = F.Get(key)
    if not a then return {} end
    if not a.needs then
        local out, seen = {}, { [key] = true }
        local function Walk(x)
            for _, dep in ipairs(x.direct) do
                local d = Resolve(dep)
                if d and not seen[d] then
                    seen[d] = true
                    out[#out + 1] = d
                    if byKey[d] then Walk(byKey[d]) end
                end
            end
        end
        Walk(a)
        a.needs = out
    end
    return a.needs
end

function F.Me() return UnitGUID("player") end
function F.IsOn(key) return C_AddOns.GetAddOnEnableState(key, F.Me()) > 0 end
function F.Loaded(key) return (select(2, C_AddOns.IsAddOnLoaded(key))) and true or false end

-- Taken at login, before any switch is touched. A need that was off isn't kept: every plan works that out itself.
local OWN_FAULT = { DISABLED = true, DEP_DISABLED = true, DEMAND_LOADED = true, DEP_DEMAND_LOADED = true }
local failed = {}
function F.ReadFailures()
    for _, a in ipairs(F.Addons()) do
        if not a.lod and F.IsOn(a.key) and not F.Loaded(a.key) then
            local _, reason = C_AddOns.IsAddOnLoadable(a.key, F.Me())
            if not OWN_FAULT[reason or ""] then
                local text = reason and reason ~= "" and (_G["ADDON_" .. reason] or reason)
                failed[a.key] = text or "the game gives no reason"
            end
        end
    end
end
function F.Failure(key) return failed[key] end
