-- The window: Xlibris's frame, this addon's pages, header and footer. F.Open(page), F.Toggle(); /fuse.
local ADDON, F = ...
local T, W, P, ui = F.T, F.W, F.Pages, F.ui
local C = T.C

local PAGES = {
    { key = "sets", name = "Sets", icon = "Sets" },
    { key = "pins", name = "Always on", icon = "Pins" },
    { key = "memory", name = "Memory", icon = "Memory" },
    { key = "settings", name = "Settings", icon = "Settings" },
}
local HEADS = {
    sets = { "Sets", "Pick what each kind of evening needs. Nothing changes until you switch." },
    pins = { "Always on", "These stay on in every set." },
    memory = { "Memory", "What each addon holds, biggest first, and what it costs per frame." },
    settings = { "Settings", "How switching behaves." },
}

local function Build(O, ctx)
    for _, pg in ipairs(PAGES) do P[pg.key].Build(O.pages[pg.key], ctx) end
    local preview = CreateFrame("Frame", nil, O.body)
    preview:SetAllPoints()
    preview:SetSize(ctx.width, ctx.height)
    preview:SetClipsChildren(true)
    preview:Hide()
    P.preview.Build(preview, ctx)
    O.preview = preview

    local function Foot(text, style, right, onClick)
        local b = W.Button(O.foot, text, { style = style, height = 28, onClick = onClick })
        b:SetPoint("RIGHT", right or O.foot, right and "LEFT" or "RIGHT", right and -8 or -28, 0)
        return b
    end
    O.back = Foot("Go back one switch...", "ghost", nil, function() F.Preview(F.PlanBack()) end)
    O.refresh = Foot("Refresh", nil, nil, function() F.Measure(); F.Changed() end)
    -- the reload must come straight from the click
    O.go = Foot("Switch and reload", "primary", nil, function()
        if ui.plan and F.Apply(ui.plan) then ReloadUI() else F.Changed() end
    end)
    O.cancel = Foot("Cancel", "ghost", O.go, function() F.Preview(nil) end)

    local function Footer(self)
        local plan, page = ui.plan, self.page
        self.back:SetShown(not plan and page == "sets")
        self.refresh:SetShown(not plan and page == "memory")
        self.go:SetShown(plan ~= nil)
        self.cancel:SetShown(plan ~= nil)
        local hint = "Fuse Box · MIT"
        if plan then
            local blocked = F.Blocked()
            self.go:SetActive(not blocked and plan.changes > 0)
            hint = blocked or plan.changes == 0 and "Nothing to change." or "Nothing has changed yet."
        elseif page == "sets" then
            local last = F.Last()
            self.back:SetActive(last ~= nil)
            hint = last and ("Last switch: %s to %s"):format(last.from or "your own mix", last.to or "your own mix") or "No switch yet."
        elseif page == "memory" then
            self.refresh:SetActive(F.CanMeasure())
            if not F.CanMeasure() then hint = "In combat. Measuring waits until it ends."
            elseif F.measuredAt then hint = "Measured at " .. date("%H:%M", F.measuredAt) .. (F.profiling and "" or " · the game's CPU profiler is off")
            else hint = "Press Refresh to measure." end
        end
        self.hint:SetText(hint)
    end

    function O:Rebuild(keep)
        if not self:IsShown() then return end
        local plan = ui.plan
        if plan then -- the game may have moved on since it was made
            plan = plan.back and F.PlanBack() or F.Plan(plan.set)
            ui.plan = plan
        end
        local index = self:Paint(self.page)
        local head = HEADS[self.page]
        self.eyebrow:SetText(("%s%02d|r · Fuse Box"):format(T.Code(C.accent), index))
        if plan then
            local name = plan.name or "what was on"
            self.title:SetText((plan.back and "Go back to " or "Switch to ") .. name)
            self.subtitle:SetText(("%d turn on, %d turn off, then the UI reloads. %s"):format(#plan.on, #plan.off,
                plan.all and "Every character." or "This character only."))
        else
            self.title:SetText(head[1])
            self.subtitle:SetText(head[2])
        end
        local pins = 0
        for _ in pairs(F.Pins()) do pins = pins + 1 end
        self.nav[1].count:SetText(tostring(#F.Sets()))
        self.nav[2].count:SetText(tostring(pins))
        Footer(self)
        self.preview:SetShown(plan ~= nil)
        if plan then
            self.pages[self.page]:Hide()
            P.preview.Refresh(self.preview, keep)
        else
            P[self.page].Refresh(self.pages[self.page], keep)
        end
    end
    -- Text only measures right once its font has loaded: lay out again a frame later.
    function O:Redraw(keep)
        self:Rebuild(keep)
        C_Timer.After(0, function() self:Rebuild(true) end)
    end

    function O:Open(key)
        ui.plan, ui.renaming = nil, nil
        F.Quiet()
        self.page = P[key] and HEADS[key] and key or "sets"
        if self.page == "memory" then F.MeasureOnOpen() end
        self:Redraw()
    end

    O:SetScript("OnShow", function(self) T.Repixel(self) end)
    O:SetScript("OnHide", function(self)
        ui.plan, ui.renaming = nil, nil
        F.Quiet()
        self.pages.sets.input:ClearFocus()
        self.pages.sets.delete:Disarm()
    end)
    F.window = O
end

local win = W.Window({
    global = "FuseBoxWindow", width = 1120, height = 640, group = "FUSE BOX", slash = "/fuse", version = F.version,
    pages = PAGES, build = Build, reopen = function(page) F.Open(page) end,
})

function F.Rebuild()
    if F.window and F.window:IsShown() then F.window:Redraw(true) end
end

-- Shows a plan, or with nil goes back to the page.
function F.Preview(plan)
    F.Quiet()
    ui.plan, ui.renaming = plan, nil
    F.window:Redraw()
end

function F.Open(page)
    local O = win:Get()
    O:Show()
    O:Raise()
    T.SnapToPixels(O)
    O:Open(page or O.page)
end

function F.Toggle()
    if F.window and F.window:IsShown() then F.window:Hide() else F.Open() end
end

Xlibris.Register(ADDON, { open = function() F.Open() end })
