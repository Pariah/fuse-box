-- Sets and pins. Everything here only edits FuseBoxDB; the game's own switches are Core/Switch.lua's.
local _, F = ...

function F.Sets() return F.db.sets end

function F.Pinned(key) return F.LOCKED[key] or F.db.pins[key] or false end

-- A name nobody else has: "Gold", "Gold 2", "Gold 3". Pipes would start an escape code.
function F.FreeName(name, skip)
    name = strtrim((name:gsub("|", "")))
    if name == "" then return nil end
    local try, n = name, 2
    local function Taken()
        for _, s in ipairs(F.db.sets) do
            if s ~= skip and s.name:lower() == try:lower() then return true end
        end
    end
    while Taken() do try, n = name .. " " .. n, n + 1 end
    return try
end

local function Copy(t)
    local out = {}
    for k, v in pairs(t) do out[k] = v end
    return out
end

local function Everything()
    local seen = {}
    for _, a in ipairs(F.Addons()) do seen[a.key] = true end
    return seen
end

local function Insert(set, at)
    table.insert(F.db.sets, at or #F.db.sets + 1, set)
    return set
end

function F.NewSet(name) return Insert({ name = F.FreeName(name), on = {}, seen = Everything() }) end

function F.SaveCurrent(name)
    local on = {}
    for _, a in ipairs(F.Addons()) do if F.IsOn(a.key) then on[a.key] = true end end
    return Insert({ name = F.FreeName(name), on = on, seen = Everything() })
end

function F.Index(set)
    for i, s in ipairs(F.db.sets) do if s == set then return i end end
end

function F.DuplicateSet(set)
    return Insert({ name = F.FreeName(set.name .. " copy"), on = Copy(set.on), seen = Copy(set.seen) }, F.Index(set) + 1)
end

function F.RenameSet(set, name)
    local free = F.FreeName(name, set)
    if free then set.name = free end
    return free ~= nil
end

function F.DeleteSet(set)
    local i = F.Index(set)
    if i then table.remove(F.db.sets, i) end
end

-- Installed, not pinned, and never decided in this set.
function F.Unsorted(set)
    local out = {}
    for _, a in ipairs(F.Addons()) do
        if not set.seen[a.key] and not F.Pinned(a.key) then out[#out + 1] = a.key end
    end
    return out
end

function F.LeaveOut(set) for _, key in ipairs(F.Unsorted(set)) do set.seen[key] = true end end

-- In the set, but its folder is gone.
function F.Gone(set)
    local out = {}
    for key in pairs(set.on) do if not F.Get(key) then out[#out + 1] = key end end
    table.sort(out)
    return out
end

function F.Forget(set) for _, key in ipairs(F.Gone(set)) do set.on[key] = nil end end

-- Adds an addon to a set (or pins it, with set nil). Returns the needs that weren't there yet, in or out of the option
-- to add them, and the ones that aren't installed.
function F.Add(set, key)
    local on = set and set.on or F.db.pins
    local lacking, missing = {}, {}
    for _, d in ipairs(F.Needs(key)) do
        if not F.Get(d) then missing[#missing + 1] = d
        elseif not on[d] and not F.Pinned(d) then lacking[#lacking + 1] = d end
    end
    local function Put(k)
        on[k] = true
        if set then set.seen[k] = true end
    end
    Put(key)
    if F.Opt("needs") then for _, d in ipairs(lacking) do Put(d) end end
    return lacking, missing
end

function F.Remove(set, key)
    if set then
        set.on[key] = nil
        set.seen[key] = true
    else
        F.db.pins[key] = nil
    end
end

-- Which of the addons in on need key.
function F.Users(key, on)
    local out = {}
    for _, a in ipairs(F.Addons()) do
        if on[a.key] and a.key ~= key then
            for _, d in ipairs(F.Needs(a.key)) do
                if d == key then out[#out + 1] = a.key break end
            end
        end
    end
    return out
end

function F.Pins()
    local out = Copy(F.LOCKED)
    for key in pairs(F.db.pins) do out[key] = true end
    return out
end
