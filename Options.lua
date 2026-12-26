-- GatherPath Forever: the window (/gpf), in the shared look (Theme.lua).
-- Tabs down the left: Routes (the ones you have), New route, Taboo areas, Trails, Display, Following, HUD.
--
-- Layout rules: rows 26 apart; a dropdown after a row label starts at DROP_X;
-- lists that can grow (routes, kinds of node) scroll.

local ADDON, ns = ...
local GP = ns.GP
local T = ns.Theme
local C, Text, FlatButton, Card = T.C, T.Text, T.FlatButton, T.Card

local PAGE_W = T.WINDOW.PAGE_W
local WINDOW_H = T.WINDOW.H + 120   -- taller than the other addons' windows: room for more nodes
local BODY_H = T.BodyHeight(WINDOW_H)
local DROP_X = 52
local COL2 = 270

local refreshers = {}
local function AddRefresher(fn) table.insert(refreshers, fn) end

-- The window's widgets the tests look at
local refs = {}
GP.ui = refs

-- A colored square that opens the game's color picker. get(self) is the color
-- now ({ r, g, b }, nil = nothing to pick), set(self, r, g, b) keeps a new one.
local function Swatch(parent, get, set, title, tip)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(22, 22)
    b.fill = T.Fill(b, { 1, 1, 1, 1 }, "ARTWORK")
    T.Border(b, C.edge)
    function b:Paint(c) self.fill:SetColorTexture(c[1], c[2], c[3], 1) end
    T.Disabler(b, { b })
    b:SetScript("OnClick", function(self)
        local now = not self.disabled and get(self)
        local picker = ColorPickerFrame
        if not (now and picker and picker.SetupColorPickerAndShow) then return end
        local before = { unpack(now) }
        picker:SetupColorPickerAndShow({
            r = before[1], g = before[2], b = before[3], hasOpacity = false,
            swatchFunc = function()
                local r, g, bl = picker:GetColorRGB()
                set(self, r, g, bl)
            end,
            cancelFunc = function()
                set(self, before[1], before[2], before[3])
            end,
        })
    end)
    T.Tooltip(b, title, tip)
    return b
end

---------------------------------------------------------------------------
-- A small "are you sure" window
---------------------------------------------------------------------------
function GP:Confirm(text, yesLabel, onYes)
    local f = self.confirmWindow
    if not f then
        f = CreateFrame("Frame", "GatherPathForeverConfirm", UIParent)
        f:SetSize(380, 130)
        f:SetPoint("CENTER", 0, 80)
        f:SetFrameStrata("FULLSCREEN_DIALOG")
        f:SetToplevel(true)
        f:EnableMouse(true)
        f:Hide()
        table.insert(UISpecialFrames, "GatherPathForeverConfirm")   -- Escape is Cancel
        T.Fill(f, C.win)
        T.Border(f, C.edge)
        f.text = Text(f, "", "GameFontHighlight")
        f.text:SetPoint("TOPLEFT", 16, -16)
        f.text:SetWidth(348)
        f.text:SetWordWrap(true)
        f.no = FlatButton(f, "Cancel", 100)
        f.no:SetPoint("BOTTOMRIGHT", -16, 14)
        f.no:SetScript("OnClick", function() f:Hide() end)
        f.yes = FlatButton(f, "", 120)
        f.yes:SetPoint("RIGHT", f.no, "LEFT", -8, 0)
        self.confirmWindow = f
    end
    f.text:SetText(text)
    f.yes:SetText(yesLabel)
    f.yes:SetScript("OnClick", function()
        f:Hide()
        onYes()
    end)
    f:Show()
    return f
end

---------------------------------------------------------------------------
-- Routes tab
---------------------------------------------------------------------------
local ROW_H = 96
local INFO_W = PAGE_W - 16 - 104 - 40 - 10   -- from under the name to Show and Favourite
-- Every route, sorted by name (then zone, for two with the same name)
local function RoutesListed()
    local out = {}
    for _, r in ipairs(GP.db.routes) do out[#out + 1] = r end
    table.sort(out, function(x, y)
        local a, b = x.name:lower(), y.name:lower()
        if a ~= b then return a < b end
        if x.mapID ~= y.mapID then return GP:MapName(x.mapID) < GP:MapName(y.mapID) end
        return (x.id or 0) < (y.id or 0)
    end)
    return out
end
GP.RoutesListed = RoutesListed

local function BuildRoutes(p)
    local mine = T.LabeledSwitch(p, "Only my professions", 0, -4)
    mine:SetScript("OnClick", function(self)
        GP.db.routesMine = not self:IsOn()
        GP:Changed()
    end)
    T.Tooltip(mine, "Only my professions", "Hide herb routes on a character without Herbalism, and ore routes "
        .. "on one without Mining, on the maps, the HUD and for guidance. A route with herbs and ore shows if you "
        .. "know either. A character with neither profession sees every route. Each route's Show switch stays "
        .. "as you set it.")
    AddRefresher(function() mine:SetOn(GP.db.routesMine) end)
    refs.routesMine = mine

    local make = FlatButton(p, "New route", 110)
    make:SetPoint("TOPRIGHT", 0, 0)
    make:SetScript("OnClick", function()
        GP:NewRouteInWindow(GP:PlayerMap())
    end)
    T.Tooltip(make, "New route", "Make a route, starting in the zone you're in.")
    refs.routesNew = make
    local import = FlatButton(p, "Import", 80)
    import:SetPoint("RIGHT", make, "LEFT", -8, 0)
    import:SetScript("OnClick", function() GP:OpenImport() end)
    T.Tooltip(import, "Import", "Add a route someone shared with you: paste its line of text (it starts with GPR1).")
    refs.routesImport = import

    local holder = CreateFrame("Frame", nil, p)
    holder:SetPoint("TOPLEFT", 0, -34)
    holder:SetSize(PAGE_W, BODY_H - 34)
    local scroll = T.ScrollArea(holder, BODY_H - 34)
    local list = scroll.child
    refs.routesScroll = scroll
    local empty = T.Note(p, "", 0, -44, PAGE_W)
    refs.routesEmpty = empty
    local rows = {}
    refs.routeRows = rows

    local function Row(i)
        if rows[i] then return rows[i] end
        local r = CreateFrame("Frame", nil, list)
        r:SetSize(PAGE_W - 16, ROW_H - 6)
        T.Fill(r, C.card)
        T.Border(r, C.line)
        -- top: color, name, Edit, Rebuild, Delete; below: what it is, Show
        r.swatch = Swatch(r,
            function(b) return b.route and b.route.color end,
            function(b, cr, cg, cb) GP:SetRouteColor(b.route, cr, cg, cb) end,
            "Line color", "Click to pick the color of this route's line.")
        r.swatch:SetPoint("TOPLEFT", 10, -8)
        r.name = T.EditBox(r, 120)
        r.name:SetPoint("LEFT", r.swatch, "RIGHT", 8, 0)
        local function rename(self)
            if r.route and self:GetText() ~= r.route.name then GP:RenameRoute(r.route, self:GetText()) end
            if r.route then self:SetText(r.route.name) end
        end
        r.name:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
        r.name:SetScript("OnEditFocusLost", rename)
        r.edit = FlatButton(r, "Edit", 54, 20)
        r.edit:SetPoint("LEFT", r.name, "RIGHT", 8, 0)
        r.edit:SetScript("OnClick", function(self)
            if self.disabled or not r.route then return end
            GP:EditRouteInWindow(r.route)
        end)
        T.Disabler(r.edit, { r.edit })
        T.Tooltip(r.edit, "Edit", "Change this route's zone, nodes, name and pass distance, "
            .. "then find its loop again.")
        r.rebuild = FlatButton(r, "Rebuild", 70, 20)
        r.rebuild:SetPoint("LEFT", r.edit, "RIGHT", 6, 0)
        r.rebuild:SetScript("OnClick", function(self)
            if self.disabled or not r.route then return end
            GP:RebuildRoute(r.route)
        end)
        T.Disabler(r.rebuild, { r.rebuild })
        T.Tooltip(r.rebuild, "Rebuild", "Reads this route's nodes from GatherMate2 again (it may know more by now) "
            .. "and finds the shortest loop again.")
        r.reverse = FlatButton(r, "Reverse", 70, 20)
        r.reverse:SetPoint("LEFT", r.rebuild, "RIGHT", 6, 0)
        r.reverse:SetScript("OnClick", function(self)
            if self.disabled or not r.route then return end
            GP:ReverseRoute(r.route)
        end)
        T.Disabler(r.reverse, { r.reverse })
        T.Tooltip(r.reverse, "Reverse", "Ride this loop the other way round. The arrows and the TomTom waypoint "
            .. "follow, and Rebuild keeps the new way round.")
        r.share = FlatButton(r, "Share", 58, 20)
        r.share:SetPoint("LEFT", r.reverse, "RIGHT", 6, 0)
        r.share:SetScript("OnClick", function(self)
            if self.disabled or not r.route then return end
            GP:OpenShare(r.route)
        end)
        T.Disabler(r.share, { r.share })
        T.Tooltip(r.share, "Share", "Copy this route as one line of text, or send it to your party or a player "
            .. "who has GatherPath. It goes as you ride it, in the same order.")
        r.delete = FlatButton(r, "Delete", 60, 20)
        r.delete:SetPoint("LEFT", r.share, "RIGHT", 6, 0)
        r.info = Text(r, "", "GameFontDisableSmall")
        r.info:SetPoint("TOPLEFT", 40, -38)
        r.info:SetWidth(INFO_W)
        r.info:SetWordWrap(true)
        r.show = T.LabeledSwitch(r, "Show", PAGE_W - 16 - 104, -40)
        r.show:SetScript("OnClick", function(self)
            if r.route then GP:SetRouteShown(r.route, not self:IsOn()) end
        end)
        T.Tooltip(r.show, "Show", "Draw this route on the world map and the minimap.")
        r.fav = T.LabeledSwitch(r, "Favourite", PAGE_W - 16 - 104, -66)
        r.fav:SetScript("OnClick", function(self)
            if r.route then GP:SetFavourite(r.route, not self:IsOn()) end
        end)
        T.Tooltip(r.fav, "Favourite", "When you come into this zone, show this route and hide the zone's "
            .. "other routes. One favourite per zone; leave them all off and nothing changes on its own.")
        r.delete:SetScript("OnClick", function()
            local route = r.route
            if not route then return end
            GP:Confirm(("Delete the route |cffffd100%s|r?"):format(route.name), "Delete",
                function() GP:DeleteRoute(route) end)
        end)
        rows[i] = r
        return r
    end

    AddRefresher(function()
        GP:EndIdleRuns()
        local routes = RoutesListed()
        local y = 0
        for i, route in ipairs(routes) do
            local r = Row(i)
            r.route = route
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", 0, -y)
            r:Show()
            y = y + ROW_H
        end
        for i, route in ipairs(routes) do
            local r = rows[i]
            r.swatch.route = route
            r.swatch:Paint(route.color)
            if not r.name:HasFocus() then r.name:SetText(route.name) end
            r.show:SetOn(route.shown)
            r.show:SetAlpha(GP:ForMe(route) and 1 or 0.4)   -- hidden here by Only my professions
            r.fav:SetOn(route.favourite)
            if route.working then
                r.info:SetText("Working out the shortest loop...")
            else
                local kinds = {}
                for kind, names in pairs(route.kinds) do
                    if next(names) then kinds[#kinds + 1] = GP:KindName(kind) end
                end
                table.sort(kinds)
                -- two short lines, so nothing is cut off
                local line2 = "\n" .. GP:LapTime(route):gsub("^%l", string.upper) .. " a lap"
                    .. (GP.db.speed and "" or " on foot")
                    .. (route.minutes and (" (" .. route.minutes .. " min run)") or "")
                    .. ((route.sight or 0) > 0 and ("  -  passes within " .. route.sight .. " yards") or "")
                local stats = GP:StatsText(route)
                local line3 = "\n" .. (stats ~= "" and stats or "No nodes gathered on it yet")
                if not GP:ForMe(route) then
                    line3 = line3 .. "  -  |cffff8040hidden: not this character's profession|r"
                end
                r.info:SetText(("%s  -  %d nodes  -  %s round  -  %s%s%s"):format(GP:MapName(route.mapID),
                    GP:RouteNodes(route),
                    GP.FormatYards(route.length or GP:RouteLength(route)), table.concat(kinds, ", "), line2, line3))
            end
            r.rebuild:SetDisabled(GP:Busy())
            r.edit:SetDisabled(route.working)
            r.reverse:SetDisabled(route.working or GP:NodeCount(route) < 3)
            r.share:SetDisabled(route.working or GP:NodeCount(route) < 2)
        end
        for i = #routes + 1, #rows do rows[i]:Hide(); rows[i].route = nil end
        scroll:SetContent(PAGE_W - 16, math.max(1, y), true)
        if #routes == 0 then
            empty:SetText(GP:HasGatherMate()
                and "No routes yet. Click New route to make one."
                or "GatherPath needs GatherMate2, where the herb and ore nodes come from. Install it from CurseForge, then /reload.")
        else
            empty:SetText("")
        end
    end)
end

---------------------------------------------------------------------------
-- New route tab (also where a route is edited)
---------------------------------------------------------------------------
-- What's picked. Opening the tab starts it blank (ResetNew); Edit fills it
-- from a route (EditInWindow) and Save changes that route.
local newZone, picked, newSight, editing = nil, {}, nil, nil
local newMinutes = 0   -- timed run: minutes a lap (0 = the whole zone)
local nameBox
local prefixZone   -- the zone whose "Zone - " the name box was started with

-- A new route's name starts with its zone: "The Barrens - "
local function Prefix(mapID) return mapID and (GP:MapName(mapID) .. " - ") or "" end
local function Trim(text) return (text or ""):match("^%s*(.-)%s*$") end
-- Only the zone (or nothing) typed: the rest is made from the nodes picked
local function OnlyPrefix(text, mapID)
    local t = Trim(text)
    return t == "" or (mapID and t == Trim(Prefix(mapID)))
end

local function Sight() return newSight or GP.DEFAULTS.sight end

local function ResetNew()
    newZone, picked, newSight, editing, prefixZone = nil, {}, nil, nil, nil
    newMinutes = 0
    if nameBox then nameBox:SetText(""); nameBox:ClearFocus() end
end

local function EditInWindow(route)
    newZone, newSight, editing, prefixZone = route.mapID, route.sight or 0, route, route.mapID
    newMinutes = route.minutes or 0
    picked = {}
    for kind, names in pairs(route.kinds) do
        for n in pairs(names) do
            picked[kind] = picked[kind] or {}
            picked[kind][n] = true
        end
    end
    nameBox:SetText(route.name)
    nameBox:ClearFocus()
end

local function BuildNew(p, page)
    T.RowLabel(p, "Zone", 0, 0)
    local zone = T.Dropdown(p, 220, {}, function(k) return k and GP:MapName(k) or "Pick a zone" end,
        function() return newZone end, function(k)
            if k ~= newZone then newZone, picked = k, {} end
            GP:RefreshConfig()
        end)
    zone:SetPoint("TOPLEFT", DROP_X, 0)
    zone.menuScroll = 300
    refs.newZone = zone
    local only = T.LabeledSwitch(p, "Only what I can gather", 372, -4)
    only:SetScript("OnClick", function(self)
        GP.db.onlyGather = not self:IsOn()
        GP:RefreshConfig()
    end)
    T.Tooltip(only, "Only what I can gather", "List only the herbs and ore this character can gather now: none "
        .. "of the other profession, and none above your skill (red). Ones it hides are left out of the route.\n\n"
        .. "Colours are your skill against the node, as in the game: |cffff4040red|r can't gather yet, "
        .. "|cffff8040orange|r always a skill-up, |cffffff00yellow|r usually, |cff40c040green|r rarely, "
        .. "|cff808080grey|r never.")
    refs.onlyGather = only
    local here = FlatButton(p, "My zone", 80)
    here:SetPoint("LEFT", zone, "RIGHT", 8, 0)
    here:SetScript("OnClick", function()
        local m = GP:PlayerMap()
        if m and m ~= newZone then newZone, picked = m, {} end
        GP:RefreshConfig()
    end)
    T.Tooltip(here, "My zone", "Pick the zone you're in.")
    refs.myZone = here

    local LIST_H = 210 + (WINDOW_H - T.WINDOW.H)
    local holder = CreateFrame("Frame", nil, p)
    holder:SetPoint("TOPLEFT", 0, -34)
    holder:SetSize(PAGE_W, LIST_H)
    T.Fill(holder, C.card)
    T.Border(holder, C.line)
    local inner = CreateFrame("Frame", nil, holder)
    inner:SetPoint("TOPLEFT", 10, -8)
    inner:SetPoint("BOTTOMRIGHT", -4, 8)
    local scroll = T.ScrollArea(inner, LIST_H - 16)
    local list = scroll.child
    local note = T.Note(holder, "", 12, -12, PAGE_W - 24)
    refs.newNote = note
    local heads, switches = {}, {}
    refs.kindSwitches = switches
    refs.kindHeads = heads

    -- below the list: name, passes within, lap time, make (or save and cancel)
    local y = -34 - LIST_H - 14
    T.RowLabel(p, "Name", 0, y)
    local name = T.EditBox(p, 300)
    name:SetPoint("TOPLEFT", DROP_X, y)
    nameBox = name
    -- grey hint after the zone: the rest of the name, made from what's picked
    local hint = Text(name, "", "GameFontDisableSmall")
    local measure = Text(name, "", "GameFontHighlightSmall")
    measure:Hide()
    local function ShowHint()
        local text = name:GetText()
        local on = not name:HasFocus() and OnlyPrefix(text, newZone)
        if on then
            measure:SetText(text)
            local w = measure:GetStringWidth()
            hint:ClearAllPoints()
            hint:SetPoint("LEFT", 6 + (type(w) == "number" and w or 0), 0)
        end
        hint:SetShown(on)
    end
    name:SetScript("OnEditFocusGained", function() hint:Hide() end)
    name:SetScript("OnEditFocusLost", ShowHint)
    name:SetScript("OnTextChanged", ShowHint)
    refs.newName = name
    refs.newHint = hint

    local sight = T.Slider(p, "Route passes within", 0, y - 36, 300, Sight,
        function(v) newSight = v end,
        GP.RANGES.sight[1], GP.RANGES.sight[2], " yards", 5, nil, "Off")
    T.Tooltip(sight, "Route passes within",
        "With Find Herbs or Find Minerals on, you see a node on the minimap before you reach it. "
        .. "The route only has to come this close to each node, so it cuts corners and is shorter, "
        .. "and nodes close together become one stop. Off takes you right up to every node.")
    AddRefresher(sight.Refresh)
    refs.sightSlider = sight

    local rm = GP.RUN_MINUTES
    local minutes = T.Slider(p, "Lap time", 0, y - 80, 300, function() return newMinutes end,
        function(v) newMinutes = v end, rm[1], rm[2], " min", rm[3], nil, "Whole zone")
    T.Tooltip(minutes, "Lap time",
        "For a shorter run: pick how long one lap should take, and the route goes round the busiest part "
        .. "of the zone, with as many of your nodes as fit in that time. Riding time at your mount's speed "
        .. "(on foot until you've ridden), not counting stops to gather. Whole zone takes in every node.")
    AddRefresher(minutes.Refresh)
    refs.minutesSlider = minutes

    local make = FlatButton(p, "Make route", 130, 26)
    make:SetPoint("TOPRIGHT", 0, y - 40)
    refs.makeButton = make
    make:SetScript("OnClick", function(self)
        if self.disabled then return end
        local kinds = {}
        for kind, names in pairs(picked) do
            for n, on in pairs(names) do
                if on and not GP:IsSkipped(n) then
                    kinds[kind] = kinds[kind] or {}
                    kinds[kind][n] = true
                end
            end
        end
        local typed = name:GetText()
        if OnlyPrefix(typed, newZone) then typed = Prefix(newZone) .. GP:RouteName(newZone, kinds) end
        local opts = { mapID = newZone, kinds = kinds, name = typed, sight = Sight(), minutes = newMinutes }
        local route
        if editing then
            route = GP:EditRoute(editing, opts) and editing
        else
            route = GP:NewRoute(opts)
        end
        if route then
            ResetNew()
            GP:OpenConfig("routes")
        end
    end)
    T.Disabler(make, { make })

    local cancel = FlatButton(p, "Cancel", 130, 22)
    cancel:SetPoint("TOPRIGHT", 0, y - 74)
    cancel:SetScript("OnClick", function()
        local route = editing
        ResetNew()
        GP:OpenConfig("routes")
    end)
    T.Tooltip(cancel, "Cancel", "Leave the route as it was.")
    refs.cancelButton = cancel

    -- a kind's heading, with Select all (Clear all once every node of it is on)
    local function Head(i)
        if heads[i] then return heads[i] end
        local h = Text(list, "", "GameFontNormalSmall", C.orange)
        local all = FlatButton(list, "Select all", 84, 18)
        all:SetScript("OnClick", function(self)
            local kind, entries = self.kind, self.entries
            if not kind then return end
            local on = not self.allOn
            picked[kind] = picked[kind] or {}
            for _, e in ipairs(entries) do
                if not e.skip then picked[kind][e.name] = on or nil end
            end
            GP:RefreshConfig()
        end)
        T.Tooltip(all, "Select all", "Switch on every node of this kind (click again to switch them all off). "
            .. "Nodes on your skip list stay off.")
        h.all = all
        heads[i] = h
        return h
    end
    local function Switch(i)
        if switches[i] then return switches[i] end
        local sw = T.LabeledSwitch(list, "", 0, 0, 200)
        sw:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        sw:SetScript("OnClick", function(self, button)
            local e = self.entry
            if not e then return end
            picked[e.kind] = picked[e.kind] or {}
            if button == "RightButton" then
                -- on or off the skip list (in every zone)
                local skip = not GP:IsSkipped(e.name)
                if skip then picked[e.kind][e.name] = nil end
                GP:SetSkipped(e.name, skip)
                GP.Print(skip and ("|cffffd100%s|r is skipped: no route uses it. Routes that had it drop it when "
                    .. "you Rebuild them. Right-click it again to stop skipping it."):format(e.name)
                    or ("|cffffd100%s|r is no longer skipped."):format(e.name))
                return
            end
            if GP:IsSkipped(e.name) then
                GP:SetSkipped(e.name, false)   -- clicking a skipped node takes it off the list and picks it
                picked[e.kind][e.name] = true
            else
                picked[e.kind][e.name] = not self:IsOn() or nil
            end
            GP:RefreshConfig()
        end)
        T.Tooltip(sw, nil, "Click to put this node in the route. Right-click to skip it everywhere "
            .. "(for poor or wilted nodes): Select all, new nodes and rebuilt routes leave it out.")
        switches[i] = sw
        return sw
    end

    AddRefresher(function()
        -- the route being edited was deleted meanwhile
        if editing then
            local found = false
            for _, r in ipairs(GP.db.routes) do if r == editing then found = true end end
            if not found then ResetNew() end
        end
        page.title:SetText(editing and "Edit route" or "New route")
        zone.keys = GP:GatherZones()
        zone:Refresh()
        only:SetOn(GP.db.onlyGather)
        local all = newZone and GP:ZoneNodes(newZone) or {}
        -- each herb and vein's skill colour; with Only what I can gather, the red ones go
        local skills = {}
        for kind in pairs(GP.SKILL_KINDS) do skills[kind] = GP:GatherSkill(kind) or false end
        local nodes, hidden = {}, 0
        for _, e in ipairs(all) do
            local color, can = GP:NodeColor(e.kind, e.name, skills)
            e.color = color
            if GP.db.onlyGather and not can then
                hidden = hidden + 1
                if picked[e.kind] then picked[e.kind][e.name] = nil end
            else
                nodes[#nodes + 1] = e
            end
        end
        local yy, nh, ns_, col = 0, 0, 0, 0
        local lastKind
        for _, e in ipairs(nodes) do
            if e.kind ~= lastKind then
                if col == 1 then yy = yy - 26 end
                col = 0
                nh = nh + 1
                local h = Head(nh)
                h:ClearAllPoints()
                local top = yy - (nh > 1 and 6 or 0)
                h:SetPoint("TOPLEFT", 0, top - 4)
                local skill = skills[e.kind]
                h:SetText(GP:KindName(e.kind):upper() .. (skill and ("  |cff8a8070(skill " .. skill .. ")|r") or ""))
                h:Show()
                h.all:ClearAllPoints()
                h.all:SetPoint("TOPLEFT", PAGE_W - 30 - 84 - 8, top)   -- inside the list, not above its top
                h.all.kind, h.all.entries = e.kind, {}
                h.all:Show()
                yy = top - 24
                lastKind = e.kind
            end
            local hl = heads[nh].all.entries
            hl[#hl + 1] = e
            ns_ = ns_ + 1
            local sw = Switch(ns_)
            sw.entry = e
            sw:ClearAllPoints()
            sw:SetPoint("TOPLEFT", col == 0 and 0 or COL2 - 10, yy)
            if e.skip then
                sw.label:SetText(("|cff8a8070%s (%d) - skipped|r"):format(e.name, e.count))
            elseif e.color then
                sw.label:SetText(("|cff%s%s|r |cff8a8070(%d)|r"):format(GP.SKILL_COLORS[e.color], e.name, e.count))
            else
                sw.label:SetText(("%s |cff8a8070(%d)|r"):format(e.name, e.count))
            end
            T.ClickableLabel(sw, sw.label)
            sw:SetOn(not e.skip and picked[e.kind] and picked[e.kind][e.name] or false)
            sw:Show()
            sw.label:Show()
            if col == 1 then yy = yy - 26 end
            col = 1 - col
        end
        if col == 1 then yy = yy - 26 end
        for i = 1, nh do
            local b = heads[i].all
            b.allOn = true
            for _, e in ipairs(b.entries) do
                if not e.skip and not (picked[b.kind] and picked[b.kind][e.name]) then b.allOn = false end
            end
            b:SetText(b.allOn and "Clear all" or "Select all")
        end
        for i = nh + 1, #heads do heads[i]:Hide(); heads[i].all:Hide(); heads[i].all.kind = nil end
        for i = ns_ + 1, #switches do switches[i]:Hide(); switches[i].label:Hide(); switches[i].entry = nil end
        scroll:SetContent(PAGE_W - 30, math.max(1, -yy), true)

        if not GP:HasGatherMate() then
            note:SetText("GatherPath needs GatherMate2, where the herb and ore nodes come from. "
                .. "Install it from CurseForge, then /reload.")
        elseif not newZone then
            note:SetText("Pick a zone above, or click My zone for the one you're in.")
        elseif #all == 0 then
            note:SetText("GatherMate2 has no nodes in " .. GP:MapName(newZone) .. " yet. Gather there (or import "
                .. "GatherMate2 data), then come back.")
        elseif #nodes == 0 then
            note:SetText(("This character can't gather any of the %d kinds of node GatherMate2 has in %s yet. "
                .. "Turn off Only what I can gather to see them."):format(hidden, GP:MapName(newZone)))
        else
            note:SetText("")
        end

        local any = GP:AnyPicked(picked)
        local kinds = {}
        for kind, names in pairs(picked) do if next(names) then kinds[kind] = names end end
        -- start the name with the zone, and follow a zone change while only that's there
        if not editing and newZone ~= prefixZone then
            if OnlyPrefix(name:GetText(), prefixZone) then name:SetText(Prefix(newZone)) end
            prefixZone = newZone
        end
        if newZone then
            hint:SetText(any and GP:RouteName(newZone, kinds) or "(made from what you pick)")
        else
            hint:SetText("Name (made from what you pick)")
        end
        ShowHint()
        make:SetDisabled(not any or GP:Busy())
        make:SetText(GP:Busy() and "Working..." or editing and "Save changes" or "Make route")
        cancel:SetShown(editing ~= nil)
    end)
end

---------------------------------------------------------------------------
-- Taboo areas tab: the areas in a zone, Draw a taboo area, Delete
---------------------------------------------------------------------------
local tabooZone   -- the map whose taboo areas are listed
local TABOO_ROW = 30

local function TabooZoneChoices()
    local seen, list = {}, {}
    local function Add(m) if m and not seen[m] then seen[m] = true; list[#list + 1] = m end end
    for _, m in ipairs(GP:GatherZones()) do Add(m) end
    for m in pairs(GP.db.taboos) do Add(m) end
    for _, m in ipairs(GP:RouteZones()) do Add(m) end
    Add(GP:PlayerMap())
    table.sort(list, function(a, b) return GP:MapName(a) < GP:MapName(b) end)
    return list
end

-- About how big an area is, in yards across and down
local function AreaSize(mapID, xy)
    local w, h = GP:MapYards(mapID)
    w, h = w or 1500, h or 1000
    local x1, y1, x2, y2 = 1, 1, 0, 0
    for k = 1, #xy, 2 do
        x1, x2 = math.min(x1, xy[k]), math.max(x2, xy[k])
        y1, y2 = math.min(y1, xy[k + 1]), math.max(y2, xy[k + 1])
    end
    return math.floor((x2 - x1) * w + 0.5), math.floor((y2 - y1) * h + 0.5)
end

local function BuildTaboo(p)
    T.RowLabel(p, "Zone", 0, 0)
    local zone = T.Dropdown(p, 300, {}, function(k) return k and GP:MapName(k) or "Pick a zone" end,
        function() return tabooZone end, function(k) tabooZone = k; GP:RefreshConfig() end)
    zone:SetPoint("TOPLEFT", DROP_X, 0)
    zone.menuScroll = 300
    refs.tabooZone = zone
    local here = FlatButton(p, "My zone", 90)
    here:SetPoint("LEFT", zone, "RIGHT", 8, 0)
    here:SetScript("OnClick", function()
        tabooZone = GP:PlayerMap()
        GP:RefreshConfig()
    end)
    T.Tooltip(here, "My zone", "Pick the zone you're in.")
    refs.tabooMyZone = here

    T.Note(p, "A taboo area is a part of a zone your routes stay out of, like the mountains in Eastern "
        .. "Plaguelands. No node inside it is used, and the route's line goes round it. Draw one on the "
        .. "world map: the routes in that zone are then worked out again.", 0, -34, PAGE_W)

    local draw = FlatButton(p, "Draw a taboo area", 180, 24)
    draw:SetPoint("TOPLEFT", 0, -92)
    draw:SetScript("OnClick", function(self)
        if self.disabled then return end
        GP:StartTaboo(tabooZone)
    end)
    T.Tooltip(draw, "Draw a taboo area", "Opens the world map on this zone. Left-click for each corner of "
        .. "the area, right-click to take the last one back, then click Finish at the top of the map.")
    T.Disabler(draw, { draw })
    refs.tabooDraw = draw

    local show = T.LabeledSwitch(p, "Show on the world map", COL2, -96)
    show:SetScript("OnClick", function(self)
        GP.db.tabooShow = not self:IsOn()
        GP:Changed()
    end)
    T.Tooltip(show, "Show on the world map", "Draw the taboo areas on the world map, red and hatched. "
        .. "They're always shown while you're drawing one.")
    refs.tabooShow = show

    local LIST_Y = -130
    local holder = CreateFrame("Frame", nil, p)
    holder:SetPoint("TOPLEFT", 0, LIST_Y)
    holder:SetSize(PAGE_W, BODY_H + LIST_Y)
    T.Fill(holder, C.card)
    T.Border(holder, C.line)
    local inner = CreateFrame("Frame", nil, holder)
    inner:SetPoint("TOPLEFT", 10, -8)
    inner:SetPoint("BOTTOMRIGHT", -4, 8)
    local scroll = T.ScrollArea(inner, BODY_H + LIST_Y - 16)
    local list = scroll.child
    local empty = T.Note(holder, "", 12, -12, PAGE_W - 24)
    refs.tabooEmpty = empty
    local rows = {}
    refs.tabooRows = rows

    local function Row(i)
        if rows[i] then return rows[i] end
        local r = CreateFrame("Frame", nil, list)
        r:SetSize(PAGE_W - 30, TABOO_ROW - 4)
        r.text = Text(r, "", "GameFontHighlight")
        r.text:SetPoint("LEFT", 4, 0)
        r.del = FlatButton(r, "Delete", 80, 20)
        r.del:SetPoint("RIGHT", 0, 0)
        r.del:SetScript("OnClick", function(self)
            local m, idx = self.mapID, self.index
            if not (m and idx) then return end
            GP:Confirm(("Delete taboo area %d in |cffffd100%s|r? Your routes there are worked out again."):format(
                idx, GP:MapName(m)), "Delete", function() GP:DeleteTaboo(m, idx) end)
        end)
        T.Tooltip(r.del, "Delete", "Delete this taboo area. The routes in this zone are worked out again without it.")
        r.view = FlatButton(r, "Show", 80, 20)
        r.view:SetPoint("RIGHT", r.del, "LEFT", -8, 0)
        r.view:SetScript("OnClick", function(self)
            if not self.mapID then return end
            if GP.config then GP.config:Hide() end
            if OpenWorldMap then pcall(OpenWorldMap, self.mapID) end
        end)
        T.Tooltip(r.view, "Show", "Open the world map on this zone.")
        rows[i] = r
        return r
    end

    AddRefresher(function()
        if not tabooZone then tabooZone = GP:PlayerMap() end
        zone.keys = TabooZoneChoices()
        zone:Refresh()
        show:SetOn(GP.db.tabooShow)
        draw:SetDisabled(not tabooZone)
        draw:SetText(GP.drawing and GP.drawing.mapID == tabooZone and "Keep drawing" or "Draw a taboo area")
        local areas = tabooZone and GP:Taboos(tabooZone) or {}
        for i, xy in ipairs(areas) do
            local r = Row(i)
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", 0, -(i - 1) * TABOO_ROW)
            local aw, ah = AreaSize(tabooZone, xy)
            r.text:SetText(("Area %d  |cff8a8070-  %d corners, about %d x %d yards|r"):format(i, #xy / 2, aw, ah))
            r.del.mapID, r.del.index = tabooZone, i
            r.view.mapID = tabooZone
            r:Show()
        end
        for i = #areas + 1, #rows do rows[i]:Hide(); rows[i].del.index = nil end
        scroll:SetContent(PAGE_W - 30, math.max(1, #areas * TABOO_ROW), true)
        if not tabooZone then
            empty:SetText("Pick a zone above, or click My zone for the one you're in.")
        elseif #areas == 0 then
            empty:SetText("No taboo areas in " .. GP:MapName(tabooZone) .. " yet. Click Draw a taboo area.")
        else
            empty:SetText("")
        end
    end)
end

---------------------------------------------------------------------------
-- Trails tab (since 1.22.0): record a trail, the trails in a zone, Delete
---------------------------------------------------------------------------
local trailZone   -- the map whose trails are listed
local TRAIL_ROW = 30

local function TrailZoneChoices()
    local seen, list = {}, {}
    local function Add(m) if m and not seen[m] then seen[m] = true; list[#list + 1] = m end end
    for _, m in ipairs(GP:GatherZones()) do Add(m) end
    for m in pairs(GP.db.trails) do Add(m) end
    for _, m in ipairs(GP:RouteZones()) do Add(m) end
    Add(GP:PlayerMap())
    table.sort(list, function(a, b) return GP:MapName(a) < GP:MapName(b) end)
    return list
end

local function BuildTrails(p)
    T.RowLabel(p, "Zone", 0, 0)
    local zone = T.Dropdown(p, 300, {}, function(k) return k and GP:MapName(k) or "Pick a zone" end,
        function() return trailZone end, function(k) trailZone = k; GP:RefreshConfig() end)
    zone:SetPoint("TOPLEFT", DROP_X, 0)
    zone.menuScroll = 300
    refs.trailZone = zone
    local here = FlatButton(p, "My zone", 90)
    here:SetPoint("LEFT", zone, "RIGHT", 8, 0)
    here:SetScript("OnClick", function()
        trailZone = GP:PlayerMap()
        GP:RefreshConfig()
    end)
    T.Tooltip(here, "My zone", "Pick the zone you're in.")
    refs.trailMyZone = here

    T.Note(p, "GatherPath knows the land in Eastern Kingdoms, Kalimdor and Zephras Isle, so routes go round "
        .. "mountains, cliffs and lakes. Where a route still goes the wrong way, record a trail: walk or ride "
        .. "the way you'd really go, then stop. Routes in that zone then follow your trails.", 0, -34, PAGE_W)

    local rec = FlatButton(p, "Record a trail", 180, 24)
    rec:SetPoint("TOPLEFT", 0, -92)
    rec:SetScript("OnClick", function()
        GP:ToggleTrail()
        if GP:IsRecording() then trailZone = GP.recording.mapID end
        GP:RefreshConfig()
    end)
    T.Tooltip(rec, "Record a trail", "Starts recording where you are. Walk or ride your loop (roads, "
        .. "paths, the way round the hills), then click Stop recording, or type /gpf trail. "
        .. "You can also set a key for it in Key Bindings, AddOns.")
    refs.trailRecord = rec

    local show = T.LabeledSwitch(p, "Show on the world map", COL2, -96)
    show:SetScript("OnClick", function(self)
        GP.db.trailShow = not self:IsOn()
        GP:Changed()
    end)
    T.Tooltip(show, "Show on the world map", "Draw your trails on the world map, in orange. "
        .. "The one you're recording is always shown.")
    refs.trailShow = show

    local land = T.LabeledSwitch(p, "Go round mountains, cliffs and lakes", 0, -130)
    land:SetScript("OnClick", function(self)
        GP:SetTerrain(not self:IsOn())
        GP:RefreshConfig()
    end)
    T.Tooltip(land, "Go round mountains, cliffs and lakes", "Routes walk the land as it really is, from "
        .. "GatherPath's built-in maps of Eastern Kingdoms, Kalimdor and Zephras Isle. Turn it off for "
        .. "straight lines between nodes (your trails and taboo areas still count). Your routes there are "
        .. "worked out again.")
    refs.terrain = land

    local LIST_Y = -164
    local holder = CreateFrame("Frame", nil, p)
    holder:SetPoint("TOPLEFT", 0, LIST_Y)
    holder:SetSize(PAGE_W, BODY_H + LIST_Y)
    T.Fill(holder, C.card)
    T.Border(holder, C.line)
    local inner = CreateFrame("Frame", nil, holder)
    inner:SetPoint("TOPLEFT", 10, -8)
    inner:SetPoint("BOTTOMRIGHT", -4, 8)
    local scroll = T.ScrollArea(inner, BODY_H + LIST_Y - 16)
    local list = scroll.child
    local empty = T.Note(holder, "", 12, -12, PAGE_W - 24)
    refs.trailEmpty = empty
    local rows = {}
    refs.trailRows = rows

    local function Row(i)
        if rows[i] then return rows[i] end
        local r = CreateFrame("Frame", nil, list)
        r:SetSize(PAGE_W - 30, TRAIL_ROW - 4)
        r.text = Text(r, "", "GameFontHighlight")
        r.text:SetPoint("LEFT", 4, 0)
        r.del = FlatButton(r, "Delete", 80, 20)
        r.del:SetPoint("RIGHT", 0, 0)
        r.del:SetScript("OnClick", function(self)
            local m, idx = self.mapID, self.index
            if not (m and idx) then return end
            GP:Confirm(("Delete trail %d in |cffffd100%s|r? Your routes there are worked out again."):format(
                idx, GP:MapName(m)), "Delete", function() GP:DeleteTrail(m, idx) end)
        end)
        T.Tooltip(r.del, "Delete", "Delete this trail. The routes in this zone are worked out again without it.")
        r.view = FlatButton(r, "Show", 80, 20)
        r.view:SetPoint("RIGHT", r.del, "LEFT", -8, 0)
        r.view:SetScript("OnClick", function(self)
            if not self.mapID then return end
            if GP.config then GP.config:Hide() end
            if OpenWorldMap then pcall(OpenWorldMap, self.mapID) end
        end)
        T.Tooltip(r.view, "Show", "Open the world map on this zone.")
        rows[i] = r
        return r
    end

    AddRefresher(function()
        if not trailZone then trailZone = GP:PlayerMap() end
        zone.keys = TrailZoneChoices()
        zone:Refresh()
        show:SetOn(GP.db.trailShow)
        land:SetOn(GP.db.terrain)
        rec:SetText(GP:IsRecording() and "Stop recording" or "Record a trail")
        local trails = trailZone and GP:Trails(trailZone) or {}
        for i, xy in ipairs(trails) do
            local r = Row(i)
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", 0, -(i - 1) * TRAIL_ROW)
            r.text:SetText(("Trail %d  |cff8a8070-  about %s|r"):format(i, GP.FormatYards(GP:TrailYards(trailZone, xy))))
            r.del.mapID, r.del.index = trailZone, i
            r.view.mapID = trailZone
            r:Show()
        end
        for i = #trails + 1, #rows do rows[i]:Hide(); rows[i].del.index = nil end
        scroll:SetContent(PAGE_W - 30, math.max(1, #trails * TRAIL_ROW), true)
        if not trailZone then
            empty:SetText("Pick a zone above, or click My zone for the one you're in.")
        elseif #trails == 0 then
            empty:SetText(GP:IsRecording() and "Recording... walk your loop, then click Stop recording."
                or ("No trails in " .. GP:MapName(trailZone) .. " yet. Go there and click Record a trail."))
        else
            empty:SetText("")
        end
    end)
end

-- Opens the Taboo areas tab on this zone (after drawing or cancelling)
function GP:TabooTabInWindow(mapID)
    tabooZone = mapID
    self:OpenConfig("taboo")
end

---------------------------------------------------------------------------
-- Display tab
---------------------------------------------------------------------------
local function Setting(parent, text, x, y, key, tip, after)
    local sw = T.LabeledSwitch(parent, text, x, y)
    sw:SetScript("OnClick", function(self)
        GP.db[key] = not self:IsOn()
        if after then after() end
        GP:Changed()
    end)
    if tip then T.Tooltip(sw, text, tip) end
    AddRefresher(function() sw:SetOn(GP.db[key]) end)
    return sw
end

local function Slider(parent, text, x, y, key, suffix, tip)
    local r = GP.RANGES[key]
    local step = GP.STEPS[key] or 1
    local s = T.Slider(parent, text, x, y, 244,
        function() return GP.db[key] end,
        function(v) GP.db[key] = v; GP:Changed() end,
        r[1], r[2], suffix, step, step < 1 and "%.1f" or nil)
    if tip then T.Tooltip(s, text, tip) end
    AddRefresher(s.Refresh)
    return s
end

-- "Each route's own color" and, under it, the one color for every line on
-- that map ("world" or "minimap"), greyed out while routes keep their own
local function LineColor(parent, x, y, where, place)
    local key = where .. "RouteColor"
    local sw = Setting(parent, "Each route's own color", x, y, key,
        "Draw each route " .. place .. " in the color it has on the Routes tab. "
        .. "Turn this off to draw every route there in the color below.")
    local swatch = Swatch(parent,
        function() return GP.db[where .. "Color"] end,
        function(_, r, g, b) GP:SetLineColor(where, r, g, b) end,
        "Line color", "Click to pick the color of every route's line " .. place
        .. ". Turn off Each route's own color to use it.")
    swatch:SetPoint("TOPLEFT", x, y - 28)
    local label = Text(parent, "Line color", "GameFontHighlight")
    label:SetPoint("LEFT", swatch, "RIGHT", 8, 0)
    AddRefresher(function()
        swatch:Paint(GP.db[where .. "Color"])
        swatch:SetDisabled(GP.db[key])
        label:SetAlpha(GP.db[key] and 0.4 or 1)
    end)
    return sw, swatch
end

-- A line style dropdown (Solid, Dashed, Dotted) for one map: key worldStyle or minimapStyle
local function StyleDropdown(parent, x, y, key, place)
    T.RowLabel(parent, "Style", x, y)
    local dd = T.Dropdown(parent, 150, GP.LINE_STYLES, function(k) return GP.LINE_STYLE_NAMES[k] or k end,
        function() return GP.db[key] end,
        function(k) GP.db[key] = k; GP:Changed() end)
    dd:SetPoint("TOPLEFT", x + 44, y)
    T.Tooltip(dd, "Line style", "Solid, dashed or dotted lines " .. place .. ".")
    AddRefresher(dd.Refresh)
    return dd
end

local function BuildDisplay(p)
    local card = Card(p, "Lines", 0, 0, PAGE_W, 248)
    refs.worldSwitch = Setting(card, "On the world map", 12, -30, "worldMap",
        "Draw the routes on the world map, on their zone's map (and thinner on the continent's).")
    refs.minimapSwitch = Setting(card, "On the minimap", COL2, -30, "minimap",
        "Draw the routes on the minimap, round you.")
    Slider(card, "World map line width", 12, -64, "worldWidth")
    Slider(card, "Minimap line width", COL2, -64, "minimapWidth")
    refs.worldAlpha = Slider(card, "World map opacity", 12, -108, "worldAlpha", "%")
    refs.minimapAlpha = Slider(card, "Minimap opacity", COL2, -108, "minimapAlpha", "%")
    refs.worldRouteColor, refs.worldColor = LineColor(card, 12, -152, "world", "on the world map")
    refs.minimapRouteColor, refs.minimapColor = LineColor(card, COL2, -152, "minimap", "on the minimap")
    refs.worldStyle = StyleDropdown(card, 12, -214, "worldStyle", "on the world map")
    refs.minimapStyle = StyleDropdown(card, COL2, -214, "minimapStyle", "on the minimap and the HUD")

    local card3 = Card(p, "Range circle", 0, -254, PAGE_W, 98)
    refs.rangeSwitch = Setting(card3, "On the minimap", 12, -30, "range",
        "A circle round you on the minimap, as far as Find Herbs and Find Minerals show nodes, so you can see "
        .. "how close you need to get. Set the yards below.")
    local swatch = Swatch(card3,
        function() return GP.db.rangeColor end,
        function(_, r, g, b) GP.db.rangeColor = { r, g, b }; GP:Changed() end,
        "Circle color", "Click to pick the range circle's color.")
    swatch:SetPoint("TOPLEFT", COL2, -30)
    local label = Text(card3, "Circle color", "GameFontHighlight")
    label:SetPoint("LEFT", swatch, "RIGHT", 8, 0)
    AddRefresher(function() swatch:Paint(GP.db.rangeColor) end)
    refs.rangeColor = swatch
    refs.rangeYards = Slider(card3, "Circle radius", 12, -58, "rangeYards", " yards",
        "How far round you the circle is drawn. Find Herbs and Find Minerals show nodes about 100 yards away.")
    refs.rangeAlpha = Slider(card3, "Circle opacity", COL2, -58, "rangeAlpha", "%")

    local card2 = Card(p, "More", 0, -358, PAGE_W, 56)
    Setting(card2, "Add new nodes to routes", 12, -30, "autoAdd",
        "When GatherMate2 records a node you just found, it joins the routes in that zone that have its kind, "
        .. "where it adds the least walking.")
    Setting(card2, "Minimap button", COL2, -30, "minimapButton",
        "The GatherPath button on the minimap: left-click opens this window, right-click shows or hides the lines.",
        function() GP:UpdateMinimapButton() end)

    local restore = FlatButton(p, "Restore defaults", 150, 22)
    restore:SetPoint("TOPLEFT", 0, -426)
    T.Tooltip(restore, "Restore defaults", "Put every setting on this tab, the Following tab and the HUD tab back "
        .. "as it was to start. Your routes are kept.")
    restore:SetScript("OnClick", function()
        GP:Confirm("Put every setting on the Display, Following and HUD tabs back as it was to start? "
            .. "Your routes are kept.", "Restore", function() GP:RestoreDefaults() end)
    end)
    refs.restoreDefaults = restore

    local combine = FlatButton(p, "Combine duplicate nodes", 190, 22)
    combine:SetPoint("TOPRIGHT", 0, -426)
    T.Tooltip(combine, "Combine duplicate nodes", "GatherMate2 sometimes saves the same herb or vein more than "
        .. "once in one place, so its icons stack on the map. This runs GatherMate2's own Cleanup Database, which "
        .. "keeps one of each. Also /gpf combine.")
    combine:SetScript("OnClick", function()
        GP:Confirm("Combine GatherMate2 nodes saved more than once in the same place? GatherMate2 keeps one of each.",
            "Combine", function() GP:CombineDuplicates() end)
    end)
    refs.combine = combine
end

---------------------------------------------------------------------------
-- Following tab (since 1.24.0): riding a route (arrows, the line to it,
-- TomTom, smart start, when to move on to the next stop, picked stops),
-- laps and bags, and routes others share with you
---------------------------------------------------------------------------
local function StepSetting(parent, text, x, y, key, suffix, tip, zeroText)
    local r = GP.RANGES[key]
    local s = T.Slider(parent, text, x, y, 244,
        function() return GP.db[key] end,
        function(v) GP.db[key] = v; GP:Changed() end,
        r[1], r[2], suffix, GP.STEPS[key] or 1, nil, zeroText)
    if tip then T.Tooltip(s, text, tip) end
    AddRefresher(s.Refresh)
    return s
end

local function BuildFollowing(p)
    local card = Card(p, "Following a route", 0, 0, PAGE_W, 160)
    refs.arrowsSwitch = Setting(card, "Show arrows", 12, -30, "arrows",
        "Small arrows along every route's line, on the world map and the minimap, showing which way round to ride the loop.")
    refs.arrowsReverse = Setting(card, "Reverse direction", COL2, -30, "arrowsReverse",
        "Turn the arrows round, to ride every loop the other way.")
    AddRefresher(function() refs.arrowsReverse:SetAlpha(GP.db.arrows and 1 or 0.4) end)
    refs.joinSwitch = Setting(card, "Line to the route", 12, -60, "joinLine",
        "A dashed line on the minimap from you to the nearest point of a route showing in your zone, "
        .. "so you know where to join it. Gone once you're on the route.")
    refs.tomtomSwitch = Setting(card, "TomTom waypoint", COL2, -60, "tomtom",
        "Needs the TomTom addon. Its arrow points to the nearest stop of the route showing in your zone, "
        .. "then to each next stop the way the arrows go, moving on when you're as close as Next stop at. "
        .. "Also /gpf tomtom.")
    AddRefresher(function() refs.tomtomSwitch:SetAlpha(GP:HasTomTom() and 1 or 0.4) end)
    refs.smartStart = Setting(card, "Smart start", 12, -90, "smartStart",
        "When you come near a route, it starts at the stop you'll reach first and goes the way you're facing "
        .. "(facing across it: toward the closer stop). The arrows and the TomTom waypoint follow. "
        .. "Type /gpf start to do it again from where you are.")
    refs.skipPicked = Setting(card, "Skip picked stops", COL2, -90, "skipPicked",
        "When every node at the next stop was just picked, by you or your party or guild (the HUD's empty rings), "
        .. "the TomTom waypoint and lap counting pass over it to the stop after. Stops with no nodes of their own, "
        .. "like bends round a hill, are never passed over.")
    refs.arriveYards = StepSetting(card, "Next stop at", 12, -120, "arriveYards", " yards",
        "How close you get to a stop before the TomTom waypoint (and lap counting) moves on to the next one. "
        .. "Bigger suits routes that pass within a long way of their nodes.")

    local card2 = Card(p, "Laps and bags", 0, -166, PAGE_W, 124)
    refs.lapChat = Setting(card2, "Lap times in chat", 12, -30, "lapChat",
        "Each time you ride round a route, from its first stop back to it, chat says how long the lap took and "
        .. "your best. The Routes tab keeps your best lap either way.")
    T.Note(card2, "A lap counts when you ride round from the route's first stop (where smart start puts you) back "
        .. "to it, following the stops.", 12, -56, 232)
    refs.bagWarn = Setting(card2, "Bags nearly full", COL2, -30, "bagWarn",
        "While a route is showing where you are, chat warns you when your bags are nearly full, and again when "
        .. "they're full. The HUD shows the free slots left in red.")
    refs.bagSound = Setting(card2, "With a sound", COL2, -56, "bagSound", "Play a warning sound too.")
    refs.bagSlots = StepSetting(card2, "Warn at", COL2, -80, "bagSlots", " free",
        "How many free bag slots are left when it warns you.", "Full")
    AddRefresher(function()
        refs.bagSound:SetAlpha(GP.db.bagWarn and 1 or 0.4)
        refs.bagSlots:SetAlpha(GP.db.bagWarn and 1 or 0.4)
    end)

    T.Note(p, "Find Herbs / Find Minerals: middle-click the minimap button to switch between them, set a key in Key Bindings, AddOns, GatherPath "
        .. "Forever, or type /gpf track. Restore defaults on the Display tab puts this tab's settings back too.", 0, -302, PAGE_W)
end

---------------------------------------------------------------------------
-- HUD tab (since 1.14.0)
---------------------------------------------------------------------------
local function StepSlider(parent, text, x, y, key, suffix, step, tip)
    local r = GP.RANGES[key]
    local s = T.Slider(parent, text, x, y, 244,
        function() return GP.db[key] end,
        function(v) GP.db[key] = v; GP:Changed() end,
        r[1], r[2], suffix, step)
    if tip then T.Tooltip(s, text, tip) end
    AddRefresher(s.Refresh)
    return s
end

local function BuildHud(p)
    local card = Card(p, "HUD in the middle of the screen", 0, 0, PAGE_W, 336)
    refs.hudSwitch = Setting(card, "Show the HUD", 12, -30, "hud",
        "A see-through round map in the middle of the screen with your routes, their arrows and nodes round you, "
        .. "so you can keep your eyes on the game instead of the minimap. Also /gpf hud, or set a key for it in "
        .. "Key Bindings, AddOns, GatherPath Forever.")
    refs.hudRotate = Setting(card, "Turn with me", COL2, -30, "hudRotate",
        "Up on the HUD is the way you face, so the line ahead of you is the way to go. "
        .. "Turn this off to keep north up.")
    refs.hudNodes = Setting(card, "Show nodes", 12, -60, "hudNodes",
        "GatherMate2's nodes of your routes as dots: green herbs, orange ore, blue fishing, yellow treasure.")
    refs.hudCombat = Setting(card, "Show in combat", COL2, -60, "hudCombat",
        "Keep the HUD up while you fight. Turn this off to hide it in combat.")
    refs.hudSize = StepSlider(card, "Size", 12, -94, "hudSize", " px", 10,
        "How wide the HUD is on the screen.")
    refs.hudYards = StepSlider(card, "Zoom", COL2, -94, "hudYards", " yards", 10,
        "How far round you the HUD reaches, from its middle to its edge.")
    refs.hudAlpha = StepSlider(card, "Opacity", 12, -138, "hudAlpha", "%", 5,
        "How see-through the whole HUD is.")
    refs.hudY = StepSlider(card, "Height", COL2, -138, "hudY", " px", 10,
        "Move the HUD up or down from the middle of the screen.")
    refs.hudPicked = Setting(card, "Mark picked nodes", 12, -182, "hudPicked",
        "A node you've just gathered shows as an empty ring until it could have grown back, so you can see "
        .. "which dots are worth riding to. The game doesn't tell addons which herbs and veins are really up, "
        .. "so this goes by what you picked yourself.")
    refs.hudPickedHide = Setting(card, "Hide picked nodes", COL2, -182, "hudPickedHide",
        "Leave picked nodes off the HUD instead of showing an empty ring.")
    refs.hudRespawn = StepSlider(card, "Picked for", 12, -216, "hudRespawn", " min", 1,
        "How long a node stays marked as picked after you gather it.")
    refs.hudShare = Setting(card, "Share picks", COL2, -226, "hudShare",
        "Nodes picked by party, raid or guild members who have GatherPath show as empty rings on your HUD too, "
        .. "and yours on theirs.")
    refs.hudSoft = Setting(card, "Spot nodes near me", 12, -264, "hudSoft",
        "Uses the game's soft targeting (the interact key's) to spot the herb or vein in front of you, up to "
        .. "30 yards away. A node it spots is up right now and gets a white ring on the HUD. This turns on "
        .. "soft targeting for game objects at 30 yards; turning it off puts your settings back.",
        function() GP:ApplySoftTargeting() end)
    refs.hudFree = Setting(card, "Without a route", COL2, -264, "hudFree",
        "When no route is showing in your zone, the HUD shows every herb and ore node GatherMate2 knows there "
        .. "(not the ones on your skip list), without a line. Needs Show nodes.")
    refs.hudMine = Setting(card, "Only my professions", COL2, -294, "hudMine",
        "Without a route, show only herbs if this character knows Herbalism, only ore if it knows Mining. "
        .. "Both professions, or neither: both.")
    AddRefresher(function()
        local on = GP.db.hud
        for _, w in ipairs({ refs.hudRotate, refs.hudNodes, refs.hudCombat, refs.hudSize, refs.hudYards,
            refs.hudAlpha, refs.hudY, refs.hudPicked, refs.hudSoft }) do
            w:SetAlpha(on and 1 or 0.4)
        end
        local marks = on and GP.db.hudNodes and GP.db.hudPicked
        refs.hudPickedHide:SetAlpha(marks and 1 or 0.4)
        refs.hudRespawn:SetAlpha(marks and 1 or 0.4)
        refs.hudShare:SetAlpha(marks and 1 or 0.4)
        refs.hudFree:SetAlpha(on and GP.db.hudNodes and 1 or 0.4)
        refs.hudMine:SetAlpha(on and GP.db.hudNodes and GP.db.hudFree and 1 or 0.4)
    end)
    T.Note(p, "The HUD uses the minimap's line width, style, colors and opacity, and the arrows and line to the "
        .. "route from the Following tab. When your bags are nearly full it shows the free slots under it. It hides on flights. With no route showing in your zone it shows the zone's "
        .. "herb and ore nodes (Without a route; only your own gathering profession's with Only my professions), or hides. "
        .. "Set a key for it in Key Bindings, AddOns, GatherPath Forever. "
        .. "Restore defaults on the Display tab puts these settings back too.", 0, -346, PAGE_W)
end

---------------------------------------------------------------------------
-- Small windows of our own (in the shared look): Share, Import, a route
-- offered by someone, What's New. Escape closes them.
---------------------------------------------------------------------------
local function SmallWindow(name, w, h, title)
    local f = CreateFrame("Frame", name, UIParent)
    f:SetSize(w, h)
    f:SetPoint("CENTER", 0, 60)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetToplevel(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    f:Hide()
    table.insert(UISpecialFrames, name)
    T.Fill(f, C.win)
    T.Border(f, C.edge)
    f.title = Text(f, title, "GameFontNormalLarge", C.gold, 15)
    f.title:SetPoint("TOPLEFT", 16, -14)
    local x = FlatButton(f, "X", 22, 22)
    x:SetPoint("TOPRIGHT", -10, -10)
    x:SetScript("OnClick", function() f:Hide() end)
    return f
end

-- A box for a long line of text, with a scroll bar if it's longer than fits
local function TextBox(parent, x, y, w, h)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetPoint("TOPLEFT", x, y)
    holder:SetSize(w, h)
    T.Fill(holder, C.field)
    T.Border(holder, C.fieldEdge)
    local scroll = T.ScrollArea(holder, h - 8)
    local eb = CreateFrame("EditBox", nil, scroll.child)
    eb:SetMultiLine(true)
    eb:SetAutoFocus(false)
    eb:SetMaxLetters(0)
    eb:SetFontObject(GameFontHighlightSmall)
    eb:SetWidth(w - 24)
    eb:SetPoint("TOPLEFT", 6, -4)
    eb:SetTextInsets(0, 0, 0, 0)
    eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    function holder.Fit()
        local th = eb.GetHeight and eb:GetHeight() or h
        scroll:SetContent(w - 16, math.max(h - 8, type(th) == "number" and th or 0), true)
    end
    eb:SetScript("OnTextChanged", holder.Fit)
    holder:EnableMouse(true)
    holder:SetScript("OnMouseDown", function() eb:SetFocus() end)
    holder.edit = eb
    return holder
end

-- Makes a TextBox hold text to copy: typing in it changes nothing, and
-- clicking in it selects it all. box.SetCopy(text) puts text in it.
local function CopyBox(box)
    local text = ""
    local eb = box.edit
    eb:SetScript("OnTextChanged", function(self, user)
        if user then self:SetText(text); self:HighlightText() end
        box.Fit()
    end)
    eb:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
    eb:SetScript("OnEditFocusLost", function(self) self:HighlightText(0, 0) end)
    eb:SetScript("OnMouseUp", function(self) self:HighlightText() end)
    function box.SetCopy(t)
        if t == text then return end
        text = t
        eb:SetText(t)
    end
    return box
end

-- Send to party, a player's name and Send to player, in a row. get() is the
-- route to send; sent() is called once it's on its way. Returns the three.
local function SendRow(parent, x, y, get, sent)
    local party = FlatButton(parent, "Send to party", 130, 24)
    party:SetPoint("TOPLEFT", x, y)
    party:SetScript("OnClick", function()
        local route = get()
        if route and GP:SendRoute(route, "PARTY") and sent then sent() end
    end)
    T.Tooltip(party, "Send to party", "Sends it to everyone in your party or raid who has GatherPath. "
        .. "Each of them is asked whether to add it.")
    local player = T.EditBox(parent, 140)
    player:SetPoint("TOPLEFT", x + 144, y - 1)
    local toPlayer = FlatButton(parent, "Send to player", 130, 24)
    toPlayer:SetPoint("TOPLEFT", x + 296, y)
    local function whisper()
        local route = get()
        if route and GP:SendRoute(route, "WHISPER", player:GetText()) and sent then sent() end
    end
    toPlayer:SetScript("OnClick", whisper)
    player:SetScript("OnEnterPressed", function(self) self:ClearFocus(); whisper() end)
    T.Tooltip(toPlayer, "Send to player", "Type a player's name in the box (Name-Realm for another realm). "
        .. "They need GatherPath, and you in their party, guild or friends list. They're asked whether to add it.")
    T.Note(parent, "Player name", x + 150, y - 36)
    return party, player, toPlayer
end

-- Share: the route's text to copy, Send to party, Send to a player
function GP:OpenShare(route)
    local f = self.shareWindow
    if not f then
        f = SmallWindow("GatherPathForeverShare", 460, 270, "Share a route")
        f.note = T.Note(f, "", 16, -40, 428)
        f.box = CopyBox(TextBox(f, 16, -78, 428, 82))
        f.copyNote = T.Note(f, "Press Ctrl+C to copy it, then paste it anywhere. Your friend clicks Import on the "
            .. "Routes tab and pastes it there.", 16, -166, 428)
        f.party, f.player, f.toPlayer = SendRow(f, 16, -204, function() return f.route end, function() f:Hide() end)
        refs.share = f
        self.shareWindow = f
    end
    f.route = route
    f.note:SetText(("|cffffd100%s|r in %s: %d nodes, %s round."):format(route.name, self:MapName(route.mapID),
        self:RouteNodes(route), self.FormatYards(route.length or self:RouteLength(route))))
    f.box.SetCopy(self:ExportRoute(route))
    f:Show()
    f.box.edit:SetFocus()
    f.box.edit:HighlightText()
    return f
end

-- Import: paste a route's text
function GP:OpenImport()
    local f = self.importWindow
    if not f then
        f = SmallWindow("GatherPathForeverImport", 460, 220, "Import a route")
        T.Note(f, "Paste a route someone shared (Ctrl+V). It's the line of text that starts with GPR1.", 16, -40, 428)
        f.box = TextBox(f, 16, -64, 428, 100)
        f.ok = FlatButton(f, "Import", 120, 24)
        f.ok:SetPoint("BOTTOMRIGHT", -16, 14)
        f.ok:SetScript("OnClick", function()
            if GP:ImportRoute(f.box.edit:GetText()) then
                f:Hide()
                GP:OpenConfig("routes")
            end
        end)
        f.cancel = FlatButton(f, "Cancel", 100, 24)
        f.cancel:SetPoint("RIGHT", f.ok, "LEFT", -8, 0)
        f.cancel:SetScript("OnClick", function() f:Hide() end)
        refs.import = f
        self.importWindow = f
    end
    f.box.edit:SetText("")
    f:Show()
    f.box.edit:SetFocus()
    return f
end

-- Someone sent a route: add it?
function GP:ShowOffer()
    local f = self.offerWindow
    local o = self.offers[1]
    if not o then
        if f then f:Hide() end
        return nil
    end
    if not f then
        f = SmallWindow("GatherPathForeverOffer", 400, 150, "A route for you")
        f.text = Text(f, "", "GameFontHighlight")
        f.text:SetPoint("TOPLEFT", 16, -42)
        f.text:SetWidth(368)
        f.text:SetWordWrap(true)
        f.yes = FlatButton(f, "Add route", 120, 24)
        f.yes:SetPoint("BOTTOMRIGHT", -16, 14)
        f.yes:SetScript("OnClick", function() GP:AnswerOffer(true) end)
        f.no = FlatButton(f, "No thanks", 100, 24)
        f.no:SetPoint("RIGHT", f.yes, "LEFT", -8, 0)
        f.no:SetScript("OnClick", function() GP:AnswerOffer(false) end)
        -- Escape (or X) means no
        f:SetScript("OnHide", function() if GP.offers[1] then GP:AnswerOffer(false) end end)
        refs.offer = f
        self.offerWindow = f
    end
    local d = o.data
    local nodes = 0
    for _, names in pairs(d.kinds) do for _ in pairs(names) do nodes = nodes + 1 end end
    f.text:SetText(("|cffffd100%s|r wants to share a route with you:\n\n|cffffd100%s|r in %s, %d nodes."
        .. "\n\nAdd it to your routes?"):format(o.from, d.name, self:MapName(d.mapID), d.nodes))
    f:Show()
    return f
end

-- What's New: the lines of GP.WHATS_NEW
function GP:BuildWhatsNew()
    local f = self.whatsNewWindow
    if f then return f end
    local lines = self.WHATS_NEW.lines
    f = SmallWindow("GatherPathForeverWhatsNew", 460, 148 + #lines * 34, "What's new in GatherPath Forever "
        .. self.WHATS_NEW.version)
    local y = -44
    for _, line in ipairs(lines) do
        local dot = Text(f, "-", "GameFontHighlight", C.gold)
        dot:SetPoint("TOPLEFT", 16, y)
        local fs = Text(f, line, "GameFontHighlight")
        fs:SetPoint("TOPLEFT", 28, y)
        fs:SetWidth(414)
        fs:SetWordWrap(true)
        y = y - 34
    end
    local ok = FlatButton(f, "Got it", 110, 24)
    ok:SetPoint("BOTTOMRIGHT", -16, 14)
    ok:SetScript("OnClick", function() f:Hide() end)
    local open = FlatButton(f, "Open GatherPath", 150, 24)
    open:SetPoint("RIGHT", ok, "LEFT", -8, 0)
    open:SetScript("OnClick", function() f:Hide(); GP:OpenConfig("routes") end)
    local stop = T.LabeledSwitch(f, "Don't show these again", 16, -(80 + #lines * 34))
    stop:SetScript("OnClick", function(self)
        GP.db.whatsNewShow = self:IsOn()
        self:SetOn(not GP.db.whatsNewShow)
    end)
    T.Tooltip(stop, "Don't show these again", "GatherPath won't open this window after updates any more. "
        .. "/gpf whatsnew still shows it.")
    f:SetScript("OnShow", function() stop:SetOn(not GP.db.whatsNewShow) end)
    stop:SetOn(not GP.db.whatsNewShow)
    f.stop = stop
    T.Note(f, "Type /gpf whatsnew to see this again.", 16, -(64 + #lines * 34) + 10)
    refs.whatsNew = f
    self.whatsNewWindow = f
    return f
end

---------------------------------------------------------------------------
-- Sharing tab (since 1.24.0): copy or send a route, add one from its text,
-- and whether others can send you theirs
---------------------------------------------------------------------------
local shareRoute   -- the id of the route picked to share

local function BuildSharing(p)
    local function picked()
        for _, r in ipairs(GP.db.routes) do if r.id == shareRoute then return r end end
    end
    local function label(id)
        for _, r in ipairs(GP.db.routes) do
            if r.id == id then return r.name .. " - " .. GP:MapName(r.mapID) end
        end
        return "No routes yet"
    end

    local card = Card(p, "Share a route", 0, 0, PAGE_W, 232)
    T.RowLabel(card, "Route", 12, -30)
    local dd = T.Dropdown(card, 300, {}, label, function() return shareRoute end,
        function(id) shareRoute = id; GP:RefreshConfig() end)
    dd:SetPoint("TOPLEFT", DROP_X, -30)
    dd.menuScroll = 300
    refs.shareRoute = dd
    local box = CopyBox(TextBox(card, 12, -62, PAGE_W - 24, 72))
    refs.shareText = box
    T.Note(card, "Click the text and press Ctrl+C to copy it, then paste it anywhere. Or send it straight to "
        .. "players who have GatherPath:", 12, -142, PAGE_W - 24)
    refs.shareParty, refs.sharePlayer, refs.shareToPlayer = SendRow(card, 12, -174, picked)

    local card2 = Card(p, "Add a route", 0, -238, PAGE_W, 150)
    T.Note(card2, "Paste a route someone shared (Ctrl+V). It's the line of text that starts with GPR1.",
        12, -28, PAGE_W - 24)
    local paste = TextBox(card2, 12, -48, PAGE_W - 24, 60)
    refs.sharePaste = paste
    local add = FlatButton(card2, "Import", 120, 24)
    add:SetPoint("TOPLEFT", 12, -116)
    add:SetScript("OnClick", function()
        if GP:ImportRoute(paste.edit:GetText()) then
            paste.edit:SetText("")
            paste.edit:ClearFocus()
        end
    end)
    refs.shareImport = add

    local card3 = Card(p, "Routes others send me", 0, -394, PAGE_W, 84)
    refs.shareAccept = Setting(card3, "Ask me about them", 12, -30, "shareAccept",
        "When someone in your party, your guild or your friends list sends you a route, you're asked whether "
        .. "to add it. Routes from anyone else are always turned down. "
        .. "Turn this off and offers are turned down without asking.")
    T.Note(card3, "Restore defaults on the Display tab leaves this as it is.", 12, -56, PAGE_W - 24)

    AddRefresher(function()
        if not (GP.config and GP.config.currentTab == "share") then return end
        local keys = {}
        for _, r in ipairs(RoutesListed()) do keys[#keys + 1] = r.id end
        dd.keys = keys
        if not picked() then
            -- a route showing where you are, or else the first
            shareRoute = keys[1]
            local here = GP:PlayerMap()
            for _, r in ipairs(RoutesListed()) do
                if r.shown and r.mapID == here then shareRoute = r.id break end
            end
        end
        dd:Refresh()
        local route = picked()
        box.SetCopy(route and GP:ExportRoute(route) or "")
    end)
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------
local TABS = {
    { key = "routes",  label = "Routes",    icon = "Interface\\Icons\\INV_Misc_Map_01",   build = BuildRoutes },
    { key = "new",     label = "New route", icon = "Interface\\Icons\\INV_Misc_Flower_02", build = BuildNew },
    { key = "taboo",   label = "Taboo areas", icon = "Interface\\Icons\\INV_Misc_Bone_Skull_01", build = BuildTaboo },
    { key = "trails",  label = "Trails",    icon = "Interface\\Icons\\Ability_Tracking", build = BuildTrails },
    { key = "display", label = "Display",   icon = "Interface\\Icons\\INV_Misc_Spyglass_03", build = BuildDisplay },
    { key = "follow",  label = "Following", icon = "Interface\\Icons\\Ability_Hunter_Pathfinding", build = BuildFollowing },
    { key = "share",   label = "Sharing",   icon = "Interface\\Icons\\INV_Letter_15", build = BuildSharing },
    { key = "hud",     label = "HUD",       icon = "Interface\\Icons\\INV_Misc_Eye_01", build = BuildHud },
}
GP.CONFIG_TABS = TABS

function GP:BuildConfig()
    if self.config then return self.config end
    self.config = T.Window({
        name = "GatherPathForeverConfig",
        height = WINDOW_H,
        tabs = TABS,
        hint = "/gpf opens this window",
        version = function()
            local get = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
            local v = get and get(ADDON, "Version")
            if v and v:find("@") then return nil end
            return v and v:gsub("^v", "")
        end,
        onShow = function()
            if GP.config and GP.config.currentTab == "new" then ResetNew() end
            GP:RefreshConfig()
        end,
        onTab = function(key)
            if key == "new" then ResetNew() end
            GP:RefreshConfig()
        end,
    })
    return self.config
end

-- Opens New route blank but on this zone (the Routes tab's New route button)
function GP:NewRouteInWindow(mapID)
    self:OpenConfig("new")
    newZone = mapID
    self:RefreshConfig()
end

-- Opens New route filled in from this route; Save changes then changes it
function GP:EditRouteInWindow(route)
    self:OpenConfig("new")
    EditInWindow(route)
    self:RefreshConfig()
end

function GP:RefreshConfig()
    if not (self.config and self.config:IsShown()) then return end
    for _, fn in ipairs(refreshers) do fn() end
end

function GP:OpenConfig(tab)
    local win = self:BuildConfig()
    if tab then
        win:Show()
        win:ShowTab(tab)
    elseif win:IsShown() then
        win:Hide()
    else
        win:Show()
    end
    self:RefreshConfig()
end
