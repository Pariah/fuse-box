-- Plans and switching. A plan is worked out from the game's switches as they are now, shown, and worked out again when
-- it is applied, so what happens is what was shown.
--   F.Plan(set)   F.PlanBack()  -> { name, want = { [addon] = true }, on = { key... }, off = { key... },
--                                    wont = { [addon] = { missing = { key... } } or { reason = text } },
--                                    unsorted = { key... }, gone = { key... }, all = every character }
--   F.Apply(plan)               -> true when the switches are set and saved; the caller reloads the UI (a real click)
local _, F = ...

-- What can't load when exactly these addons are on.
function F.Wont(want)
    local out = {}
    for key in pairs(want) do
        local missing = {}
        for _, d in ipairs(F.Needs(key)) do if not want[d] then missing[#missing + 1] = d end end
        if #missing > 0 then out[key] = { missing = missing }
        elseif F.Failure(key) then out[key] = { reason = F.Failure(key) } end
    end
    return out
end

-- skip: addons this plan doesn't touch.
local function Finish(plan, skip)
    plan.on, plan.off = {}, {}
    for _, a in ipairs(F.Addons()) do
        local key = a.key
        if not skip[key] then
            local want, state = plan.want[key], nil
            if plan.all then state = C_AddOns.GetAddOnEnableState(key) else state = F.IsOn(key) and 2 or 0 end
            -- with every character, 1 is "on for some"
            if want and state ~= 2 then plan.on[#plan.on + 1] = key
            elseif not want and state ~= 0 then plan.off[#plan.off + 1] = key end
        end
    end
    plan.wont = F.Wont(plan.want)
    plan.changes = #plan.on + #plan.off
    return plan
end

function F.Plan(set, justMe)
    local want, skip = {}, {}
    for key in pairs(F.Pins()) do if F.Get(key) then want[key] = true end end
    for key in pairs(set.on) do if F.Get(key) then want[key] = true end end
    local unsorted, how = F.Unsorted(set), F.Opt("fresh")
    for _, key in ipairs(unsorted) do
        if how == "leave" then
            skip[key] = true
            want[key] = F.IsOn(key) or nil
        elseif how == "on" then
            want[key] = true
        end
    end
    return Finish({ set = set, name = set.name, want = want, unsorted = unsorted, gone = F.Gone(set),
        all = not justMe and F.Opt("scope") == "all" }, skip)
end

-- Is this set what the character has on now?
function F.IsCurrent(set) return F.Plan(set, true).changes == 0 end

local function CurrentName()
    for _, s in ipairs(F.db.sets) do if F.IsCurrent(s) then return s.name end end
end

function F.Last() return F.db.last[F.Me()] end

-- Back to what was on before the last switch, for this character. Addons installed since are left alone.
function F.PlanBack()
    local last = F.Last()
    if not last then return nil end
    local want, skip, unsorted, gone = {}, {}, {}, {}
    for key, on in pairs(last.state) do
        if on and F.Get(key) then want[key] = true elseif on then gone[#gone + 1] = key end
    end
    table.sort(gone)
    for key in pairs(F.Pins()) do if F.Get(key) then want[key] = true end end
    for _, a in ipairs(F.Addons()) do
        if last.state[a.key] == nil and not F.Pinned(a.key) then
            unsorted[#unsorted + 1], skip[a.key] = a.key, true
            want[a.key] = F.IsOn(a.key) or nil
        end
    end
    return Finish({ back = true, name = last.from, want = want, unsorted = unsorted, gone = gone }, skip)
end

-- Why a switch can't happen now, or nil.
function F.Blocked()
    if F.InCombat() and F.Opt("combat") == "block" then return "You are in combat. Switching waits until it ends." end
    if F.InInstance() and F.Opt("inst") == "block" then return "You are in an instance. Switching waits until you leave." end
end

function F.Apply(plan)
    if F.Blocked() then return false end
    plan = plan.back and F.PlanBack() or F.Plan(plan.set)
    if plan.changes == 0 then return false end
    local state = {}
    for _, a in ipairs(F.Addons()) do state[a.key] = F.IsOn(a.key) end
    F.db.last[F.Me()] = { from = CurrentName(), to = plan.name, state = state }
    local function Flip(fn, key) if plan.all then fn(key) else fn(key, F.Me()) end end
    for _, key in ipairs(plan.on) do Flip(C_AddOns.EnableAddOn, key) end
    for _, key in ipairs(plan.off) do Flip(C_AddOns.DisableAddOn, key) end
    C_AddOns.SaveAddOns()
    return true
end
