-- Memory and CPU. F.Measure() walks every addon's memory and can hitch: it runs when the Memory page opens or on
-- Refresh, never on a timer, never in combat.
--   F.Memory(key) -> kb measured this session, or nil     F.OldMemory(key) -> kb, time of the last measurement, or nil
--   F.Cpu(key) -> average milliseconds a frame since the game started, or nil
local _, F = ...

local now, cpu = {}, {}
local lastRun

function F.CanMeasure() return not F.InCombat() end

function F.Measure()
    if not F.CanMeasure() then return false end
    UpdateAddOnMemoryUsage()
    now, cpu = {}, {}
    local stamp = time()
    local profiling = C_AddOnProfiler and C_AddOnProfiler.IsEnabled()
    for _, a in ipairs(F.Addons()) do
        if F.Loaded(a.key) then
            local kb = GetAddOnMemoryUsage(a.key)
            if kb and kb > 0 then
                now[a.key] = kb
                F.db.mem[a.key] = { kb, stamp }
            end
            if profiling then cpu[a.key] = C_AddOnProfiler.GetAddOnMetric(a.key, Enum.AddOnProfilerMetric.SessionAverageTime) end
        end
    end
    F.measuredAt, F.profiling, lastRun = stamp, profiling and true or false, GetTime()
    return true
end

-- Opening the page: at most every 15 seconds, like the game's own list.
function F.MeasureOnOpen()
    if F.Opt("open") and (not lastRun or GetTime() - lastRun > 15) then F.Measure() end
end

function F.Memory(key) return now[key] end
function F.Cpu(key) return cpu[key] end
function F.OldMemory(key)
    local m = F.db.mem[key]
    if m then return m[1], m[2] end
end

-- The set's addons (pins included) that are loaded now: total kb, how many were measured, how many it has.
function F.SetMemory(set)
    local kb, loaded, all, keys = 0, 0, 0, F.Pins()
    for key in pairs(set.on) do keys[key] = true end
    for key in pairs(keys) do
        if F.Get(key) then
            all = all + 1
            if now[key] then kb, loaded = kb + now[key], loaded + 1 end
        end
    end
    return kb, loaded, all
end
