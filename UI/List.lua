-- The look (Xlibris's theme and widgets) and a scroll area that recycles its rows: pages can list every addon twice
-- over, but only the rows in view exist.
--   local list = F.List(parent)
--   list:Begin(width)                       start a layout
--   list:Add(kind, x, y, w, h, data)        y counts down from 0
--   list:Finish(height, keepScroll)         draw it
-- A kind is { make = function(parent) return frame end, set = function(frame, data) end } in F.Kinds. A frame is drawn
-- again whenever it comes into view, so set() must put back everything it can change.
local ADDON, F = ...

local T = Xlibris.Theme(ADDON)
local W = Xlibris.Widgets(T, "Fuse Box")
local C = T.C
F.T, F.W = T, W

-- c laid over base at strength a, opaque. T.Box draws its border as a whole shape under the fill, so a see-through fill
-- would show the border's colour all over; the kit's accentSoft is one, hence our own.
local function Mix(base, c, a)
    return { base[1] + (c[1] - base[1]) * a, base[2] + (c[2] - base[2]) * a, base[3] + (c[3] - base[3]) * a, 1 }
end
C.accentSoft = Mix(C.window, C.accent, 0.10)

F.Kinds = {}
local Kinds = F.Kinds

function F.List(parent)
    local sf = W.Scroll(parent, 90)
    local items, pools = {}, {}

    local function Paint()
        local top = sf:GetVerticalScroll()
        local bottom = top + math.max(sf:GetHeight() or 0, 200)
        local used = {}
        for _, it in ipairs(items) do
            if it.y < bottom + 40 and it.y + it.h > top - 40 then
                local pool = pools[it.kind]
                if not pool then pool = {}; pools[it.kind] = pool end
                local n = (used[it.kind] or 0) + 1
                used[it.kind] = n
                local f = pool[n]
                if not f then
                    f = Kinds[it.kind].make(sf.content)
                    -- cards sit behind the rows on them
                    f:SetFrameLevel(sf.content:GetFrameLevel() + (it.kind == "card" and 1 or 3))
                    pool[n] = f
                end
                f:ClearAllPoints()
                f:SetPoint("TOPLEFT", sf.content, "TOPLEFT", it.x, -it.y)
                f:SetSize(it.w, it.h)
                f.data = it.data
                Kinds[it.kind].set(f, it.data)
                f:Show()
            end
        end
        for kind, pool in pairs(pools) do
            for i = (used[kind] or 0) + 1, #pool do pool[i]:Hide() end
        end
        sf.used = used
    end
    sf:HookScript("OnVerticalScroll", Paint)
    sf:HookScript("OnSizeChanged", Paint)

    function sf:Begin(width)
        items = {}
        self.items = items
        self.content:SetWidth(width)
    end
    function sf:Add(kind, x, y, w, h, data)
        items[#items + 1] = { kind = kind, x = x, y = y, w = w, h = h, data = data or {} }
    end
    function sf:Finish(height, keepScroll)
        if not keepScroll then self:SetVerticalScroll(0) end
        self:SetContentHeight(height)
        Paint()
    end
    return sf
end

--------------------------------------------------------------------------------
-- Text helpers
--------------------------------------------------------------------------------
-- "A, B, C and 4 more", names in the bright colour.
function F.Names(keys, max)
    max = max or 6
    local out = {}
    for i = 1, math.min(#keys, max) do out[i] = T.Code(C.text) .. F.Title(keys[i]) .. "|r" end
    local s = table.concat(out, ", ")
    if #keys > max then s = s .. (" and %d more"):format(#keys - max) end
    return s
end

function F.Bold(text) return T.Code(C.text) .. text .. "|r" end

-- Height of wrapped text. Fonts measure 0 until loaded; the window lays out again a frame later.
function F.TextHeight(parent, text, width)
    local ruler = parent.ruler
    if not ruler then
        ruler = T.Text(parent, "medium", 12.5, C.quiet)
        parent.ruler = ruler
        ruler:SetWordWrap(true)
        ruler:SetSpacing(3)
        ruler:SetAlpha(0)
        ruler:SetPoint("TOPLEFT")
    end
    ruler:SetWidth(width)
    ruler:SetText(text)
    local h = ruler:GetStringHeight()
    ruler:SetText("")
    return math.max(math.ceil(h), 16)
end

--------------------------------------------------------------------------------
-- Shared kinds
--------------------------------------------------------------------------------
-- A button whose click and label change with the row it is on.
local function Reusable(parent, style)
    local b
    b = W.Button(parent, "", { style = style, height = 28, onClick = function() b.fn() end })
    function b:Use(def)
        self:SetShown(def ~= nil)
        if def then
            self.fn = def[2]
            self:SetText(def[1])
        end
    end
    return b
end

-- "01  ADDONS ---------"    data: n, text
Kinds.heading = {
    make = function(parent)
        local f = CreateFrame("Frame", nil, parent)
        f.num = T.Text(f, "mono", 11, C.dim)
        f.num:SetPoint("LEFT")
        f.text = T.Text(f, "caps", 11, C.quiet)
        f.text:SetPoint("LEFT", f.num, "RIGHT", 10, 0)
        local rule = f:CreateTexture(nil, "ARTWORK")
        rule:SetColorTexture(T.RGBA(C.line))
        T.Hairline(rule)
        rule:SetPoint("LEFT", f.text, "RIGHT", 10, 0)
        rule:SetPoint("RIGHT")
        return f
    end,
    set = function(f, d)
        f.num:SetText(("%02d"):format(d.n))
        f.text:SetText(d.text:upper())
    end,
}

Kinds.card = { make = function(parent) return W.Card(parent) end, set = function() end }

-- A line of text with an optional button at its right.    data: text, button = { label, fn }
Kinds.note = {
    make = function(parent)
        local f = CreateFrame("Frame", nil, parent)
        f.text = T.Text(f, "medium", 12, C.dim)
        f.text:SetPoint("LEFT")
        f.button = Reusable(f, "ghost")
        f.button:SetPoint("RIGHT")
        f.text:SetPoint("RIGHT", f.button, "LEFT", -12, 0)
        return f
    end,
    set = function(f, d)
        f.text:SetText(d.text)
        f.button:Use(d.button)
    end,
}

-- A tinted box: something to know (amber) or something wrong (red).    data: text, bad, buttons = { { label, fn }... }
local BAR_PAD, BAR_TEXT = 14, 11
local TINT = {}
for name, c in pairs({ warn = C.warn, low = C.low }) do
    TINT[name] = { fill = Mix(C.card, c, 0.08), edge = { c[1], c[2], c[3], 0.4 } }
end
Kinds.bar = {
    make = function(parent)
        local f = CreateFrame("Frame", nil, parent)
        f.box = T.Box(f, 8, C.card, C.cardBorder)
        f.text = T.Text(f, "medium", 12.5, C.quiet)
        f.text:SetWordWrap(true)
        f.text:SetSpacing(3)
        f.text:SetPoint("TOPLEFT", BAR_PAD, -BAR_TEXT)
        f.text:SetPoint("RIGHT", -BAR_PAD, 0)
        f.buttons = {}
        for i = 1, 3 do
            local b = Reusable(f, i > 1 and "ghost" or nil)
            if i == 1 then b:SetPoint("BOTTOMLEFT", BAR_PAD, BAR_TEXT) else b:SetPoint("LEFT", f.buttons[i - 1], "RIGHT", 8, 0) end
            f.buttons[i] = b
        end
        return f
    end,
    set = function(f, d)
        local tint = d.bad and TINT.low or TINT.warn
        f.box:SetFill(tint.fill)
        f.box:SetBorder(tint.edge)
        f.text:SetText(d.text)
        for i, b in ipairs(f.buttons) do b:Use(d.buttons and d.buttons[i]) end
    end,
}
function F.BarHeight(parent, d, width)
    return F.TextHeight(parent, d.text, width - 2 * BAR_PAD) + 2 * BAR_TEXT + (d.buttons and 37 or 0)
end

-- One addon with a checkbox.    data: key, on, lock, bad, tag, tip, click
Kinds.addon = {
    make = function(parent)
        local f = CreateFrame("Button", nil, parent)
        f.hover = T.Round(f, 6, C.hover)
        f.hover:SetShown(false)
        f.check = CreateFrame("Frame", nil, f)
        f.check:SetSize(16, 16)
        f.check:SetPoint("LEFT", 8, 0)
        f.box = T.Box(f.check, 4, C.field, C.borderHover)
        f.dot = f.check:CreateTexture(nil, "OVERLAY")
        f.dot:SetColorTexture(T.RGBA(C.accent))
        f.dot:SetSize(8, 8)
        f.dot:SetPoint("CENTER")
        f.tag = T.Text(f, "mono", 10, C.dim)
        f.tag:SetPoint("RIGHT", -8, 0)
        f.name = T.Text(f, "semibold", 12.5, C.quiet)
        f.name:SetPoint("LEFT", f.check, "RIGHT", 10, 0)
        f.name:SetPoint("RIGHT", f.tag, "LEFT", -8, 0)
        f:SetScript("OnEnter", function(self)
            self.hover:SetShown(true)
            W.Tip(self, self.data.tip)
        end)
        f:SetScript("OnLeave", function(self)
            self.hover:SetShown(false)
            W.HideTip()
        end)
        f:SetScript("OnClick", function(self) if not self.data.lock then self.data.click(self.data.key) end end)
        return f
    end,
    set = function(f, d)
        f.name:SetText(F.Title(d.key))
        f.name:SetTextColor(T.RGBA(d.bad and C.low or d.on and C.label or C.quiet))
        f.tag:SetText(d.tag or "")
        f.tag:SetTextColor(T.RGBA(d.bad and C.low or C.dim))
        f.dot:SetShown(d.on)
        f.box:SetFill(d.on and C.accentSoft or C.field)
        f.box:SetBorder(d.on and C.accentLine or C.borderHover)
        f.check:SetAlpha(d.lock and 0.55 or 1)
        f.hover:SetShown(f:IsMouseOver() and true or false)
    end,
}

-- A row in a card: text at the left, a mono value at the right.    data: text, value, rule, bad, tint, head, tip
Kinds.line = {
    make = function(parent)
        local f = CreateFrame("Frame", nil, parent)
        f.rule = W.RowRule(f, T.Px(f))
        f.value = T.Text(f, "mono", 11, C.dim)
        f.value:SetPoint("RIGHT", -16, 0)
        f.text = T.Text(f, "medium", 12.5, C.quiet)
        f.text:SetPoint("LEFT", 16, 0)
        f.text:SetPoint("RIGHT", f.value, "LEFT", -10, 0)
        return f
    end,
    set = function(f, d)
        f.rule:SetShown(d.rule and true or false)
        f.text:SetText(d.text)
        f.text:SetTextColor(T.RGBA(d.head and C.text or C.quiet))
        f.value:SetText(d.value or "")
        f.value:SetTextColor(T.RGBA(d.tint or C.dim))
    end,
}

-- A set in the list at the left.    data: name, info, bad, current, selected, click
Kinds.set = {
    make = function(parent)
        local f = CreateFrame("Button", nil, parent)
        f.hover = T.Round(f, 7, C.hover)
        f.box = T.Box(f, 7, C.accentSoft, C.accentLine)
        f.now = T.Text(f, "mono", 10, C.good)
        f.now:SetPoint("TOPRIGHT", -12, -11)
        f.name = T.Text(f, "bold", 13, C.label)
        f.name:SetPoint("TOPLEFT", 12, -9)
        f.name:SetPoint("RIGHT", f.now, "LEFT", -8, 0)
        f.info = T.Text(f, "medium", 11.5, C.dim)
        f.info:SetPoint("TOPLEFT", 12, -28)
        f.info:SetPoint("RIGHT", -10, 0)
        f.bad = T.Text(f, "medium", 11.5, C.low)
        f.bad:SetPoint("TOPLEFT", 12, -44)
        f:SetScript("OnEnter", function(self) self.hover:SetShown(not self.data.selected) end)
        f:SetScript("OnLeave", function(self) self.hover:SetShown(false) end)
        f:SetScript("OnClick", function(self) self.data.click() end)
        return f
    end,
    set = function(f, d)
        f.name:SetText(d.name)
        f.info:SetText(d.info)
        f.bad:SetText(d.bad or "")
        f.now:SetText(d.current and "on now" or "")
        f.box:SetShown(d.selected)
        f.hover:SetShown(false)
    end,
}

-- An addon's cost.    data: text, value, frac (0..1, nil for no bar), cpu, when, dim, head, rule
Kinds.cost = {
    make = function(parent)
        local f = CreateFrame("Frame", nil, parent)
        f.rule = W.RowRule(f, T.Px(f))
        f.name = T.Text(f, "semibold", 13, C.label)
        f.name:SetPoint("LEFT", 18, 0)
        f.name:SetWidth(250)
        f.value = T.Text(f, "mono", 12, C.text)
        f.value:SetPoint("RIGHT", -18, 0)
        f.when = T.Text(f, "mono", 10, C.dim)
        f.when:SetPoint("RIGHT", f.value, "LEFT", -8, 0)
        f.cpu = T.Text(f, "mono", 12, C.quiet)
        f.cpu:SetPoint("RIGHT", -160, 0)
        f.track = f:CreateTexture(nil, "ARTWORK")
        f.track:SetColorTexture(T.RGBA(C.track))
        f.track:SetSize(270, 4)
        f.track:SetPoint("LEFT", 286, 0)
        f.fill = f:CreateTexture(nil, "OVERLAY")
        f.fill:SetColorTexture(T.RGBA(C.bone))
        f.fill:SetHeight(4)
        f.fill:SetPoint("LEFT", f.track, "LEFT")
        f:EnableMouse(true)
        f:SetScript("OnEnter", function(self) W.Tip(self, self.data.tip) end)
        f:SetScript("OnLeave", W.HideTip)
        return f
    end,
    set = function(f, d)
        f.rule:SetShown(d.rule and true or false)
        f.name:SetText(d.text)
        f.name:SetTextColor(T.RGBA((d.dim or d.head) and C.dim or C.label))
        f.value:SetText(d.value)
        f.value:SetTextColor(T.RGBA((d.dim or d.head) and C.dim or C.text))
        f.cpu:SetText(d.cpu or "")
        f.cpu:SetTextColor(T.RGBA(d.head and C.dim or C.quiet))
        f.when:SetText(d.when or "")
        f.track:SetShown(d.frac ~= nil)
        f.fill:SetShown(d.frac ~= nil)
        if d.frac then f.fill:SetWidth(math.max(1, 270 * d.frac)) end
    end,
}
