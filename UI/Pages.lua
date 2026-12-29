-- The pages. Each is { Build(page, ctx), Refresh(page, keepScroll) }; what is selected or being asked lives in F.ui, so
-- a rebuilt window (new UI scale) carries on where the old one was.
local _, F = ...
local T, W = F.T, F.W
local C = T.C

local ui = { sel = 1 } -- sel: which set; plan: the preview on screen; ask, said: the bar above a list; renaming
F.ui = ui
local P = {}
F.Pages = P

local SETS_W = 232
local ROW = 30

local function Plural(n, one, many) return ("%d %s"):format(n, n == 1 and one or many or one .. "s") end

local function Quiet() ui.ask, ui.said = nil, nil end
F.Quiet = Quiet

-- What an addon needs, for its tooltip.
local function NeedsTip(key)
    local names = {}
    for i, d in ipairs(F.Needs(key)) do names[i] = F.Title(d) .. (F.Get(d) and "" or " (not installed)") end
    if #names > 0 then return "Needs " .. table.concat(names, ", ") .. "." end
    if F.Get(key).lod then return "Loads only when something asks for it." end
end

local function WhyNot(key, w)
    if w.reason then return ("%s didn't load this session: %s."):format(F.Bold(F.Title(key)), w.reason) end
    local parts = {}
    for i, d in ipairs(w.missing) do
        parts[i] = F.Bold(F.Title(d)) .. (F.Get(d) and ", which would be off" or ", which is not installed")
    end
    return ("%s won't load: it needs %s."):format(F.Bold(F.Title(key)), table.concat(parts, " and "))
end

local function Plain(s) return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

--------------------------------------------------------------------------------
-- Ticking, for a set or (set nil) for the pins
--------------------------------------------------------------------------------
local function Click(set, key)
    Quiet()
    local on = set and set.on or F.db.pins
    if on[key] then
        local users = F.Users(key, set and F.Plan(set).want or F.Pins())
        if #users > 0 then ui.ask = { set = set, key = key, users = users } else F.Remove(set, key) end
    else
        local lacking, missing = F.Add(set, key)
        local said = {}
        if #lacking > 0 then
            local it = #lacking == 1 and "that is" or "those are"
            local tail
            if F.Opt("needs") then tail = set and ("so %s ticked too"):format(it) or ("so %s always on too"):format(it)
            else tail = (#lacking == 1 and "which is" or "which are") .. (set and " not in this set" or " not always on") end
            said[1] = ("%s needs %s, %s."):format(F.Bold(F.Title(key)), F.Names(lacking), tail)
        end
        if #missing > 0 then
            said[#said + 1] = ("%s needs %s, not installed. It won't load."):format(F.Bold(F.Title(key)), F.Names(missing))
        end
        if #said > 0 then ui.said = table.concat(said, "\n") end
    end
    F.Changed()
end

-- The bar above a list: the open question, or what the last tick did.
local function BarData(set)
    local ask = ui.ask
    if not ask then return ui.said and { text = ui.said } or nil end
    local buttons = {}
    local function Button(label, fn) buttons[#buttons + 1] = { label, function() Quiet(); fn(); F.Changed() end } end
    local pinned = false
    for _, u in ipairs(ask.users) do if set and F.Pinned(u) or F.LOCKED[u] then pinned = true end end
    if not pinned then -- a set can't turn off what is always on
        Button(set and "Turn off those too" or "Unpin those too", function()
            F.Remove(set, ask.key)
            for _, u in ipairs(ask.users) do F.Remove(set, u) end
        end)
    end
    Button((set and "Only turn off " or "Only unpin ") .. F.Title(ask.key), function() F.Remove(set, ask.key) end)
    Button("Keep it on", function() end)
    return { text = ("%s is still needed by %s."):format(F.Bold(F.Title(ask.key)), F.Names(ask.users)), buttons = buttons }
end

-- Puts the bar (or nothing) at the top of an area and hangs the list under it.
local function PlaceBar(area, set, top, width)
    local d = BarData(set)
    local y = top
    area.bar:SetShown(d ~= nil)
    if d then
        local h = F.BarHeight(area, d, width - 52)
        area.bar:ClearAllPoints()
        area.bar:SetPoint("TOPLEFT", 24, -top - 12)
        area.bar:SetSize(width - 52, h)
        F.Kinds.bar.set(area.bar, d)
        y = top + 12 + h
    end
    area.list:ClearAllPoints()
    area.list:SetPoint("TOPLEFT", 0, -y)
    area.list:SetPoint("BOTTOMRIGHT")
end

-- Two columns of checkboxes. Returns the next y.
local function Grid(list, y, x, width, rows)
    local col = math.floor((width - 14) / 2)
    for i, d in ipairs(rows) do
        list:Add("addon", x + ((i - 1) % 2) * (col + 14), y + math.floor((i - 1) / 2) * ROW, col, ROW, d)
    end
    return y + math.ceil(#rows / 2) * ROW
end

--------------------------------------------------------------------------------
-- Sets
--------------------------------------------------------------------------------
P.sets = {}

function F.Selected()
    local sets = F.Sets()
    ui.sel = math.max(1, math.min(ui.sel, #sets))
    return sets[ui.sel]
end

local function Select(set, renaming)
    Quiet()
    ui.sel, ui.renaming, ui.scrollTop = F.Index(set) or 1, renaming, true
    F.Changed()
end

function P.sets.Build(page, ctx)
    page.width = ctx.width
    local left = CreateFrame("Frame", nil, page)
    left:SetPoint("TOPLEFT")
    left:SetPoint("BOTTOMLEFT")
    left:SetWidth(SETS_W)
    T.Fill(left, C.inset)
    T.Line(left, "RIGHT", C.line)
    page.left = left
    page.new = W.Button(left, "New set", { style = "ghost", width = SETS_W - 20, height = 28,
        onClick = function() Select(F.NewSet("New set"), true) end })
    page.new:SetPoint("BOTTOMLEFT", 10, 10)
    page.save = W.Button(left, "Save what's on now", { width = SETS_W - 20, height = 28,
        onClick = function() Select(F.SaveCurrent("What's on now"), true) end })
    page.save:SetPoint("BOTTOMLEFT", page.new, "TOPLEFT", 0, 6)
    page.sets = F.List(left)
    page.sets:SetPoint("TOPLEFT")
    page.sets:SetPoint("BOTTOMRIGHT", 0, 82)

    local edit = CreateFrame("Frame", nil, page)
    edit:SetPoint("TOPLEFT", SETS_W, 0)
    edit:SetPoint("BOTTOMRIGHT")
    page.edit = edit
    local head = CreateFrame("Frame", nil, edit)
    head:SetPoint("TOPLEFT")
    head:SetPoint("TOPRIGHT")
    head:SetHeight(58)
    T.Line(head, "BOTTOM", C.line)
    page.head = head
    local function Button(name, text, o, right)
        local b = W.Button(head, text, o)
        b:SetPoint("RIGHT", right or head, right and "LEFT" or "RIGHT", right and -6 or -28, 0)
        page[name] = b
        return b
    end
    Button("switch", "Switch...", { style = "primary", height = 28, onClick = function() F.Preview(F.Plan(F.Selected())) end })
    Button("delete", "Delete", { style = "ghost", height = 28 }, page.switch)
    W.Confirm(page.delete, "Delete", "Sure?", function()
        F.DeleteSet(F.Selected())
        Select(F.Selected())
    end)
    Button("dup", "Duplicate", { style = "ghost", height = 28, onClick = function() Select(F.DuplicateSet(F.Selected()), true) end }, page.delete)
    Button("rename", "Rename", { style = "ghost", height = 28, onClick = function() Select(F.Selected(), true) end }, page.dup)
    page.name = T.Text(head, "heavy", 16, C.text)
    page.name:SetPoint("LEFT", 24, 0)
    page.name:SetPoint("RIGHT", page.rename, "LEFT", -14, 0)

    -- Renaming swaps the head for a text box.
    local function Done(save)
        if not ui.renaming then return end
        local ok = not save or F.RenameSet(F.Selected(), page.input:GetText())
        if ok then
            ui.renaming = nil
            F.Changed()
        end
    end
    Button("cancel", "Cancel", { style = "ghost", height = 28, onClick = function() Done(false) end })
    Button("ok", "Save name", { style = "primary", height = 28, onClick = function() Done(true) end }, page.cancel)
    local e = CreateFrame("EditBox", nil, head)
    e:SetAutoFocus(false)
    e:SetMaxLetters(24)
    e:SetHeight(30)
    e:SetPoint("LEFT", 24, 0)
    e:SetPoint("RIGHT", page.ok, "LEFT", -10, 0)
    e:SetFont(T.UI.bold, 15, "")
    e:SetTextColor(T.RGBA(C.text))
    e:SetShadowOffset(0, 0)
    e:SetTextInsets(10, 10, 0, 0)
    T.Box(e, 6, C.field, C.accentLine)
    e:SetScript("OnEnterPressed", function() Done(true) end)
    e:SetScript("OnEscapePressed", function() Done(false) end)
    page.input = e

    edit.list = F.List(edit)
    edit.bar = F.Kinds.bar.make(edit)
    page.none = T.Text(page, "medium", 13, C.quiet)
    page.none:SetPoint("CENTER", SETS_W / 2, 0)
    page.none:SetText("No sets yet. Save what's on now, or start with a new one.")
end

local function SetRow(set, i)
    local plan = F.Plan(set, true)
    local n, bad = 0, 0
    for key in pairs(set.on) do if F.Get(key) and not F.Pinned(key) then n = n + 1 end end
    for _ in pairs(plan.wont) do bad = bad + 1 end
    local info = n > 0 and Plural(n, "addon") or "Empty"
    if #plan.unsorted > 0 then info = info .. (" · %d unsorted"):format(#plan.unsorted) end
    return { name = set.name, info = info, bad = bad > 0 and ("%d won't load"):format(bad) or nil,
        current = plan.changes == 0, selected = i == ui.sel,
        click = function() if ui.sel ~= i or ui.renaming then Select(set) end end }
end

local FRESH = { leave = "A switch leaves them as they are.", on = "A switch turns them on.", off = "A switch turns them off." }

function P.sets.Refresh(page, keep)
    local set = F.Selected()
    local list, y = page.sets, 12
    list:Begin(SETS_W)
    for i, s in ipairs(F.Sets()) do
        local d = SetRow(s, i)
        local h = d.bad and 66 or 52
        list:Add("set", 10, y, SETS_W - 22, h, d)
        y = y + h + 3
    end
    list:Finish(y + 9, true)

    page.edit:SetShown(set ~= nil)
    page.none:SetShown(set == nil)
    if not set then return end
    if page.shownSet ~= set then
        page.delete:Disarm()
        page.shownSet = set
    end
    local renaming = ui.renaming and true or false
    for _, k in ipairs({ "switch", "delete", "dup", "rename", "name" }) do page[k]:SetShown(not renaming) end
    for _, k in ipairs({ "cancel", "ok" }) do page[k]:SetShown(renaming) end
    page.input:SetShown(renaming)
    if ui.renaming == true then
        page.input:SetText(set.name)
        page.input:SetFocus()
        page.input:HighlightText()
        ui.renaming = "typing" -- a redraw while typing leaves the text alone
    elseif not renaming then
        page.input:ClearFocus()
    end
    page.name:SetText(set.name)

    local width = page.width - SETS_W
    PlaceBar(page.edit, set, 58, width)
    list = page.edit.list
    list:Begin(width)
    local wont, unsorted, gone = F.Plan(set).wont, F.Unsorted(set), F.Gone(set)
    local isNew = {}
    for _, key in ipairs(unsorted) do isNew[key] = true end
    local function Row(key)
        local pin, w = F.Pinned(key), wont[key]
        return { key = key, on = pin or set.on[key] or false, lock = pin, bad = w ~= nil,
            tag = w and (w.reason and "didn't load" or "won't load") or pin and "always on" or F.Get(key).lod and "on demand" or nil,
            tip = w and Plain(WhyNot(key, w)) or NeedsTip(key), click = function(k) Click(set, k) end }
    end
    local n = 0
    local x, inner = 16, width - 38
    y = 16
    local function Heading(text)
        n = n + 1
        list:Add("heading", x + 8, y, inner - 14, 16, { n = n, text = text })
        y = y + 24
    end
    local function Note(text, label, fn)
        list:Add("note", x + 8, y, inner - 16, 30, { text = text, button = { label, function() Quiet(); fn(set); F.Changed() end } })
        y = y + 36
    end
    if #unsorted > 0 then
        Heading("Unsorted")
        Note("Installed since this set was saved. " .. FRESH[F.Opt("fresh")] .. " Tick to add.", "Leave these out", F.LeaveOut)
        local rows = {}
        for i, key in ipairs(unsorted) do rows[i] = Row(key) end
        y = Grid(list, y, x, inner, rows) + 14
    end
    if #gone > 0 then
        Heading("Not installed")
        Note("Still in the set, skipped by a switch: " .. F.Names(gone, 4), "Remove", F.Forget)
        y = y + 8
    end
    Heading("Addons")
    local rows = {}
    for _, a in ipairs(F.Addons()) do if not isNew[a.key] then rows[#rows + 1] = Row(a.key) end end
    y = Grid(list, y, x, inner, rows)
    list:Finish(y + 20, keep and not ui.scrollTop)
    ui.scrollTop = nil
end

--------------------------------------------------------------------------------
-- Preview: what a switch would do. Drawn over the Sets page.
--------------------------------------------------------------------------------
P.preview = {}
local PAD_L, PAD_R = 32, 34

function P.preview.Build(page, ctx)
    page.width = ctx.width
    page.list = F.List(page)
    page.list:SetPoint("TOPLEFT")
    page.list:SetPoint("BOTTOMRIGHT")
end

function P.preview.Refresh(page, keep)
    local plan, list = ui.plan, page.list
    local width = page.width - PAD_L - PAD_R
    list:Begin(page.width)
    local y = 18
    local function Bar(text, bad)
        local d = { text = text, bad = bad }
        local h = F.BarHeight(page, d, width)
        list:Add("bar", PAD_L, y, width, h, d)
        y = y + h + 12
    end
    local blocked = F.Blocked()
    if blocked then Bar(F.Bold(blocked), true)
    else
        if F.InCombat() then Bar(F.Bold("You are in combat.") .. " Reloading now leaves your character standing there until the loading screen ends.", true) end
        if F.InInstance() and F.Opt("inst") == "warn" then Bar(F.Bold("You are in an instance.") .. " The reload takes your screen away for the length of a loading screen.") end
    end
    local lines, bad = {}, 0
    for _, a in ipairs(F.Addons()) do
        if plan.wont[a.key] then
            bad = bad + 1
            if bad <= 5 then lines[bad] = WhyNot(a.key, plan.wont[a.key]) end
        end
    end
    if bad > 5 then lines[6] = ("%d more won't load either. They are marked in the set."):format(bad - 5) end
    if bad > 0 then Bar(table.concat(lines, "\n"), true) end
    if plan.set and not next(plan.set.on) then Bar("This set is empty. Only your always-on addons stay on.") end
    if plan.back and F.Opt("scope") == "all" then Bar("Going back changes this character only. The others keep what the last switch gave them.") end

    list:Add("heading", PAD_L, y + 4, width, 16, { n = 1, text = "What changes" })
    y = y + 30
    local col = math.floor((width - 16) / 2)
    local function Column(x, title, keys, tint)
        local h = 38 + math.max(#keys, 1) * 27 + 6
        list:Add("card", x, y, col, h)
        list:Add("line", x, y + 2, col, 36, { text = title, value = tostring(#keys), tint = tint, head = true })
        for i, key in ipairs(keys) do
            local w = plan.wont[key]
            list:Add("line", x, y + 38 + (i - 1) * 27, col, 27, { text = F.Title(key), rule = true, tint = w and C.low,
                value = w and (w.reason and "didn't load" or "won't load") or F.Get(key).lod and "on demand" or nil })
        end
        if #keys == 0 then list:Add("line", x, y + 38, col, 27, { text = "Nothing", rule = true }) end
        return h
    end
    y = y + math.max(Column(PAD_L, "Turns on", plan.on, C.good), Column(PAD_L + col + 16, "Turns off", plan.off, C.low)) + 22

    if #plan.unsorted > 0 or #plan.gone > 0 then
        list:Add("heading", PAD_L, y, width, 16, { n = 2, text = plan.back and "Left alone" or "Not decided by this set" })
        y = y + 26
        local how = plan.back and "leave" or F.Opt("fresh")
        local rows = {}
        if #plan.unsorted > 0 then
            rows[1] = ("%s, %s: %s"):format(plan.back and "Installed since" or "Unsorted",
                ({ leave = "staying as they are", on = "turned on", off = "turned off" })[how], F.Names(plan.unsorted, 4))
        end
        if #plan.gone > 0 then rows[#rows + 1] = "Not installed any more: " .. F.Names(plan.gone, 4) end
        list:Add("card", PAD_L, y, width, #rows * 36)
        for i, text in ipairs(rows) do list:Add("line", PAD_L, y + (i - 1) * 36, width, 36, { text = text, rule = i > 1 }) end
        y = y + #rows * 36 + 22
    end
    list:Finish(y, keep)
end

--------------------------------------------------------------------------------
-- Always on
--------------------------------------------------------------------------------
P.pins = {}

function P.pins.Build(page, ctx)
    page.width = ctx.width
    page.list = F.List(page)
    page.bar = F.Kinds.bar.make(page)
end

function P.pins.Refresh(page, keep)
    PlaceBar(page, nil, 0, page.width)
    local list, x, inner = page.list, 24, page.width - 52
    list:Begin(page.width)
    local pinned, rest = {}, {}
    for _, a in ipairs(F.Addons()) do
        local on, lock = F.Pinned(a.key), F.LOCKED[a.key] or false
        local into = on and pinned or rest
        into[#into + 1] = { key = a.key, on = on, lock = lock, tag = lock and "locked" or nil,
            tip = lock and "Fuse Box needs this one to run." or NeedsTip(a.key), click = function(k) Click(nil, k) end }
    end
    local y = 18
    for n, part in ipairs({ { "Always on", pinned }, { "Up to each set", rest } }) do
        list:Add("heading", x + 8, y, inner - 14, 16, { n = n, text = part[1] })
        y = Grid(list, y + 24, x, inner, part[2]) + 18
    end
    list:Finish(y, keep)
end

--------------------------------------------------------------------------------
-- Memory
--------------------------------------------------------------------------------
P.memory = {}

local function Size(kb)
    if kb >= 1024 then return ("%.1f MB"):format(kb / 1024) end
    return ("%d KB"):format(math.max(1, math.floor(kb + 0.5)))
end
local function Ms(v)
    if not v then return "-" end
    if v > 0 and v < 0.005 then return "<0.01 ms" end
    return ("%.2f ms"):format(v)
end
local CPU_TIP = "Average time each addon takes per frame since the game started. At 60 frames a second a whole frame is 16.7 ms."

P.memory.Build = P.preview.Build

function P.memory.Refresh(page, keep)
    local list, width = page.list, page.width - PAD_L - PAD_R
    list:Begin(page.width)
    local y, n = 22, 0
    local function Section(title, rows, h)
        n = n + 1
        list:Add("heading", PAD_L, y, width, 16, { n = n, text = title })
        y = y + 26
        list:Add("card", PAD_L, y, width, #rows * h)
        for i, d in ipairs(rows) do
            d.rule = i > 1
            list:Add("cost", PAD_L, y + (i - 1) * h, width, h, d)
        end
        y = y + #rows * h + 22
    end

    local loaded, old = {}, {}
    local total = 0
    for _, a in ipairs(F.Addons()) do
        local kb = F.Memory(a.key)
        if kb then
            total = total + kb
            loaded[#loaded + 1] = { text = a.title, kb = kb, value = Size(kb), cpu = Ms(F.Cpu(a.key)) }
        else
            local was, when = F.OldMemory(a.key)
            old[#old + 1] = { text = a.title, kb = was or -1, value = was and Size(was) or "-", dim = true,
                when = when and "was, " .. date("%b %d", when) or nil }
        end
    end
    local function Biggest(a, b)
        if a.kb ~= b.kb then return a.kb > b.kb end
        return a.text < b.text
    end
    table.sort(loaded, Biggest)
    table.sort(old, Biggest)
    for _, d in ipairs(loaded) do d.frac = d.kb / loaded[1].kb end

    local sets = {}
    for i, s in ipairs(F.Sets()) do
        local kb, here, all = F.SetMemory(s)
        sets[i] = { text = s.name, value = here > 0 and Size(kb) or "-", cpu = ("%d of %d loaded now"):format(here, all),
            tip = "Counts only the addons of this set that are loaded now." }
    end
    sets[#sets + 1] = { text = "Everything loaded now", value = #loaded > 0 and Size(total) or "-", cpu = Plural(#loaded, "addon") }
    Section("Per set", sets, 40)
    table.insert(loaded, 1, #loaded > 0 and { text = "Addon", cpu = "CPU per frame", value = "Memory", head = true, tip = CPU_TIP }
        or { text = "Not measured yet.", value = "", head = true })
    Section("Loaded now", loaded, 34)
    if #old > 0 then Section(F.measuredAt and "Not loaded" or "Last measured", old, 34) end
    list:Finish(y, keep)
end

--------------------------------------------------------------------------------
-- Settings
--------------------------------------------------------------------------------
P.settings = {}

local SETTINGS = {
    { "Switching", {
        { "scope", "Who a switch changes", function()
            return F.Opt("scope") == "me" and "Only the character you are on. All your characters share the sets."
                or "Every character. Going back one switch only restores the character you are on."
        end, { { "me", "This character" }, { "all", "Every character" } } },
        { "combat", "In combat", "A switch reloads the UI.", { { "block", "Block" }, { "warn", "Warn" } } },
        { "inst", "Inside an instance", "Dungeons, raids and battlegrounds, out of combat.",
            { { "block", "Block" }, { "warn", "Warn" }, { "allow", "Allow" } } },
    } },
    { "Addons", {
        { "fresh", "Unsorted addons", "What a switch does with addons installed since the set was saved.",
            { { "leave", "Leave alone" }, { "on", "Turn on" }, { "off", "Turn off" } } },
        { "needs", "Tick what an addon needs", "Ticking an addon ticks the ones it needs too. Off: the set only says what is missing." },
    } },
    { "Memory", {
        { "open", "Measure when the page opens", "Can hitch for a moment. Off: only when you press Refresh. Never in combat." },
    } },
}

function P.settings.Build(page, ctx)
    local scroll = W.Scroll(page)
    scroll:SetPoint("TOPLEFT")
    scroll:SetPoint("BOTTOMRIGHT")
    local body = scroll.content
    body:SetWidth(ctx.width)
    local width = ctx.width - PAD_L - PAD_R
    page.rows = {}
    local y = -22
    for n, section in ipairs(SETTINGS) do
        local head = F.Kinds.heading.make(body)
        head:SetPoint("TOPLEFT", PAD_L, y)
        head:SetSize(width, 16)
        F.Kinds.heading.set(head, { n = n, text = section[1] })
        y = y - 26
        local card = W.Card(body)
        card:SetPoint("TOPLEFT", PAD_L, y)
        card:SetSize(width, #section[2] * 62)
        for i, def in ipairs(section[2]) do
            local key, options = def[1], def[4]
            local row = CreateFrame(options and "Frame" or "Button", nil, card)
            row:SetPoint("TOPLEFT", 0, -(i - 1) * 62)
            row:SetSize(width, 62)
            if i > 1 then W.RowRule(row, ctx.px) end
            local label = T.Text(row, "semibold", 13.5, C.label)
            label:SetPoint("TOPLEFT", 18, -14)
            label:SetText(def[2])
            local desc = T.Text(row, "medium", 11.5, C.dim)
            desc:SetPoint("TOPLEFT", 18, -35)
            if options then
                row.seg = W.Segmented(row, options, function() return F.Opt(key) end, function(v) F.SetOpt(key, v) end)
                row.seg:SetPoint("RIGHT", -18, 0)
            else
                row.switch = W.Switch(row)
                row.switch:SetPoint("RIGHT", -18, 0)
                row:SetScript("OnClick", function() F.SetOpt(key, not F.Opt(key)) end)
            end
            function row:Refresh()
                desc:SetText(type(def[3]) == "function" and def[3]() or def[3])
                if self.seg then self.seg:Refresh() else self.switch:SetOn(F.Opt(key)) end
            end
            page.rows[key] = row
        end
        y = y - #section[2] * 62 - 22
    end
    scroll:SetContentHeight(-y)
end

function P.settings.Refresh(page)
    for _, row in pairs(page.rows) do row:Refresh() end
end
