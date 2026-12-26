-- GatherPath Forever: routes through your GatherMate2 nodes, drawn on the
-- world map and the minimap.
--
-- A route belongs to one map (zone). It's made from the kinds of node you pick
-- (Peacebloom, Copper Vein...), read from GatherMate2, put in the shortest
-- loop Optimize.lua can find, and saved as a list of map positions.

local ADDON, ns = ...
local T = ns.Theme
local O = ns.Optimize

local GP = {}
ns.GP = GP
GatherPathForever = GP

local sqrt, max, min, floor, cos, sin = math.sqrt, math.max, math.min, math.floor, math.cos, math.sin

local function Print(msg) print(T.CHAT_PREFIX .. ": " .. msg) end
GP.Print = Print

GP.ICON = "Interface\\AddOns\\" .. ADDON .. "\\Media\\Icon"
GP.LOGO_TEXT = "|T" .. GP.ICON .. ":0|t"

GP.DEFAULTS = {
    worldMap = true,       -- draw routes on the world map
    minimap = true,        -- and on the minimap
    worldWidth = 4,        -- line width on the world map
    minimapWidth = 3,      -- and on the minimap
    worldAlpha = 85,       -- line opacity on the world map (percent)
    minimapAlpha = 85,     -- and on the minimap
    worldRouteColor = true,    -- world map lines in each route's own color
    minimapRouteColor = true,  -- minimap lines too
    worldColor = { 1, 0.82, 0 },   -- the world map's one color when worldRouteColor is off
    minimapColor = { 1, 0.82, 0 }, -- and the minimap's
    range = false,         -- a circle round you on the minimap: how far Find Herbs/Find Minerals show nodes
    rangeYards = 100,      -- its radius
    rangeAlpha = 60,       -- its opacity (percent)
    rangeColor = { 0.25, 0.80, 1.00 },  -- its color
    arrows = true,         -- arrows along the lines show which way round to ride
    arrowsReverse = false, -- and they point the other way
    joinLine = true,       -- a dashed line on the minimap from you to the nearest point of a route
    smartStart = true,     -- routes start at the stop you'll reach first, going the way you face
    tomtom = false,        -- a TomTom waypoint on the next stop of the route you're on (needs TomTom)
    hud = false,           -- the HUD: a see-through radar in the middle of the screen with nodes and route lines
    hudRotate = true,      -- it turns with you (up = the way you face), else north is up
    hudNodes = true,       -- GatherMate2's nodes of your routes as dots on it
    hudSize = 320,         -- across, in pixels
    hudYards = 150,        -- yards from its middle to its edge (the zoom)
    hudAlpha = 60,         -- opacity (percent)
    hudY = 0,              -- pixels up (or down) from the middle of the screen
    hudCombat = true,      -- it stays up in combat (1.14.0 always hid it)
    hudPicked = true,      -- nodes you've just gathered are marked as picked until they could be back
    hudPickedHide = false, -- picked nodes are left off instead of drawn as an empty ring
    hudRespawn = 10,       -- minutes a picked node stays marked
    hudShare = true,       -- tell party and guild members with GatherPath which nodes you pick, and hear theirs
    hudSoft = false,       -- turn on the game's soft targeting to spot nodes that are up near you
    hudFree = true,        -- with no route showing in your zone, the HUD shows every herb and ore node there
    hudMine = true,        -- ...only herbs if you know Herbalism, only ore if you know Mining (both or neither: both)
    routesMine = true,     -- routes of a gathering profession this character hasn't got are hidden on it
    tabooShow = true,      -- taboo areas drawn (red, hatched) on the world map
    trailShow = true,      -- recorded trails drawn on the world map
    terrain = true,        -- routes walk round mountains, cliffs and lakes (Terrain/Map*.lua walking grids)
    autoAdd = true,        -- nodes GatherMate2 finds later join the routes they belong to
    minimapButton = true,
    minimapAngle = 200,
    sight = 185,           -- where New route's "route passes within" starts (yards, 0 = go to every node)
    nextColor = 1,
    worldStyle = "solid",  -- world map lines: "solid", "dashed" or "dotted"
    minimapStyle = "solid",-- and the minimap's (the HUD's too)
    arriveYards = 20,      -- this close to a route's next stop and guidance moves on to the one after
    skipPicked = true,     -- guidance passes over stops whose nodes were all just picked (you or your group)
    lapChat = true,        -- each lap's time in chat
    bagWarn = true,        -- a warning when your bags are nearly full while a route is showing
    bagSlots = 2,          -- ...at this many free slots or fewer
    bagSound = false,      -- ...with a sound (off to start: a new loud sound after an update annoys)
    shareAccept = true,    -- routes sent by your party, guild and friends are offered (off: turned down quietly)
    whatsNewShow = true,   -- What's New opens once after a big update (off: only with /gpf whatsnew)
    onlyGather = false,    -- New route lists only the herbs and ore this character can gather
}
-- The settings on the Display tab, which its Restore defaults button puts back
-- (not routes, the minimap button's place, New route's slider or the remembered speed)
GP.DISPLAY_KEYS = {
    "worldMap", "minimap", "worldWidth", "minimapWidth", "worldAlpha", "minimapAlpha",
    "worldRouteColor", "minimapRouteColor", "worldColor", "minimapColor",
    "arrows", "arrowsReverse", "joinLine", "tomtom", "smartStart",
    "hud", "hudRotate", "hudNodes", "hudSize", "hudYards", "hudAlpha", "hudY",
    "hudCombat", "hudPicked", "hudPickedHide", "hudRespawn", "hudShare", "hudSoft", "hudFree",
    "hudMine",
    "worldStyle", "minimapStyle", "arriveYards", "skipPicked", "lapChat", "bagWarn", "bagSlots", "bagSound",
    "range", "rangeYards", "rangeAlpha", "rangeColor",
    "autoAdd", "minimapButton",
}
GP.RANGES = {
    worldWidth = { 0.5, 10 },
    minimapWidth = { 0.5, 8 },
    worldAlpha = { 10, 100 },
    minimapAlpha = { 10, 100 },
    rangeYards = { 20, 200 },
    rangeAlpha = { 10, 100 },
    sight = { 0, 200 },
    hudSize = { 160, 600 },
    hudYards = { 50, 400 },
    hudAlpha = { 10, 100 },
    hudY = { -300, 300 },
    hudRespawn = { 1, 30 },
    arriveYards = { 15, 150 },
    bagSlots = { 0, 20 },
}
-- Sliders that move in steps: their saved value is put on a step
GP.STEPS = { worldWidth = 0.5, minimapWidth = 0.5, arriveYards = 5, bagSlots = 1 }
GP.LINE_STYLES = { "solid", "dashed", "dotted" }
GP.LINE_STYLE_NAMES = { solid = "Solid", dashed = "Dashed", dotted = "Dotted" }

-- New routes take these in turn
GP.COLORS = {
    { 1.00, 0.82, 0.00 },   -- gold
    { 0.25, 0.80, 1.00 },   -- blue
    { 1.00, 0.35, 0.30 },   -- red
    { 0.45, 1.00, 0.40 },   -- green
    { 1.00, 0.55, 0.10 },   -- orange
    { 0.85, 0.50, 1.00 },   -- purple
    { 1.00, 1.00, 1.00 },   -- white
}

-- What's New (since 1.24.0): shown once after updating to a version with
-- something new to tell (db.whatsNew = the last version shown). Change
-- version and lines for a release that should show it; leave them for one
-- that shouldn't.
GP.WHATS_NEW = {
    version = "1.24.0",
    lines = {
        "|cffffd100Share routes|r: Share on a route copies it as one line of text, or sends it to your party "
            .. "or a player. Import adds one. It's all on the new Sharing tab too.",
        "|cffffd100Skill colours|r on New route: herbs and ore coloured by your skill, and Only what I can gather.",
        "|cffffd100Laps|r: each lap's time in chat, and your best lap on the Routes tab.",
        "|cffffd100Guidance|r: set how close you get before moving on to the next stop, and stops whose nodes "
            .. "you or your group just picked are passed over.",
        "|cffffd100Bags nearly full|r warning, in chat and on the HUD.",
        "|cffffd100Dashed or dotted lines|r, and line widths in half steps.",
        "|cffffd100Best here|r marks your best route in a zone.",
        "Middle-click the minimap button (or set a key) to switch |cffffd100Find Herbs|r and |cffffd100Find Minerals|r.",
    },
}
GP.WHATS_NEW_DELAY = 6   -- seconds after logging in

-- GatherMate2's kinds of node, in the order they're listed, with our names for them
GP.KINDS = { "Herb Gathering", "Mining", "Fishing", "Treasure", "Extract Gas", "Archaeology", "Logging" }
GP.KIND_NAMES = {
    ["Herb Gathering"] = "Herbs", ["Mining"] = "Ore", ["Fishing"] = "Fishing",
    ["Treasure"] = "Treasure", ["Extract Gas"] = "Gas", ["Archaeology"] = "Archaeology", ["Logging"] = "Logging",
}

---------------------------------------------------------------------------
-- Settings
---------------------------------------------------------------------------
function GP:LoadSettings()
    -- first time ever (no settings saved yet): no What's New window
    self.firstRun = not (type(GatherPathForeverDB) == "table" and GatherPathForeverDB.nextID)
    GatherPathForeverDB = type(GatherPathForeverDB) == "table" and GatherPathForeverDB or {}
    local db = GatherPathForeverDB
    if self.firstRun then db.whatsNew = self.WHATS_NEW.version end
    -- 1.1.0 started "pass within" at 50 yards; 1.1.1 starts it at 100
    if db.sight == 50 and not db.sight100 then db.sight = nil end
    db.sight100 = true
    db.merge = nil   -- New route's "merge nodes closer than" until 1.3.0
    -- one "Opacity" for both kinds of line until 1.5.0
    if type(db.alpha) == "number" then
        if db.worldAlpha == nil then db.worldAlpha = db.alpha end
        if db.minimapAlpha == nil then db.minimapAlpha = db.alpha end
    end
    db.alpha = nil
    for k, v in pairs(self.DEFAULTS) do
        if type(v) == "table" then
            local c = db[k]
            local ok = type(c) == "table"
            for i = 1, 3 do ok = ok and type(c[i]) == "number" end
            db[k] = ok and { max(0, min(1, c[1])), max(0, min(1, c[2])), max(0, min(1, c[3])) } or { unpack(v) }
        elseif db[k] == nil then
            db[k] = v
        end
    end
    for k, r in pairs(self.RANGES) do
        if type(db[k]) ~= "number" then db[k] = self.DEFAULTS[k] end
        local step = self.STEPS[k]
        if step then db[k] = floor(db[k] / step + 0.5) * step end
        db[k] = max(r[1], min(r[2], db[k]))
    end
    for _, k in ipairs({ "worldStyle", "minimapStyle" }) do
        if not self.LINE_STYLE_NAMES[db[k]] then db[k] = "solid" end
    end
    -- node names left out of every route (the skip list): { [name] = true }
    local skip = {}
    if type(db.skip) == "table" then
        for name, on in pairs(db.skip) do
            if type(name) == "string" and on == true then skip[name] = true end
        end
    end
    db.skip = skip
    -- taboo areas: { [mapID] = { { x1, y1, x2, y2, ... }, ... } }, map positions 0-1
    local taboos = {}
    if type(db.taboos) == "table" then
        for mapID, list in pairs(db.taboos) do
            if type(mapID) == "number" and type(list) == "table" then
                local keep = {}
                for _, xy in ipairs(list) do
                    if type(xy) == "table" and #xy >= 6 and #xy % 2 == 0 then
                        local ok = true
                        for i = 1, #xy do ok = ok and type(xy[i]) == "number" end
                        if ok then keep[#keep + 1] = xy end
                    end
                end
                if #keep > 0 then taboos[mapID] = keep end
            end
        end
    end
    db.taboos = taboos
    -- recorded trails: { [mapID] = { { x1, y1, x2, y2, ... }, ... } }, map positions 0-1
    local trails = {}
    if type(db.trails) == "table" then
        for mapID, list in pairs(db.trails) do
            if type(mapID) == "number" and type(list) == "table" then
                local keep = {}
                for _, xy in ipairs(list) do
                    if type(xy) == "table" and #xy >= 4 and #xy % 2 == 0 then
                        local ok = true
                        for i = 1, #xy do ok = ok and type(xy[i]) == "number" end
                        if ok then keep[#keep + 1] = xy end
                    end
                end
                if #keep > 0 then trails[mapID] = keep end
            end
        end
    end
    db.trails = trails
    -- nodes you've gathered lately (the HUD's empty rings): { { mapID, x, y, kind, time }, ... }
    local picked = {}
    if type(db.picked) == "table" then
        for _, p in ipairs(db.picked) do
            if type(p) == "table" and type(p[1]) == "number" and type(p[2]) == "number"
                and type(p[3]) == "number" and type(p[4]) == "string" and type(p[5]) == "number" then
                picked[#picked + 1] = { p[1], p[2], p[3], p[4], p[5] }
            end
        end
    end
    db.picked = picked
    db.routes = type(db.routes) == "table" and db.routes or {}
    db.nextID = db.nextID or 1
    -- drop anything that isn't a usable route
    for i = #db.routes, 1, -1 do
        local r = db.routes[i]
        if type(r) ~= "table" or type(r.mapID) ~= "number" or type(r.points) ~= "table" then
            table.remove(db.routes, i)
        else
            r.kinds = type(r.kinds) == "table" and r.kinds or {}
            r.name = type(r.name) == "string" and r.name or "Route"
            r.color = type(r.color) == "table" and r.color or { 1, 0.82, 0 }
            if r.shown == nil then r.shown = true end
            if not r.id then r.id = db.nextID; db.nextID = db.nextID + 1 end
            if not (type(r.minutes) == "number" and r.minutes > 0) then r.minutes, r.allNodes = nil, nil end
            r.favourite = r.favourite == true or nil
            r.reversed = r.reversed == true or nil
            r.stats = GP.CleanStats(r.stats)
            r.merge = nil   -- gone in 1.3.0: "route passes within" groups nearby nodes itself
        end
    end
    self.db = db
end

-- The Display tab's Restore defaults: every setting on it as it was to start
function GP:RestoreDefaults()
    local db = self.db
    for _, k in ipairs(self.DISPLAY_KEYS) do
        local v = self.DEFAULTS[k]
        db[k] = type(v) == "table" and { unpack(v) } or v
    end
    db.hiddenWas = nil   -- lines hidden from the minimap button come back too
    if self.ApplySoftTargeting then self:ApplySoftTargeting() end   -- soft targeting back as it was
    if self.UpdateMinimapButton then self:UpdateMinimapButton() end
    self:Changed()
end

---------------------------------------------------------------------------
-- Maps
---------------------------------------------------------------------------
function GP:MapName(mapID)
    local info = mapID and C_Map.GetMapInfo(mapID)
    return info and info.name or ("Map " .. tostring(mapID))
end

function GP:PlayerMap()
    return C_Map.GetBestMapForUnit("player")
end

-- How many yards across and down a map is. Cached; nil if the game can't say.
local yardCache = {}
function GP:MapYards(mapID)
    if yardCache[mapID] then return yardCache[mapID][1], yardCache[mapID][2] end
    local w, h
    if C_Map.GetMapWorldSize then
        w, h = C_Map.GetMapWorldSize(mapID)
    end
    if not (w and h and w > 0 and h > 0) and C_Map.GetWorldPosFromMapPos and CreateVector2D then
        local _, a = C_Map.GetWorldPosFromMapPos(mapID, CreateVector2D(0, 0))
        local _, b = C_Map.GetWorldPosFromMapPos(mapID, CreateVector2D(1, 1))
        if a and b then
            local ax, ay = a:GetXY()
            local bx, by = b:GetXY()
            w, h = math.abs(ay - by), math.abs(ax - bx)   -- the world's x runs north, y west
        end
    end
    if not (w and h and w > 0 and h > 0) then return nil end
    yardCache[mapID] = { w, h }
    return w, h
end

-- Yards for the route solver; a map the game can't measure is taken as 1500 x 1000
local function Yards(mapID)
    local w, h = GP:MapYards(mapID)
    return w or 1500, h or 1000
end

local function PlayerPos(mapID)
    local pos = C_Map.GetPlayerMapPosition(mapID, "player")
    if not pos then return nil end
    local x, y = pos.x, pos.y
    if x == nil and pos.GetXY then x, y = pos:GetXY() end
    if not x or (x == 0 and y == 0) then return nil end
    return x, y
end

---------------------------------------------------------------------------
-- GatherMate2
---------------------------------------------------------------------------
function GP:HasGatherMate()
    local gm = _G.GatherMate2
    return type(gm) == "table" and type(gm.GetNodesForZone) == "function" and type(gm.DecodeLoc) == "function"
end

-- GatherMate2's kinds, in our order, then any we don't know
function GP:Kinds()
    local list, seen = {}, {}
    local known = (_G.GatherMate2 and _G.GatherMate2.db_types) or {}
    local have = {}
    for _, k in ipairs(known) do have[k] = true end
    for _, k in ipairs(self.KINDS) do
        if have[k] or #known == 0 then list[#list + 1] = k; seen[k] = true end
    end
    for _, k in ipairs(known) do
        if not seen[k] then list[#list + 1] = k; seen[k] = true end
    end
    return list
end

function GP:KindName(kind) return self.KIND_NAMES[kind] or kind end

-- Calls fn(x, y, nodeName) for every GatherMate2 node of that kind on that map
function GP:EachNode(mapID, kind, fn)
    local gm = _G.GatherMate2
    if not self:HasGatherMate() then return end
    pcall(function()
        for coord, nodeID in gm:GetNodesForZone(mapID, kind, true) do
            local x, y = gm:DecodeLoc(coord)
            local name = gm.GetNameForNode and gm:GetNameForNode(kind, nodeID) or nil
            fn(x, y, name or ("Node " .. tostring(nodeID)))
        end
    end)
end

-- The skip list: node names (Poor Copper Ore, Wilted Peacebloom...) that no
-- route uses, in any zone. Routes that had one drop it when they're rebuilt.
function GP:IsSkipped(name) return self.db.skip[name] == true end

function GP:SetSkipped(name, on)
    if type(name) ~= "string" then return end
    self.db.skip[name] = on and true or nil
    self.nodeVersion = (self.nodeVersion or 0) + 1   -- the HUD's node dots
    self:Changed()
end

-- The skipped names, sorted
function GP:SkippedNames()
    local list = {}
    for name in pairs(self.db.skip) do list[#list + 1] = name end
    table.sort(list)
    return list
end

---------------------------------------------------------------------------
-- Skill levels (since 1.24.0): the Herbalism or Mining skill each herb and
-- vein needs, so New route can colour them like the game's skill colours
-- (red: can't gather yet, orange: always a skill-up, yellow: usually, green:
-- rarely, grey: never) and list only what you can gather. The game doesn't
-- tell addons what a node needs, so it's this table (the original game's
-- levels; nodes not in it get no colour). "Poor" and "Wilted" nodes count as
-- the plain kind.
---------------------------------------------------------------------------
GP.NODE_SKILL = {
    -- herbs
    ["Peacebloom"] = 1, ["Silverleaf"] = 1, ["Earthroot"] = 15, ["Mageroyal"] = 50, ["Briarthorn"] = 70,
    ["Stranglekelp"] = 85, ["Bruiseweed"] = 100, ["Wild Steelbloom"] = 115, ["Grave Moss"] = 120,
    ["Kingsblood"] = 125, ["Liferoot"] = 150, ["Fadeleaf"] = 160, ["Goldthorn"] = 170,
    ["Khadgar's Whisker"] = 185, ["Wintersbite"] = 195, ["Firebloom"] = 205, ["Purple Lotus"] = 210,
    ["Arthas' Tears"] = 220, ["Sungrass"] = 230, ["Blindweed"] = 235, ["Ghost Mushroom"] = 245,
    ["Gromsblood"] = 250, ["Golden Sansam"] = 260, ["Dreamfoil"] = 270, ["Mountain Silversage"] = 280,
    ["Plaguebloom"] = 285, ["Icecap"] = 290, ["Black Lotus"] = 300,
    -- ore
    ["Copper Vein"] = 1, ["Tin Vein"] = 65, ["Incendicite Mineral Vein"] = 65, ["Silver Vein"] = 75,
    ["Ooze Covered Silver Vein"] = 75, ["Lesser Bloodstone Deposit"] = 75, ["Iron Deposit"] = 125,
    ["Indurium Mineral Vein"] = 150, ["Gold Vein"] = 155, ["Ooze Covered Gold Vein"] = 155,
    ["Mithril Deposit"] = 175, ["Ooze Covered Mithril Deposit"] = 175, ["Truesilver Deposit"] = 230,
    ["Ooze Covered Truesilver Deposit"] = 230, ["Dark Iron Deposit"] = 230, ["Small Thorium Vein"] = 245,
    ["Ooze Covered Thorium Vein"] = 245, ["Rich Thorium Vein"] = 275, ["Ooze Covered Rich Thorium Vein"] = 275,
    ["Hakkari Thorium Vein"] = 275,
}
GP.SKILL_KINDS = { ["Herb Gathering"] = true, ["Mining"] = true }
-- colour name -> hex, and how far past the node's level each one lasts
GP.SKILL_COLORS = { red = "ff4040", orange = "ff8040", yellow = "ffff00", green = "40c040", grey = "808080" }

-- The skill a node needs, or nil if we don't know it
function GP:NodeSkill(name)
    if type(name) ~= "string" then return nil end
    local req = self.NODE_SKILL[name]
    if req then return req end
    local plain = name:match("^Poor (.+)$") or name:match("^Wilted (.+)$")
    return plain and self.NODE_SKILL[plain] or nil
end

-- "red", "orange", "yellow", "green" or "grey" for a skill against a node's level
function GP.SkillColor(skill, req)
    if skill < req then return "red" end
    if skill < req + 25 then return "orange" end
    if skill < req + 50 then return "yellow" end
    if skill < req + 100 then return "green" end
    return "grey"
end

-- This character's Herbalism or Mining skill (kind = GatherMate2's kind), or
-- nil if it doesn't have that profession (or the game won't say)
function GP:GatherSkill(kind)
    if not (GetProfessions and GetProfessionInfo) then return nil end
    local ok, p1, p2 = pcall(GetProfessions)
    if not ok then return nil end
    for _, index in ipairs({ p1 or false, p2 or false }) do
        if index then
            local ok2, rank, line = pcall(function(i)
                local r = select(3, GetProfessionInfo(i))
                local l = select(7, GetProfessionInfo(i))
                return r, l
            end, index)
            if ok2 and type(line) == "number" and self.GATHER_SKILL_LINES[line] == kind
                and type(rank) == "number" and not (issecretvalue and issecretvalue(rank)) then
                return rank
            end
        end
    end
    return nil
end

-- A node's colour for this character: the colour name, and whether it can
-- be gathered (nil, true for kinds and nodes we can't judge)
function GP:NodeColor(kind, name, skills)
    if not self.SKILL_KINDS[kind] then return nil, true end
    local req = self:NodeSkill(name)
    local skill
    if skills then skill = skills[kind] else skill = self:GatherSkill(kind) end
    if skill == nil or skill == false then
        -- no such profession: can't gather it (when we know the professions at all)
        local known = self:GatherKinds()
        if next(known) and not known[kind] then return "red", false end
        return nil, true
    end
    if not req then return nil, true end
    local color = self.SkillColor(skill, req)
    return color, color ~= "red"
end

-- What GatherMate2 knows on a map: { { kind =, name =, count =, skip = }, ... }, by kind then name
function GP:ZoneNodes(mapID)
    local list = {}
    for _, kind in ipairs(self:Kinds()) do
        local counts = {}
        self:EachNode(mapID, kind, function(_, _, name) counts[name] = (counts[name] or 0) + 1 end)
        local names = {}
        for name in pairs(counts) do names[#names + 1] = name end
        table.sort(names)
        for _, name in ipairs(names) do
            list[#list + 1] = { kind = kind, name = name, count = counts[name], skip = self:IsSkipped(name) }
        end
    end
    return list
end

-- The maps GatherMate2 has nodes for, sorted by name
function GP:GatherZones()
    local gm = _G.GatherMate2
    local found = {}
    if self:HasGatherMate() and type(gm.gmdbs) == "table" then
        for _, kind in ipairs(self:Kinds()) do
            local db = gm.gmdbs[kind]
            if type(db) == "table" then
                -- GatherMate2 keeps nodes in its saved variables, by map number
                local stores = {}
                if type(rawget(db, "__gm2_base_storage")) == "table" then
                    stores[#stores + 1] = rawget(db, "__gm2_base_storage")
                    for _, s in pairs(rawget(db, "__gm2_storage_map") or {}) do stores[#stores + 1] = s end
                else
                    stores[1] = db
                end
                for _, store in ipairs(stores) do
                    for mapID, nodes in pairs(store) do
                        if type(mapID) == "number" and type(nodes) == "table" and next(nodes) then
                            found[mapID] = true
                        end
                    end
                end
            end
        end
    end
    local here = self:PlayerMap()
    if here then found[here] = true end
    local list = {}
    for mapID in pairs(found) do list[#list + 1] = mapID end
    table.sort(list, function(a, b) return self:MapName(a) < self:MapName(b) end)
    return list
end

-- The nodes a route is made from, as { x, y } map positions (none on the skip list)
function GP:CollectNodes(mapID, kinds)
    local pts = {}
    local skip = self.db.skip
    for kind, names in pairs(kinds) do
        self:EachNode(mapID, kind, function(x, y, name)
            if names[name] and not skip[name] then pts[#pts + 1] = { x, y } end
        end)
    end
    -- the same order every time, whatever order GatherMate2 gives them in
    table.sort(pts, function(a, b) if a[1] ~= b[1] then return a[1] < b[1] end return a[2] < b[2] end)
    return pts
end

-- A name for a route from what's in it: "Peacebloom", "Peacebloom and Silverleaf", "Herbs", "Herbs and Ore"...
function GP:RouteName(mapID, kinds)
    local names, whole = {}, {}
    local all = self:ZoneNodes(mapID)
    local perKind = {}
    for _, n in ipairs(all) do
        if not n.skip then perKind[n.kind] = (perKind[n.kind] or 0) + 1 end
    end
    for _, kind in ipairs(self:Kinds()) do
        local picked = kinds[kind]
        if picked and next(picked) then
            local list = {}
            for name in pairs(picked) do
                if not self:IsSkipped(name) then list[#list + 1] = name end
            end
            table.sort(list)
            if #list > 2 and #list >= (perKind[kind] or 0) then
                whole[#whole + 1] = self:KindName(kind)
            else
                for _, n in ipairs(list) do names[#names + 1] = n end
            end
        end
    end
    for _, w in ipairs(whole) do names[#names + 1] = w end
    if #names == 0 then return "Route" end
    if #names == 1 then return names[1] end
    if #names == 2 then return names[1] .. " and " .. names[2] end
    return names[1] .. ", " .. names[2] .. " and " .. (#names - 2) .. " more"
end

---------------------------------------------------------------------------
-- Routes
---------------------------------------------------------------------------
function GP:RoutesOn(mapID)
    local list = {}
    for _, r in ipairs(self.db.routes) do
        if r.mapID == mapID then list[#list + 1] = r end
    end
    return list
end

-- The maps that have routes, sorted by name
function GP:RouteZones()
    local seen, list = {}, {}
    for _, r in ipairs(self.db.routes) do
        if not seen[r.mapID] then seen[r.mapID] = true; list[#list + 1] = r.mapID end
    end
    table.sort(list, function(a, b) return self:MapName(a) < self:MapName(b) end)
    return list
end

-- Stops on the loop (fewer than nodes when the route only passes near them)
function GP:NodeCount(route) return floor(#route.points / 2) end

-- Nodes the route takes you past
function GP:RouteNodes(route) return route.nodes or self:NodeCount(route) end

-- The route's length in yards, round the loop
function GP:RouteLength(route)
    local w, h = Yards(route.mapID)
    local p = route.points
    local n = floor(#p / 2)
    if n < 2 then return 0 end
    local total = 0
    for i = 1, n do
        local j = i % n + 1
        local dx, dy = (p[2 * j - 1] - p[2 * i - 1]) * w, (p[2 * j] - p[2 * i]) * h
        total = total + sqrt(dx * dx + dy * dy)
    end
    return total
end

local function Round(v) return floor(v * 10000 + 0.5) / 10000 end

---------------------------------------------------------------------------
-- Taboo areas: parts of a zone routes keep out of. No node inside one is
-- used, and a line that would cross one goes round it instead.
---------------------------------------------------------------------------
-- The taboo areas on a map: a list of flat { x1, y1, x2, y2, ... } (map positions)
function GP:Taboos(mapID)
    return self.db.taboos[mapID] or {}
end

-- The taboo areas of a map as walls for the solver (yards), or nil if none.
-- Kept until an area changes.
local wallCache = {}
GP.tabooVersion = 0
local function WallsFor(mapID)
    local list = GP.db.taboos[mapID]
    if not list or #list == 0 then return nil end
    local c = wallCache[mapID]
    if c and c.version == GP.tabooVersion then return c.walls end
    local w, h = Yards(mapID)
    local polys = {}
    for i, xy in ipairs(list) do
        local p = {}
        for k = 1, #xy, 2 do p[k], p[k + 1] = xy[k] * w, xy[k + 1] * h end
        polys[i] = p
    end
    local walls = O.Walls(polys)
    wallCache[mapID] = { version = GP.tabooVersion, walls = walls }
    return walls
end
GP.WallsFor = WallsFor

-- Is this map position inside one of the map's taboo areas?
function GP:InTaboo(mapID, x, y)
    local walls = WallsFor(mapID)
    if not walls then return false end
    local w, h = Yards(mapID)
    return walls:Inside({ x * w, y * h })
end

-- Adds a taboo area (flat list of 3 or more corners, map positions). Turned
-- down if its edges cross. Every route on that map is then worked out again.
function GP:AddTaboo(mapID, xy)
    if type(mapID) ~= "number" or type(xy) ~= "table" or #xy < 6 then
        Print("a taboo area needs at least 3 corners.")
        return false
    end
    local w, h = Yards(mapID)
    local yards = {}
    for k = 1, #xy, 2 do yards[k], yards[k + 1] = xy[k] * w, xy[k + 1] * h end
    if O.SelfCrossing(yards) then
        Print("that area's edges cross each other. Right-click to take corners back until they don't, then Finish.")
        return false
    end
    local copy = {}
    for k = 1, #xy do copy[k] = Round(xy[k]) end
    self.db.taboos[mapID] = self.db.taboos[mapID] or {}
    table.insert(self.db.taboos[mapID], copy)
    self.tabooVersion = self.tabooVersion + 1
    self:Changed()
    self:RebuildZone(mapID)
    return true
end

function GP:DeleteTaboo(mapID, index)
    local list = self.db.taboos[mapID]
    if not (list and list[index]) then return false end
    table.remove(list, index)
    if #list == 0 then self.db.taboos[mapID] = nil end
    self.tabooVersion = self.tabooVersion + 1
    self:Changed()
    self:RebuildZone(mapID)
    return true
end

-- " 3 nodes in taboo areas left out." after a route's chat line, or ""
function GP:TabooNote(route)
    local n = route.taboo or 0
    if n <= 0 then return "" end
    return (" %d node%s in taboo areas left out."):format(n, n == 1 and "" or "s")
end

-- Rebuilds every route on a map, one after another
function GP:RebuildZone(mapID)
    self.queue = self.queue or {}
    for _, route in ipairs(self:RoutesOn(mapID)) do
        local queued = false
        for _, r in ipairs(self.queue) do if r == route then queued = true end end
        if not queued then self.queue[#self.queue + 1] = route end
    end
    self:PumpQueue()
end

-- Starts the next queued rebuild if nothing's being worked out
function GP:PumpQueue()
    local q = self.queue
    while q and #q > 0 and not self.job do
        local route = table.remove(q, 1)
        local alive = false
        for _, r in ipairs(self.db.routes) do if r == route then alive = true end end
        if alive and not route.working then self:RebuildRoute(route) end
    end
end

---------------------------------------------------------------------------
-- Recorded trails (since 1.22.0): ways you walked, which routes follow
-- instead of going straight over hills and through trees. Recording looks
-- at where you are every TRAIL_TICK seconds and keeps a point every
-- TRAIL_STEP yards; a portal, a flight or another zone starts a new piece.
-- Saved per map as flat { x1, y1, x2, y2, ... } (map positions 0-1).
---------------------------------------------------------------------------
GP.TRAIL_TICK = 0.5       -- seconds between looks at where you are
GP.TRAIL_STEP = 8         -- yards between the points kept
GP.TRAIL_JUMP = 120       -- yards in one look: a portal, a hearth or a flight; the trail breaks there
GP.TRAIL_TOLERANCE = 3    -- yards a saved trail may stray from where you went (so it keeps fewer points)
GP.TRAIL_MIN = 30         -- yards: a shorter piece isn't kept
GP.TRAIL_COLOR = { 0.92, 0.66, 0.28 }

-- The trails on a map: a list of flat { x1, y1, x2, y2, ... } (map positions)
function GP:Trails(mapID)
    return self.db.trails[mapID] or {}
end

-- A trail's length in yards
function GP:TrailYards(mapID, xy)
    local w, h = Yards(mapID)
    local total = 0
    for k = 3, #xy - 1, 2 do
        local dx, dy = (xy[k] - xy[k - 2]) * w, (xy[k + 1] - xy[k - 1]) * h
        total = total + sqrt(dx * dx + dy * dy)
    end
    return total
end

-- What the solver works with on a map: its trails (O.Trails) on top of its
-- taboo areas, or just the taboo areas, or nil. Kept until either changes.
local netCache = {}
GP.trailVersion = 0

-- The walking grid of a map's continent (Terrain/Map*.lua) and how the map's
-- yards line up with its cells, or nil. The grids count cells east and south
-- from the far north-west of the continent (TILE / 64 yards each); the world's
-- x runs north and y west. Cached.
local TERRAIN_TILE = 1600 / 3
local terrainCache = {}
function GP:TerrainFor(mapID)
    local c = terrainCache[mapID]
    if c ~= nil then return c or nil end
    local all = ns.TerrainData
    if not (all and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
    terrainCache[mapID] = false
    local ia, a = C_Map.GetWorldPosFromMapPos(mapID, CreateVector2D(0, 0))
    local ib, b = C_Map.GetWorldPosFromMapPos(mapID, CreateVector2D(1, 1))
    if not (a and b and ia and ia == ib and all[ia]) then return nil end
    local data = all[ia]
    local cell = (data.tile or TERRAIN_TILE) / (data.cells or 64)
    local origin = 32 * (data.tile or TERRAIN_TILE)
    local ax, ay = a:GetXY()
    local bx, by = b:GetXY()
    local w, h = Yards(mapID)
    if ax == bx or ay == by then return nil end
    -- cell x = (origin - world y) / cell, world y going from ay (map x 0) to by (map x 1)
    local xf = { (origin - ay) / cell, (origin - ax) / cell, -(by - ay) / (w * cell), -(bx - ax) / (h * cell) }
    c = { data = data, xf = xf, continent = ia }
    terrainCache[mapID] = c
    return c
end

local function NetFor(mapID)
    local walls = WallsFor(mapID)
    local ground = GP.db.terrain and GP:TerrainFor(mapID)
    local list = GP.db.trails[mapID]
    local hasTrails = list and #list > 0
    if not hasTrails and not ground then return walls end
    local c = netCache[mapID]
    if c and c.taboo == GP.tabooVersion and c.trail == GP.trailVersion and c.ground == (ground and true or false) then
        return c.net
    end
    local base = walls
    if ground then base = O.Terrain(ground.data, ground.xf, walls) end
    if not hasTrails then
        netCache[mapID] = { taboo = GP.tabooVersion, trail = GP.trailVersion, ground = ground and true or false, net = base }
        return base
    end
    local w, h = Yards(mapID)
    local lines = {}
    for i, xy in ipairs(list) do
        local l = {}
        for k = 1, #xy, 2 do l[k], l[k + 1] = xy[k] * w, xy[k + 1] * h end
        lines[i] = l
    end
    local net = O.Trails(lines, base)
    netCache[mapID] = { taboo = GP.tabooVersion, trail = GP.trailVersion, ground = ground and true or false, net = net }
    return net
end
GP.NetFor = NetFor

function GP:IsRecording() return self.recording ~= nil end

-- Starts recording a trail where you are
function GP:StartTrail()
    if self.recording then return false end
    local mapID = self:PlayerMap()
    if not (mapID and PlayerPos(mapID)) then
        Print("can't tell where you are here, so there's no trail to record.")
        return false
    end
    self.recording = { mapID = mapID, pts = {}, saved = 0, yards = 0, maps = {} }
    if not self.trailFrame then
        local f = CreateFrame("Frame")
        f.wait = 0
        self.trailFrame = f
    end
    local f = self.trailFrame
    f.wait = 0
    f:SetScript("OnUpdate", function(frame, elapsed)
        frame.wait = frame.wait + (elapsed or 0)
        if frame.wait >= GP.TRAIL_TICK then
            frame.wait = 0
            GP:SampleTrail()
        end
    end)
    self:SampleTrail()
    Print(("recording a trail in %s. Walk or ride the way you want your routes to go, then type "
        .. "|cffffd100/gpf trail|r again (or click Stop recording on the Trails tab) to save it."):format(self:MapName(mapID)))
    self:Changed()
    return true
end

-- The piece being recorded is done (stopped, another zone, a portal): kept
-- (with fewer points, within TRAIL_TOLERANCE of where you went) if it's at
-- least TRAIL_MIN yards long
function GP:EndTrailPiece()
    local rec = self.recording
    if not rec then return end
    local mapID, pts = rec.mapID, rec.pts
    rec.pts, rec.last = {}, nil
    if #pts < 4 then return end
    local len = self:TrailYards(mapID, pts)
    if len < self.TRAIL_MIN then return end
    local w, h = Yards(mapID)
    local yards = {}
    for k = 1, #pts, 2 do yards[k], yards[k + 1] = pts[k] * w, pts[k + 1] * h end
    local keep = O.Simplify(yards, self.TRAIL_TOLERANCE)
    local xy = {}
    for k = 1, #keep, 2 do xy[k], xy[k + 1] = Round(keep[k] / w), Round(keep[k + 1] / h) end
    self.db.trails[mapID] = self.db.trails[mapID] or {}
    table.insert(self.db.trails[mapID], xy)
    self.trailVersion = self.trailVersion + 1
    rec.saved, rec.yards, rec.maps[mapID] = rec.saved + 1, rec.yards + len, true
end

-- One look at where you are (map position) while recording
function GP:TrailPoint(mapID, x, y)
    local rec = self.recording
    if not rec or not (mapID and x and y) then return end
    if mapID ~= rec.mapID then
        self:EndTrailPiece()
        rec.mapID = mapID
    end
    local last = rec.last
    if last then
        local w, h = Yards(mapID)
        local dx, dy = (x - last[1]) * w, (y - last[2]) * h
        local d = sqrt(dx * dx + dy * dy)
        if d > self.TRAIL_JUMP then
            self:EndTrailPiece()   -- went through a portal (or the like): a new piece from here
        elseif d < self.TRAIL_STEP then
            return
        end
    end
    rec.pts[#rec.pts + 1] = Round(x)
    rec.pts[#rec.pts + 1] = Round(y)
    rec.last = { x, y }
    self:DrawWorldMap()
end

function GP:SampleTrail()
    local rec = self.recording
    if not rec then return end
    if UnitOnTaxi and UnitOnTaxi("player") then
        self:EndTrailPiece()   -- a flight isn't a way to walk
        return
    end
    local mapID = self:PlayerMap()
    local x, y
    if mapID then x, y = PlayerPos(mapID) end
    self:TrailPoint(mapID, x, y)
end

-- Stops recording and keeps what you walked. The routes where it was are
-- worked out again to follow it.
function GP:StopTrail()
    local rec = self.recording
    if not rec then return false end
    self:SampleTrail()   -- where you stopped
    self:EndTrailPiece()
    self.recording = nil
    if self.trailFrame then self.trailFrame:SetScript("OnUpdate", nil) end
    if rec.saved == 0 then
        Print(("trail not kept: it needs at least %d yards of walking."):format(self.TRAIL_MIN))
    else
        local where, n = nil, 0
        for m in pairs(rec.maps) do where, n = m, n + 1 end
        local routes = false
        for m in pairs(rec.maps) do if #self:RoutesOn(m) > 0 then routes = true end end
        local text = rec.saved == 1 and ("trail saved in %s, about %s."):format(self:MapName(where), self.FormatYards(rec.yards))
            or ("%d trails saved%s, about %s in all (a portal, a flight or another zone starts a new one)."):format(
                rec.saved, n == 1 and (" in " .. self:MapName(where)) or "", self.FormatYards(rec.yards))
        Print(text .. (routes and " Your routes there are worked out again to follow it." or
            " Routes you make there will follow it."))
        for m in pairs(rec.maps) do self:RebuildZone(m) end
    end
    self:Changed()
    return true
end

function GP:ToggleTrail()
    if self.recording then return self:StopTrail() end
    return self:StartTrail()
end

-- Deletes a trail; the routes on that map are worked out again without it
-- /gpf terrain: is there a grid for your zone, and what's under your feet
function GP:TerrainReport()
    local mapID = self:PlayerMap()
    local state = self.db.terrain and "on" or "|cffff5050off|r"
    local g = mapID and self:TerrainFor(mapID)
    if not g then
        Print(("going round mountains is %s. There's no map of the land for %s, so routes there go straight.")
            :format(state, mapID and self:MapName(mapID) or "where you are"))
        return
    end
    local x, y = PlayerPos(mapID)
    local w, h = Yards(mapID)
    local where = "can't tell where you are"
    if x then
        local net = O.Terrain(g.data, g.xf)
        local p = { x * w, y * h }
        local id, gx, gy, off = net:Snap(p)
        local fx, fy = net:ToCell(p)
        if id then
            where = (gx == floor(fx) and gy == floor(fy)) and ("you're on walkable ground (cell %d, %d)"):format(gx, gy)
                or ("the nearest walkable ground is %d yards away"):format(max(1, floor(off + 0.5)))
        else
            where = "there's no walkable ground on the map where you stand"
        end
    end
    Print(("going round mountains is %s. %s has a map of the land (continent %d): %s.")
        :format(state, self:MapName(mapID), g.continent, where))
end

-- Routes follow the land (the walking grids) or not. Every route on a map
-- that has a grid is worked out again.
function GP:SetTerrain(on)
    on = on and true or false
    if (self.db.terrain and true or false) == on then return end
    self.db.terrain = on
    self:Changed()
    for _, m in ipairs(self:RouteZones()) do
        if self:TerrainFor(m) then self:RebuildZone(m) end
    end
end

function GP:DeleteTrail(mapID, index)
    local list = self.db.trails[mapID]
    if not (list and list[index]) then return false end
    table.remove(list, index)
    if #list == 0 then self.db.trails[mapID] = nil end
    self.trailVersion = self.trailVersion + 1
    self:Changed()
    self:RebuildZone(mapID)
    return true
end

-- Timed runs (since 1.15.0): route.minutes (5-60; nil = the whole zone).
-- The yards it may be: that many minutes at your speed (GP:Speed()).
function GP:RunYards(route)
    local m = route.minutes
    if not (type(m) == "number" and m > 0) then return nil end
    return m * 60 * self:Speed()
end

local function LoopYards(stops)
    local total, n = 0, #stops
    for i = 1, n > 1 and n or 0 do total = total + O.Euclid(stops[i], stops[i % n + 1]) end
    return total
end

-- The busiest loop through pts (yards) no longer than maxLen, passing within
-- sight: O.Budget picks the nodes, Shortcut and Expand make the loop. With
-- sight (or taboo areas) the real loop differs from Budget's estimate, so the
-- budget is scaled and tried again (TIMED_TRIES), keeping the one with the
-- most nodes that fits. Returns the nodes used and the stops.
GP.TIMED_TRIES = 4
GP.RUN_MINUTES = { 0, 60, 5 }   -- New route's Lap time slider: min, max, step (0 = whole zone)
function GP.TimedLoop(pts, maxLen, sight)
    local budget = maxLen
    local bestPts, bestStops, smallPts, smallStops, smallLen
    for _ = 1, GP.TIMED_TRIES do
        local sub = O.Budget(pts, budget, sight)
        local stops = O.Expand(O.Shortcut(sub, sight))
        local len = LoopYards(stops)
        if len <= maxLen + 0.5 then
            if not bestPts or #sub > #bestPts then bestPts, bestStops = sub, stops end
            if #sub == #pts or len >= maxLen * 0.93 then break end
        elseif not smallLen or len < smallLen then
            smallPts, smallStops, smallLen = sub, stops, len
        end
        budget = budget * maxLen / math.max(len, 1) * (len > maxLen and 0.97 or 1)
    end
    if bestPts then return bestPts, bestStops end
    return smallPts, smallStops   -- nothing fitted: the shortest it found
end

-- " A 10 min run: the busiest 40 of 200 nodes." for chat
function GP:TimedNote(route)
    if not (route.minutes and route.allNodes) then return "" end
    return (" A %d min run: the busiest %d of %d nodes."):format(route.minutes, route.nodes or 0, route.allNodes)
end

-- Turns a loop (flat { x1, y1, ... }) round, keeping its first stop:
-- 1, n, n-1, ... 2
local function ReversePoints(flat)
    local n = floor(#flat / 2)
    local out = { flat[1], flat[2] }
    for i = n, 2, -1 do
        out[#out + 1] = flat[2 * i - 1]
        out[#out + 1] = flat[2 * i]
    end
    return out
end
GP.ReversePoints = ReversePoints

-- Is a loop clockwise as seen on the map (map y runs down)?
local function Clockwise(flat)
    local n, sum = floor(#flat / 2), 0
    for i = 1, n do
        local j = i % n + 1
        sum = sum + flat[2 * i - 1] * flat[2 * j] - flat[2 * j - 1] * flat[2 * i]
    end
    return sum >= 0
end
GP.Clockwise = Clockwise

-- A newly found loop always goes clockwise round the map, or anticlockwise
-- if the route was turned round (Reverse), so Rebuild keeps the way you ride it
local function Orient(flat, reversed)
    if floor(#flat / 2) < 3 then return flat end
    if Clockwise(flat) == (reversed and true or false) then return ReversePoints(flat) end
    return flat
end

-- Reads the route's nodes from GatherMate2 and finds the shortest loop.
-- Runs inside a job (it pauses now and then). Returns how many nodes it read.
local function Build(route)
    local raw = GP:CollectNodes(route.mapID, route.kinds)
    local w, h = Yards(route.mapID)
    local walls = NetFor(route.mapID)   -- taboo areas and trails
    local pts = {}
    for _, p in ipairs(raw) do
        local q = { p[1] * w, p[2] * h }
        if not (walls and walls:Inside(q)) then pts[#pts + 1] = q end   -- none from inside a taboo area
    end
    O.SetWalls(walls)
    local stops
    local all = #pts
    local maxLen = GP:RunYards(route)
    if maxLen then
        pts, stops = GP.TimedLoop(pts, maxLen, route.sight or 0)
    else
        stops = O.Expand(O.Shortcut(pts, route.sight or 0))
    end
    O.SetWalls(nil)
    if walls and walls.Rest then walls:Rest() end   -- the grid's big tables can go
    route.allNodes = maxLen and all or nil   -- timed run: how many there were to pick from
    local flat = {}
    for _, p in ipairs(stops) do
        flat[#flat + 1] = Round(p[1] / w)
        flat[#flat + 1] = Round(p[2] / h)
    end
    route.points = Orient(flat, route.reversed)
    route.nodes = #pts
    route.taboo = #raw - #pts   -- left out: in taboo areas
    route.length = GP:RouteLength(route)
    return #pts
end

-- One route is worked out at a time, a little each frame, so a big one
-- doesn't freeze the game
local BUDGET_MS = 10
local clock = debugprofilestop or function() return GetTime() * 1000 end

function GP:Busy() return self.job ~= nil end

function GP:RunJob(fn, done)
    if self.job then return false end
    local co = coroutine.create(fn)
    self.job = co
    O.Pause = function()
        if coroutine.running() == co then coroutine.yield() end
    end
    local driver = self.jobFrame
    if not driver then
        driver = CreateFrame("Frame")
        self.jobFrame = driver
    end
    driver:SetScript("OnUpdate", function()
        local start = clock()
        repeat
            local ok, a, b = coroutine.resume(co)
            if not ok then
                driver:SetScript("OnUpdate", nil)
                self.job = nil
                O.Pause = function() end
                O.SetWalls(nil)
                Print("|cffff5050couldn't work out the route:|r " .. tostring(a))
                if self.Changed then self:Changed() end
                return
            end
            if coroutine.status(co) == "dead" then
                driver:SetScript("OnUpdate", nil)
                self.job = nil
                O.Pause = function() end
                done(a, b)
                self:PumpQueue()
                return
            end
        until clock() - start > BUDGET_MS
    end)
    if self.Changed then self:Changed() end
    return true
end

GP.FormatYards = function(v)
    v = floor((v or 0) + 0.5)
    local s = tostring(v):reverse():gsub("(%d%d%d)", "%1,"):reverse()
    return (s:gsub("^,", "")) .. " yards"
end

-- How fast you travel, in yards a second, for a lap's time: the last mount
-- speed seen (db.speed), else your speed on foot (7)
GP.FOOT_SPEED = 7
function GP:Speed()
    local s = self.db and self.db.speed
    return type(s) == "number" and s > 0 and s or self.FOOT_SPEED
end

-- Remember your ground speed while it's faster than on foot (mounted). The
-- game can hide it (a secret value), then it's left alone. True if it changed.
function GP:SampleSpeed()
    if not (GetUnitSpeed and self.db) then return false end
    local ok, changed = pcall(function()
        local _, run = GetUnitSpeed("player")
        if issecretvalue and issecretvalue(run) then return false end
        if type(run) ~= "number" or run <= self.FOOT_SPEED + 0.5 or run > 100 then return false end
        run = floor(run * 10 + 0.5) / 10
        if run == self.db.speed then return false end
        self.db.speed = run
        return true
    end)
    return ok and changed or false
end

-- About how long one lap of a route takes at Speed(), in words
function GP:LapTime(route)
    local secs = (route.length or self:RouteLength(route)) / self:Speed()
    if secs < 60 then return "under a minute" end
    local mins = floor(secs / 60 + 0.5)
    if mins < 60 then return ("about %d min"):format(mins) end
    return ("about %d h %02d min"):format(floor(mins / 60), mins % 60)
end

-- The route on this map already called this (any case, spaces round it ignored), but not `except`
function GP:RouteNamed(mapID, name, except)
    local want = type(name) == "string" and name:match("^%s*(.-)%s*$"):lower()
    if not want or want == "" then return nil end
    for _, r in ipairs(self.db.routes) do
        if r ~= except and r.mapID == mapID and r.name:match("^%s*(.-)%s*$"):lower() == want then return r end
    end
end

local function NameTakenMessage(name, mapID)
    return ("there's already a route called |cffffd100%s|r in %s. Give this one another name, "
        .. "or Rebuild that one."):format(name, GP:MapName(mapID))
end

-- Is any node picked in kinds ({ [kind] = { [name] = true } }) that isn't skipped?
function GP:AnyPicked(kinds)
    for _, names in pairs(kinds or {}) do
        for name, on in pairs(names) do
            if on and not self:IsSkipped(name) then return true end
        end
    end
    return false
end

-- opts: mapID, kinds = { [kind] = { [name] = true } }, name, sight, minutes (timed run; 0/nil = whole zone)
function GP:NewRoute(opts)
    if not self:HasGatherMate() then
        Print("needs GatherMate2, where the nodes come from.")
        return nil
    end
    if not self:AnyPicked(opts.kinds) then
        Print("pick at least one kind of node.")
        return nil
    end
    if self.job then
        Print("still working out the last route. Try again in a moment.")
        return nil
    end
    local name = (type(opts.name) == "string" and opts.name:match("^%s*(.-)%s*$")) or ""
    if name == "" then name = self:RouteName(opts.mapID, opts.kinds) end
    if self:RouteNamed(opts.mapID, name) then
        Print(NameTakenMessage(name, opts.mapID))
        return nil
    end
    local route = {
        id = self.db.nextID,
        mapID = opts.mapID,
        name = name,
        kinds = opts.kinds,
        sight = opts.sight or 0,
        minutes = (opts.minutes or 0) > 0 and opts.minutes or nil,
        color = { unpack(self.COLORS[(self.db.nextColor - 1) % #self.COLORS + 1]) },
        shown = true,
        points = {},
        working = true,
    }
    self.db.nextID = self.db.nextID + 1
    self.db.nextColor = self.db.nextColor % #self.COLORS + 1
    table.insert(self.db.routes, route)
    self:RunJob(function() return Build(route) end, function(read)
        route.working = nil
        if self:NodeCount(route) < 2 then
            self:DeleteRoute(route)
            Print("GatherMate2 has " .. (read == 1 and "only one" or "no") .. " node of those kinds in "
                .. self:MapName(route.mapID) .. ", so there's no route to make.")
            return
        end
        self.started[route.id] = nil   -- smart start from where you are
        Print(("made |cffffd100%s|r in %s: %d nodes, %s round.%s"):format(route.name, self:MapName(route.mapID),
            self:RouteNodes(route), self.FormatYards(route.length), self:TimedNote(route) .. self:TabooNote(route)))
        self:Changed()
    end)
    return route
end

-- Reads the nodes again (GatherMate2 may know more by now) and finds the loop again
function GP:RebuildRoute(route)
    if self.job then
        Print("still working out the last route. Try again in a moment.")
        return false
    end
    if not self:HasGatherMate() then
        Print("needs GatherMate2, where the nodes come from.")
        return false
    end
    local before, oldPoints, oldNodes = self:RouteNodes(route), route.points, route.nodes
    route.working = true
    return self:RunJob(function() return Build(route) end, function()
        route.working = nil
        if self:NodeCount(route) < 2 then
            route.points, route.nodes = oldPoints, oldNodes   -- (GatherMate2's data went missing: keep what was there)
            Print("GatherMate2 has no nodes for " .. route.name .. " now, so it was left as it was.")
        else
            local after = self:RouteNodes(route)
            self.started[route.id] = nil
            Print(("%s: %d nodes (%s), %s round.%s"):format(route.name, after,
                after == before and "no change" or ((after > before and "+" or "") .. (after - before)),
                self.FormatYards(route.length), self:TimedNote(route) .. self:TabooNote(route)))
        end
        self:Changed()
    end)
end

-- Changes a route's options (opts as for NewRoute) and finds its loop again.
-- Turned down like NewRoute; if no loop can be made, the route stays as it was.
function GP:EditRoute(route, opts)
    if not self:HasGatherMate() then
        Print("needs GatherMate2, where the nodes come from.")
        return false
    end
    if not self:AnyPicked(opts.kinds) then
        Print("pick at least one kind of node.")
        return false
    end
    if self.job then
        Print("still working out the last route. Try again in a moment.")
        return false
    end
    local mapID = opts.mapID or route.mapID
    local name = (type(opts.name) == "string" and opts.name:match("^%s*(.-)%s*$")) or ""
    if name == "" then name = self:RouteName(mapID, opts.kinds) end
    if self:RouteNamed(mapID, name, route) then
        Print(NameTakenMessage(name, mapID))
        return false
    end
    local old = { mapID = route.mapID, name = route.name, kinds = route.kinds,
        sight = route.sight, points = route.points, nodes = route.nodes, length = route.length,
        minutes = route.minutes or false, allNodes = route.allNodes or false }
    route.mapID, route.name, route.kinds = mapID, name, opts.kinds
    route.sight = opts.sight or 0
    route.minutes = (opts.minutes or 0) > 0 and opts.minutes or nil
    route.working = true
    self:RunJob(function() return Build(route) end, function(read)
        route.working = nil
        if self:NodeCount(route) < 2 then
            for k, v in pairs(old) do route[k] = v or nil end
            Print("GatherMate2 has " .. (read == 1 and "only one" or "no") .. " node of those kinds in "
                .. self:MapName(mapID) .. ", so " .. route.name .. " was left as it was.")
        else
            self.started[route.id] = nil
            Print(("changed |cffffd100%s|r in %s: %d nodes, %s round.%s"):format(route.name, self:MapName(route.mapID),
                self:RouteNodes(route), self.FormatYards(route.length), self:TimedNote(route) .. self:TabooNote(route)))
        end
        self:Changed()
    end)
    return true
end

function GP:DeleteRoute(route)
    for i, r in ipairs(self.db.routes) do
        if r == route then table.remove(self.db.routes, i) break end
    end
    self:Changed()
end

function GP:RenameRoute(route, name)
    if type(name) == "string" and name:match("%S") then
        name = name:match("^%s*(.-)%s*$")
        if self:RouteNamed(route.mapID, name, route) then
            Print(NameTakenMessage(name, route.mapID))
            return false
        end
        route.name = name
        self:Changed()
        return true
    end
    return false
end

function GP:SetRouteShown(route, on)
    route.shown = on and true or false
    if on then self.started[route.id] = nil end   -- smart start from where you are
    self:Changed()
end

function GP:SetRouteColor(route, r, g, b)
    route.color = { r, g, b }
    self:Changed()
end

-- A node GatherMate2 just found goes into each route of its kind on that map,
-- where it adds the least walking. One already there (within 5 yards of a stop,
-- or its "route passes within" distance of the line) is left alone.
function GP:AddNode(mapID, kind, x, y, name)
    if not self.db.autoAdd or self:IsSkipped(name) then return 0 end
    local w, h = Yards(mapID)
    local walls = NetFor(mapID)
    if walls and walls:Inside({ x * w, y * h }) then return 0 end   -- in a taboo area
    local added = 0
    for _, route in ipairs(self:RoutesOn(mapID)) do
        -- (a timed run keeps to its time: new nodes join it on Rebuild, if they fit)
        if not route.working and not route.minutes and route.kinds[kind] and route.kinds[kind][name] then
            local p, n = route.points, self:NodeCount(route)
            local near, sight = 5, route.sight or 0
            local c = { x * w, y * h }
            local pts, tour, close = {}, {}, false
            for i = 1, n do
                pts[i] = { p[2 * i - 1] * w, p[2 * i] * h }
                tour[i] = i
                if O.Dist(pts[i], c) <= near then close = true end
            end
            for i = 1, (sight > 0 and n > 1) and n or 0 do
                if O.SegDist(pts[i], pts[i % n + 1], c) <= sight then close = true end
            end
            if not close then
                O.SetWalls(walls)
                local at = O.BestInsert(pts, tour, c)
                local spot = c
                if sight > 0 and n > 1 then
                    spot = O.Place(pts[at], pts[at % n + 1], c, sight)
                end
                -- with taboo areas or trails, the points the new legs bend at go in too
                local add = {}
                if walls then
                    for _, v in ipairs(walls:Path(pts[at], spot)) do add[#add + 1] = v end
                end
                add[#add + 1] = spot
                if walls and n > 1 then
                    for _, v in ipairs(walls:Path(spot, pts[at % n + 1])) do add[#add + 1] = v end
                end
                O.SetWalls(nil)
                for k, v in ipairs(add) do
                    table.insert(p, 2 * (at + k - 1) + 1, Round(v[1] / w))
                    table.insert(p, 2 * (at + k - 1) + 2, Round(v[2] / h))
                end
                route.length = self:RouteLength(route)
                if route.nodes then route.nodes = route.nodes + 1 end
                added = added + 1
            end
        end
    end
    if added > 0 then self:Changed() end
    return added
end

-- A node deleted in GatherMate2 leaves the routes that have it (not ones that
-- only pass near their nodes)
function GP:RemoveNode(mapID, kind, x, y, name)
    local w, h = Yards(mapID)
    local walls = NetFor(mapID)
    local removed = 0
    for _, route in ipairs(self:RoutesOn(mapID)) do
        if not route.working and route.kinds[kind] and route.kinds[kind][name]
            and (route.sight or 0) == 0 then
            local p = route.points
            for i = 1, self:NodeCount(route) do
                local dx, dy = (p[2 * i - 1] - x) * w, (p[2 * i] - y) * h
                if sqrt(dx * dx + dy * dy) < 1 then
                    table.remove(p, 2 * i - 1)
                    table.remove(p, 2 * i - 1)
                    local n = self:NodeCount(route)
                    if walls and n >= 2 then
                        -- its neighbours now meet: round any taboo area, or along the trails, between them
                        local a = (i - 2) % n + 1
                        local b = a % n + 1
                        local pa, pb = { p[2 * a - 1] * w, p[2 * a] * h }, { p[2 * b - 1] * w, p[2 * b] * h }
                        for k, v in ipairs(walls:Path(pa, pb)) do
                            table.insert(p, 2 * (a + k - 1) + 1, Round(v[1] / w))
                            table.insert(p, 2 * (a + k - 1) + 2, Round(v[2] / h))
                        end
                    end
                    route.length = self:RouteLength(route)
                    if route.nodes then route.nodes = route.nodes - 1 end
                    removed = removed + 1
                    break
                end
            end
        end
    end
    if removed > 0 then self:Changed() end
    return removed
end

-- Combine duplicates: GatherMate2 sometimes saves the same herb or vein more
-- than once in one place (stacked icons with one name listed three times).
-- Its own Cleanup Database merges nodes of the same kind closer than its
-- cleanup range (15 yards); we only start it, through its CleanupDB.
function GP:CombineDuplicates()
    local gm = _G.GatherMate2
    if not (self:HasGatherMate() and type(gm.CleanupDB) == "function") then
        Print("combining duplicates needs |cffffd100GatherMate2|r.")
        return false
    end
    self.combining = true
    if not pcall(gm.CleanupDB, gm) then
        self.combining = nil
        Print("GatherMate2 couldn't combine the duplicates. Try Cleanup Database in GatherMate2's own options.")
        return false
    end
    return true
end

function GP:ListenToGatherMate()
    if self.listening or not self:HasGatherMate() then return end
    local gm = _G.GatherMate2
    if type(gm.RegisterMessage) ~= "function" then return end
    local function decode(coord)
        local ok, x, y = pcall(gm.DecodeLoc, gm, coord)
        if ok then return x, y end
    end
    local listener = {}
    pcall(gm.RegisterMessage, listener, "GatherMate2NodeAdded", function(_, zone, kind, coord, name)
        local x, y = decode(coord)
        self.nodeVersion = self.nodeVersion + 1   -- the HUD's node dots
        if x then self:MarkPicked(zone, kind, x, y, name) end
        if x and type(name) == "string" then self:AddNode(zone, kind, x, y, name) end
    end)
    pcall(gm.RegisterMessage, listener, "GatherMate2NodeDeleted", function(_, zone, kind, coord, name)
        local x, y = decode(coord)
        self.nodeVersion = self.nodeVersion + 1
        -- GatherMate2 combining duplicates: another copy of the node stays, so its stop does too
        local ok, cleaning = pcall(gm.IsCleanupRunning, gm)
        if self.combining or (ok and cleaning) then return end
        if x and type(name) == "string" then self:RemoveNode(zone, kind, x, y, name) end
    end)
    pcall(gm.RegisterMessage, listener, "GatherMate2Cleanup", function()
        self.nodeVersion = self.nodeVersion + 1
        if self.combining then
            self.combining = nil
            Print("duplicate nodes combined. Click Rebuild on a route to take out any stops it had twice.")
        end
        self:Changed()
    end)
    self.listening = true
end

---------------------------------------------------------------------------
-- Lines
---------------------------------------------------------------------------
-- A pool of lines on a frame: Get() hands out the next one; Done() hides the rest
local function LinePool(frame, layer)
    local pool = { lines = {}, used = 0 }
    function pool:Begin() self.used = 0 end
    function pool:Get()
        self.used = self.used + 1
        local line = self.lines[self.used]
        if not line then
            line = frame:CreateLine(nil, layer or "OVERLAY")
            line:SetTexture("Interface\\Buttons\\WHITE8X8")
            self.lines[self.used] = line
        end
        line:Show()
        return line
    end
    function pool:Done()
        for i = self.used + 1, #self.lines do self.lines[i]:Hide() end
    end
    return pool
end
GP.LinePool = LinePool

local function Paint(line, c, alpha, width)
    line:SetVertexColor(c[1], c[2], c[3], alpha)
    line:SetThickness(width)
end

-- Dashed and dotted lines (since 1.24.0): the pieces of one leg, `len` long,
-- to draw. `walked` is how far along the loop the leg starts, so the pattern
-- runs on round corners. Each piece is { from, to } along the leg (0..len).
-- Dashes are 3 widths long with 2 widths between; dots are a width long
-- (square) with 2 widths between; never under DASH_MIN pixels.
GP.DASH_MIN = 3
GP.MAX_DASHES = 4000   -- more than this on one map: the rest is drawn solid
function GP.DashPieces(style, width, walked, len)
    if style ~= "dashed" and style ~= "dotted" then return { { 0, len } } end
    local on = style == "dashed" and max(GP.DASH_MIN * 2, width * 3) or max(1, width)
    local off = max(GP.DASH_MIN, width * 2)
    local period = on + off
    local out = {}
    local at = -(walked % period)   -- where the pattern's period that holds the leg's start began
    while at < len do
        local a, b = max(0, at), min(len, at + on)
        if b > a then out[#out + 1] = { a, b } end
        at = at + period
    end
    return out
end

-- Draws one leg a -> b in a line style. Pixels; `walked` as for DashPieces.
-- clipA, clipB (optional): only the part between these points along the leg
-- (0..len) is drawn (the minimap's edge). budget: { n = dashes left }.
-- Returns the leg's length.
local function DrawLeg(pool, rel, point, ax, ay, bx, by, color, alpha, width, style, walked, clipA, clipB, budget)
    local dx, dy = bx - ax, by - ay
    local len = sqrt(dx * dx + dy * dy)
    if len <= 0 then return 0 end
    clipA, clipB = clipA or 0, clipB or len
    if style ~= "solid" and budget and budget.n <= 0 then style = "solid" end
    for _, piece in ipairs(GP.DashPieces(style, width, walked, len)) do
        local s, e = max(piece[1], clipA), min(piece[2], clipB)
        if e > s then
            local line = pool:Get()
            Paint(line, color, alpha, width)
            line:SetStartPoint(point, rel, ax + dx * s / len, ay + dy * s / len)
            line:SetEndPoint(point, rel, ax + dx * e / len, ay + dy * e / len)
            if budget and style ~= "solid" then budget.n = budget.n - 1 end
        end
    end
    return len
end
GP.DrawLeg = DrawLeg

-- The color a route's line is drawn in: its own, or the one picked for that map
-- ("world" or "minimap") on the Display tab
function GP:LineColor(route, where)
    local db = self.db
    if db[where .. "RouteColor"] then return route.color end
    return db[where .. "Color"]
end

-- Display tab's color for every line on that map ("world" or "minimap")
function GP:SetLineColor(where, r, g, b)
    self.db[where .. "Color"] = { r, g, b }
    self:Changed()
end

-- Arrows along a loop whose stops are at xs[i], ys[i] (pixels, in loop order):
-- one every `spacing` pixels of the way round, the first half a spacing in,
-- each { x, y, dx, dy } with dx, dy the way to ride (length 1). reverse rides
-- the loop the other way. Fewer than 3 stops (there and back): none.
local MAX_ARROWS = 2000
local function ArrowMarks(xs, ys, n, spacing, reverse)
    local marks = {}
    if n < 3 or not (spacing > 0) then return marks end
    local nextAt, walked = spacing / 2, 0
    for k = 1, n do
        local i = reverse and (k == 1 and 1 or n - k + 2) or k
        local j = reverse and (i == 1 and n or i - 1) or i % n + 1
        local dx, dy = xs[j] - xs[i], ys[j] - ys[i]
        local len = sqrt(dx * dx + dy * dy)
        if len > 0 then
            while nextAt <= walked + len do
                local t = (nextAt - walked) / len
                marks[#marks + 1] = { xs[i] + dx * t, ys[i] + dy * t, dx / len, dy / len }
                if #marks >= MAX_ARROWS then return marks end
                nextAt = nextAt + spacing
            end
            walked = walked + len
        end
    end
    return marks
end
GP.ArrowMarks = ArrowMarks

-- One arrow (a ">" of two lines) centred on x, y, pointing along dx, dy
local function DrawArrow(pool, rel, point, x, y, dx, dy, size, color, alpha, width)
    local tx, ty = x + dx * size / 2, y + dy * size / 2
    local bx, by = tx - dx * size, ty - dy * size
    local px, py = -dy * size * 0.6, dx * size * 0.6
    for side = -1, 1, 2 do
        local line = pool:Get()
        Paint(line, color, alpha, width)
        line:SetStartPoint(point, rel, bx + px * side, by + py * side)
        line:SetEndPoint(point, rel, tx, ty)
    end
end
GP.ARROW_GAP = { world = 80, minimap = 40, hud = 60 }   -- pixels on screen between arrows

-- The point of a loop (xs, ys, n stops; 2 stops: one leg) nearest to px, py:
-- x, y, how far away it is, and the leg it's on (from stop leg to the next)
local function NearestOnLoop(xs, ys, n, px, py)
    local bx, by, best, leg
    local legs = n == 2 and 1 or n
    for i = 1, legs do
        local j = i % n + 1
        local ax, ay = xs[i], ys[i]
        local dx, dy = xs[j] - ax, ys[j] - ay
        local len2 = dx * dx + dy * dy
        local t = len2 > 0 and max(0, min(1, ((px - ax) * dx + (py - ay) * dy) / len2)) or 0
        local x, y = ax + dx * t, ay + dy * t
        local d = (x - px) ^ 2 + (y - py) ^ 2
        if not best or d < best then bx, by, best, leg = x, y, d, i end
    end
    if best then return bx, by, sqrt(best), leg end
end
GP.NearestOnLoop = NearestOnLoop

-- Dashes from the middle (0, 0) toward x, y, as far as `reach` pixels at most
GP.JOIN_DASH, GP.JOIN_GAP, GP.JOIN_MIN = 6, 4, 20   -- pixels, pixels, yards (closer: no line)
local function DrawJoin(pool, rel, x, y, reach, color, alpha, width)
    local d = sqrt(x * x + y * y)
    if d <= 0 then return end
    local ux, uy = x / d, y / d
    local stop, at = min(d, reach), 0
    while at < stop do
        local to = min(at + GP.JOIN_DASH, stop)
        local line = pool:Get()
        Paint(line, color, alpha, width)
        line:SetStartPoint("CENTER", rel, ux * at, uy * at)
        line:SetEndPoint("CENTER", rel, ux * to, uy * to)
        at = to + GP.JOIN_GAP
    end
end

---------------------------------------------------------------------------
-- World map: one pin over the whole map holds the lines
---------------------------------------------------------------------------
GatherPathForeverPinMixin = CreateFromMixins and MapCanvasPinMixin and CreateFromMixins(MapCanvasPinMixin) or {}
local Pin = GatherPathForeverPinMixin

function Pin:OnLoad()
    self:SetIgnoreGlobalPinScale(true)
    self:UseFrameLevelType("PIN_FRAME_LEVEL_MAP_HIGHLIGHT")
    self.pool = LinePool(self, "OVERLAY")
    self.arrows = LinePool(self, "OVERLAY")
    self.taboo = LinePool(self, "ARTWORK")   -- taboo areas, under the routes
    self.trail = LinePool(self, "ARTWORK")   -- recorded trails, under the routes too
    self.draft = LinePool(self, "OVERLAY")   -- the area being drawn
    self:SetScript("OnUpdate", function(pin) if GP.drawing then pin:DrawDraft() end end)
end

function Pin:OnAcquired()
    self:SetPosition(0.5, 0.5)
    self:OnCanvasSizeChanged()
end

function Pin:OnCanvasSizeChanged()
    local map = self:GetMap()
    self:SetSize(map:DenormalizeHorizontalSize(1), map:DenormalizeVerticalSize(1))
end

function Pin:OnCanvasScaleChanged()
    self:Draw()
end

-- Diagonal hatching inside a polygon (xs, ys, n corners, in pixels): lines
-- along x + y = c every `spacing` pixels, as { x1, y1, x2, y2 } pieces
local MAX_HATCH = 600
local function HatchSpans(xs, ys, n, spacing)
    local out = {}
    if n < 3 or not (spacing > 0) then return out end
    local lo, hi = math.huge, -math.huge
    for i = 1, n do
        local u = xs[i] + ys[i]
        lo, hi = min(lo, u), max(hi, u)
    end
    local c = (floor(lo / spacing) + 1) * spacing
    while c < hi do
        local cuts = {}
        for i = 1, n do
            local j = i % n + 1
            local fi, fj = xs[i] + ys[i] - c, xs[j] + ys[j] - c
            if (fi > 0) ~= (fj > 0) then
                local t = fi / (fi - fj)
                cuts[#cuts + 1] = xs[i] + (xs[j] - xs[i]) * t
            end
        end
        table.sort(cuts)
        for k = 1, #cuts - 1, 2 do
            out[#out + 1] = { cuts[k], c - cuts[k], cuts[k + 1], c - cuts[k + 1] }
            if #out >= MAX_HATCH then return out end
        end
        c = c + spacing
    end
    return out
end
GP.HatchSpans = HatchSpans

GP.TABOO_COLOR = { 0.95, 0.22, 0.15 }
GP.HATCH_GAP = 12   -- pixels on screen between hatch lines

-- The taboo areas of the map shown: a red outline, hatched inside
function Pin:DrawTaboos(mapID, w, h, scale)
    local pool = self.taboo
    pool:Begin()
    local db = GP.db
    if db and (db.tabooShow or GP.drawing) and mapID then
        local c = GP.TABOO_COLOR
        for _, xy in ipairs(GP:Taboos(mapID)) do
            local n = floor(#xy / 2)
            local xs, ys = {}, {}
            for i = 1, n do xs[i], ys[i] = xy[2 * i - 1] * w, -xy[2 * i] * h end
            for i = 1, n do
                local j = i % n + 1
                local line = pool:Get()
                Paint(line, c, 0.9, 2 / scale)
                line:SetStartPoint("TOPLEFT", self, xs[i], ys[i])
                line:SetEndPoint("TOPLEFT", self, xs[j], ys[j])
            end
            for _, sp in ipairs(HatchSpans(xs, ys, n, GP.HATCH_GAP / scale)) do
                local line = pool:Get()
                Paint(line, c, 0.4, 1 / scale)
                line:SetStartPoint("TOPLEFT", self, sp[1], sp[2])
                line:SetEndPoint("TOPLEFT", self, sp[3], sp[4])
            end
        end
    end
    pool:Done()
end

-- The area being drawn: its corners joined, and on to the cursor
function Pin:DrawDraft()
    local pool = self.draft
    if not pool then return end
    pool:Begin()
    local d = GP.drawing
    local map = self:GetMap()
    if d and map and map:GetMapID() == d.mapID then
        local w, h = self:GetWidth(), self:GetHeight()
        local scale = self:GetEffectiveScale() / max(0.01, map:GetEffectiveScale())
        local pts = d.pts
        local n = floor(#pts / 2)
        local xs, ys = {}, {}
        for i = 1, n do xs[i], ys[i] = pts[2 * i - 1] * w, -pts[2 * i] * h end
        local c, gold = GP.TABOO_COLOR, { 1, 0.82, 0 }
        local function Seg(ax, ay, bx, by, color, alpha, width)
            local line = pool:Get()
            Paint(line, color, alpha, width / scale)
            line:SetStartPoint("TOPLEFT", self, ax, ay)
            line:SetEndPoint("TOPLEFT", self, bx, by)
        end
        for i = 1, n - 1 do Seg(xs[i], ys[i], xs[i + 1], ys[i + 1], c, 1, 2) end
        -- each corner a small gold square
        for i = 1, n do
            local r = 3 / scale
            Seg(xs[i] - r, ys[i], xs[i] + r, ys[i], gold, 1, 6)
        end
        if n > 0 and map.GetNormalizedCursorPosition then
            local ok, cx, cy = pcall(map.GetNormalizedCursorPosition, map)
            if ok and cx and cx >= 0 and cx <= 1 and cy >= 0 and cy <= 1 then
                Seg(xs[n], ys[n], cx * w, -cy * h, c, 0.7, 1.5)
                if n >= 2 then Seg(cx * w, -cy * h, xs[1], ys[1], c, 0.35, 1) end
            end
        end
    end
    pool:Done()
end

-- Where a route's map sits on the map shown: offsets and sizes (0..1), or nil
-- The recorded trails of the map shown (and the one being recorded, brighter)
function Pin:DrawTrails(mapID, w, h, scale)
    local pool = self.trail
    if not pool then return end
    pool:Begin()
    local db, rec = GP.db, GP.recording
    local function Line(xy, alpha, width)
        for k = 3, #xy - 1, 2 do
            local line = pool:Get()
            Paint(line, GP.TRAIL_COLOR, alpha, width / scale)
            line:SetStartPoint("TOPLEFT", self, xy[k - 2] * w, -xy[k - 1] * h)
            line:SetEndPoint("TOPLEFT", self, xy[k] * w, -xy[k + 1] * h)
        end
    end
    if db and mapID and (db.trailShow or rec) then
        for _, xy in ipairs(GP:Trails(mapID)) do Line(xy, 0.75, 2) end
    end
    if rec and rec.mapID == mapID then Line(rec.pts, 1, 3) end
    pool:Done()
end

local function Placement(routeMap, shownMap)
    if routeMap == shownMap then return 0, 0, 1, 1, true end
    if not C_Map.GetMapRectOnMap then return nil end
    local ok, minX, maxX, minY, maxY = pcall(C_Map.GetMapRectOnMap, routeMap, shownMap)
    if not ok or not minX or maxX <= minX or maxY <= minY then return nil end
    return minX, minY, maxX - minX, maxY - minY, false
end
GP.Placement = Placement

function Pin:Draw()
    local pool = self.pool
    if not pool then return end
    local arrows = self.arrows
    pool:Begin()
    arrows:Begin()
    local db = GP.db
    local map = self:GetMap()
    local shownMap = map and map:GetMapID()
    if map and shownMap and map:IsShown() then
        local scale = self:GetEffectiveScale() / max(0.01, map:GetEffectiveScale())
        self:DrawTaboos(shownMap, self:GetWidth(), self:GetHeight(), scale)
        self:DrawTrails(shownMap, self:GetWidth(), self:GetHeight(), scale)
        self:DrawDraft()
    end
    if db and db.worldMap and shownMap and map:IsShown() then
        local w, h = self:GetWidth(), self:GetHeight()
        -- the canvas is zoomed; keep lines the same width on screen
        local scale = self:GetEffectiveScale() / max(0.01, map:GetEffectiveScale())
        local alpha = db.worldAlpha / 100
        local budget = { n = GP.MAX_DASHES }
        for _, route in ipairs(db.routes) do
            local p, n = route.points, GP:NodeCount(route)
            if GP:Showing(route) and not route.working and n >= 2 then
                local ox, oy, sx, sy, own = Placement(route.mapID, shownMap)
                if ox then
                    -- thinner on a bigger map, where the route is small
                    local width = (own and db.worldWidth or max(1, db.worldWidth * 0.5)) / scale
                    local color = GP:LineColor(route, "world")
                    local xs, ys = {}, {}
                    for i = 1, n do
                        xs[i], ys[i] = (ox + p[2 * i - 1] * sx) * w, -(oy + p[2 * i] * sy) * h
                    end
                    local walked = 0
                    for i = 1, n do
                        local j = i % n + 1
                        if not (n == 2 and i == 2) then
                            walked = walked + DrawLeg(pool, self, "TOPLEFT", xs[i], ys[i], xs[j], ys[j], color, alpha,
                                width, db.worldStyle, walked, nil, nil, budget)
                        end
                    end
                    if db.arrows then
                        local size = max(8 / scale, width * 3)
                        for _, a in ipairs(ArrowMarks(xs, ys, n, GP.ARROW_GAP.world / scale, db.arrowsReverse)) do
                            DrawArrow(arrows, self, "TOPLEFT", a[1], a[2], a[3], a[4], size, color, alpha, width)
                        end
                    end
                end
            end
        end
    end
    pool:Done()
    arrows:Done()
end

local Provider = CreateFromMixins and MapCanvasDataProviderMixin and CreateFromMixins(MapCanvasDataProviderMixin) or {}

function Provider:OnAdded(map)
    MapCanvasDataProviderMixin.OnAdded(self, map)
    self.pin = map:AcquirePin("GatherPathForeverPinTemplate")
end

function Provider:OnRemoved(map)
    map:RemoveAllPinsByTemplate("GatherPathForeverPinTemplate")
    self.pin = nil
    MapCanvasDataProviderMixin.OnRemoved(self, map)
end

function Provider:RemoveAllData()
    if self.pin and self.pin.pool then
        self.pin.pool:Begin()
        self.pin.pool:Done()
        self.pin.arrows:Begin()
        self.pin.arrows:Done()
        self.pin.taboo:Begin()
        self.pin.taboo:Done()
        self.pin.trail:Begin()
        self.pin.trail:Done()
    end
end

function Provider:RefreshAllData()
    if self.pin then self.pin:Draw() end
end

function Provider:OnMapChanged()
    self:RefreshAllData()
    if GP.drawing then GP:UpdateDrawBar() end
end

function GP:SetupWorldMap()
    if self.provider or not (WorldMapFrame and WorldMapFrame.AddDataProvider and MapCanvasDataProviderMixin) then return end
    self.provider = Provider
    WorldMapFrame:AddDataProvider(Provider)
end

function GP:DrawWorldMap()
    if self.provider and WorldMapFrame and WorldMapFrame:IsShown() then
        self.provider:RefreshAllData()
    end
end

---------------------------------------------------------------------------
-- Drawing a taboo area on the world map: left-click adds a corner,
-- right-click takes the last one back, Finish keeps it. The map still pans
-- and zooms; clicks only become corners on the zone being drawn in.
---------------------------------------------------------------------------
local function TabooClick(map, button, cx, cy)
    local d = GP.drawing
    if not d or not map or map:GetMapID() ~= d.mapID then return false end
    if button == "LeftButton" and cx and cy then
        d.pts[#d.pts + 1] = Round(max(0, min(1, cx)))
        d.pts[#d.pts + 1] = Round(max(0, min(1, cy)))
    elseif button == "RightButton" then
        if #d.pts == 0 then return false end   -- nothing to take back: zoom out as usual
        d.pts[#d.pts] = nil
        d.pts[#d.pts] = nil
    else
        return false
    end
    GP:UpdateDrawBar()
    GP:DrawWorldMap()
    return true
end
GP.TabooClick = TabooClick

function GP:StartTaboo(mapID)
    if not mapID then return false end
    if InCombatLockdown and InCombatLockdown() then
        Print("can't open the world map to draw while you're in combat.")
        return false
    end
    if not (WorldMapFrame and WorldMapFrame.AddCanvasClickHandler) then
        Print("can't draw on this world map.")
        return false
    end
    self:SetupWorldMap()
    if not (self.drawing and self.drawing.mapID == mapID) then
        self.drawing = { mapID = mapID, pts = {} }
    end
    if not self.clickHandler then
        self.clickHandler = TabooClick
        WorldMapFrame:AddCanvasClickHandler(TabooClick, 100)
    end
    if self.config then self.config:Hide() end
    if OpenWorldMap then
        pcall(OpenWorldMap, mapID)
    else
        if not WorldMapFrame:IsShown() and ShowUIPanel then pcall(ShowUIPanel, WorldMapFrame) end
        if WorldMapFrame.SetMapID then WorldMapFrame:SetMapID(mapID) end
    end
    self:UpdateDrawBar()
    self:DrawWorldMap()
    return true
end

local function EndDrawing(self)
    self.drawing = nil
    if self.clickHandler and WorldMapFrame and WorldMapFrame.RemoveCanvasClickHandler then
        WorldMapFrame:RemoveCanvasClickHandler(self.clickHandler, 100)
    end
    self.clickHandler = nil
    if self.drawBar then self.drawBar:Hide() end
    self:DrawWorldMap()
end

function GP:FinishTaboo()
    local d = self.drawing
    if not d then return false end
    if #d.pts < 6 then
        Print("a taboo area needs at least 3 corners. Left-click the map to add them.")
        return false
    end
    if not self:AddTaboo(d.mapID, d.pts) then return false end
    local mapID = d.mapID
    EndDrawing(self)
    local n = #self:RoutesOn(mapID)
    Print(("taboo area added in %s.%s"):format(self:MapName(mapID),
        n > 0 and " Your routes there are being worked out again to go round it." or ""))
    if self.TabooTabInWindow then self:TabooTabInWindow(mapID) end
    return true
end

function GP:CancelTaboo()
    local d = self.drawing
    if not d then return end
    EndDrawing(self)
    if self.TabooTabInWindow then self:TabooTabInWindow(d.mapID) end
end

-- The bar over the world map while drawing
function GP:UpdateDrawBar()
    local d = self.drawing
    local bar = self.drawBar
    if not d then
        if bar then bar:Hide() end
        return
    end
    if not bar then
        local parent = WorldMapFrame
        bar = CreateFrame("Frame", nil, parent)
        bar:SetSize(560, 64)
        bar:SetPoint("TOP", parent.ScrollContainer or parent, "TOP", 0, -8)
        bar:SetFrameStrata("DIALOG")
        bar:EnableMouse(true)
        T.Panel(bar, 0.92)
        bar.title = T.Text(bar, "", "GameFontNormal", T.C.gold)
        bar.title:SetPoint("TOPLEFT", 12, -10)
        bar.help = T.Text(bar, "", "GameFontHighlightSmall")
        bar.help:SetPoint("TOPLEFT", 12, -30)
        bar.help:SetWidth(400)
        bar.help:SetWordWrap(true)
        bar.finish = T.FlatButton(bar, "Finish", 110, 22)
        bar.finish:SetPoint("TOPRIGHT", -10, -8)
        bar.finish:SetScript("OnClick", function(b) if not b.disabled then GP:FinishTaboo() end end)
        T.Disabler(bar.finish, { bar.finish })
        bar.cancel = T.FlatButton(bar, "Cancel", 110, 22)
        bar.cancel:SetPoint("TOPRIGHT", -10, -34)
        bar.cancel:SetScript("OnClick", function() GP:CancelTaboo() end)
        self.drawBar = bar
    end
    local corners = floor(#d.pts / 2)
    bar.title:SetText(("Taboo area in %s  -  %d corner%s"):format(self:MapName(d.mapID), corners, corners == 1 and "" or "s"))
    local shown = WorldMapFrame.GetMapID and WorldMapFrame:GetMapID()
    if shown ~= d.mapID then
        bar.help:SetText(("Go back to %s on the map to draw there."):format(self:MapName(d.mapID)))
    else
        bar.help:SetText("Left-click the map for each corner, right-click to take the last one back. "
            .. "Scroll to zoom, drag to move the map.")
    end
    bar.finish:SetDisabled(corners < 3)
    bar:Show()
end

---------------------------------------------------------------------------
-- Minimap
---------------------------------------------------------------------------
-- The part of the segment a-b inside a circle of radius r round 0,0
local function ClipCircle(ax, ay, bx, by, r)
    local dx, dy = bx - ax, by - ay
    local a = dx * dx + dy * dy
    if a == 0 then return nil end
    local b = 2 * (ax * dx + ay * dy)
    local c = ax * ax + ay * ay - r * r
    local disc = b * b - 4 * a * c
    if disc <= 0 then return nil end
    local s = sqrt(disc)
    local t1, t2 = (-b - s) / (2 * a), (-b + s) / (2 * a)
    if t1 >= 1 or t2 <= 0 then return nil end
    t1, t2 = max(t1, 0), min(t2, 1)
    return ax + dx * t1, ay + dy * t1, ax + dx * t2, ay + dy * t2
end
GP.ClipCircle = ClipCircle

-- The part of the segment a-b inside the square -r..r
local function ClipSquare(ax, ay, bx, by, r)
    local dx, dy = bx - ax, by - ay
    local t1, t2 = 0, 1
    local function edge(p, q)
        if p == 0 then return q >= 0 end
        local t = q / p
        if p < 0 then
            if t > t2 then return false end
            if t > t1 then t1 = t end
        else
            if t < t1 then return false end
            if t < t2 then t2 = t end
        end
        return true
    end
    if edge(-dx, ax + r) and edge(dx, r - ax) and edge(-dy, ay + r) and edge(dy, r - ay) then
        return ax + dx * t1, ay + dy * t1, ax + dx * t2, ay + dy * t2
    end
    return nil
end
GP.ClipSquare = ClipSquare

local function MinimapIsRound()
    local shape = GetMinimapShape and GetMinimapShape()
    return shape == nil or shape == "ROUND"
end

function GP:SetupMinimap()
    if self.mm or not Minimap then return end
    local f = CreateFrame("Frame", nil, Minimap)
    f:SetAllPoints(Minimap)
    f:SetFrameLevel(Minimap:GetFrameLevel() + 1)
    f.pool = LinePool(f, "ARTWORK")
    f.ring = LinePool(f, "ARTWORK")
    f.arrows = LinePool(f, "ARTWORK")
    f.join = LinePool(f, "ARTWORK")
    f.speedWait = 0
    f.tomWait = 0
    f.wait = 0
    f:SetScript("OnUpdate", function(frame, elapsed)
        frame.wait = frame.wait - elapsed
        if frame.wait > 0 then return end
        frame.wait = 0.03
        self:DrawMinimap()
        self:DrawHud()
        frame.tomWait = frame.tomWait - 1
        if frame.tomWait <= 0 then
            frame.tomWait = 8   -- about 4 times a second
            self:AutoStart()
            self:UpdateWaypoint()
            self:CheckSoftTarget()
        end
        frame.speedWait = frame.speedWait - 1
        if frame.speedWait <= 0 then
            frame.speedWait = 60   -- about every 2 seconds
            if self:SampleSpeed() and self.config and self.config:IsShown() and self.RefreshConfig then
                self:RefreshConfig()
            end
        end
    end)
    self.mm = f
end

-- The range circle: db.rangeYards round you (the middle of the minimap), so
-- you can see how far Find Herbs and Find Minerals show nodes. It doesn't
-- turn or move, so it's only redrawn when the zoom or a setting changes.
local RING_SIDES = 64
function GP:DrawRange(force, radius, half)
    local f, db = self.mm, self.db
    local pool = f.ring
    if not (db and db.range and radius and radius > 0 and half > 0) then
        if f.ringKey then pool:Begin(); pool:Done(); f.ringKey = nil end
        return
    end
    local rc = db.rangeColor
    local key = ("%.1f:%.1f:%d:%d:%.3f:%.3f:%.3f:%s"):format(radius, half, db.rangeYards, db.rangeAlpha,
        rc[1], rc[2], rc[3], tostring(MinimapIsRound()))
    if not force and key == f.ringKey then return end
    f.ringKey = key
    local r = db.rangeYards * half / radius
    local clip = MinimapIsRound() and ClipCircle or ClipSquare
    local alpha = db.rangeAlpha / 100
    pool:Begin()
    for i = 1, RING_SIDES do
        local a1, a2 = (i - 1) / RING_SIDES * 2 * math.pi, i / RING_SIDES * 2 * math.pi
        local ax, ay, bx, by = clip(r * cos(a1), r * sin(a1), r * cos(a2), r * sin(a2), half - 1)
        if ax then
            local line = pool:Get()
            Paint(line, rc, alpha, 2)
            line:SetStartPoint("CENTER", f, ax, ay)
            line:SetEndPoint("CENTER", f, bx, by)
        end
    end
    pool:Done()
end

-- Map positions (flat x1, y1, x2, y2, ...; n of them) as pixels right and up
-- from you at `at` ({ x, y }), on a map w x h yards; turned by the facing
-- (cos c, sin s) when rotate. Used by the minimap and the HUD.
local function Project(p, n, at, w, h, pxPerYard, rotate, c, s)
    local sx, sy = {}, {}
    for i = 1, n do
        local dx = (p[2 * i - 1] - at[1]) * w * pxPerYard   -- east
        local dy = (p[2 * i] - at[2]) * h * pxPerYard       -- south
        if rotate then dx, dy = dx * c - dy * s, dx * s + dy * c end
        sx[i], sy[i] = dx, -dy
    end
    return sx, sy
end
GP.Project = Project

-- A loop's legs (sx, sy pixels from the middle, n stops), the part of each
-- inside the edge (clip: ClipCircle or ClipSquare, `inside` pixels), in a style
local function DrawLegs(pool, rel, sx, sy, n, clip, inside, color, alpha, width, style, budget)
    local walked = 0
    for i = 1, n do
        local j = i % n + 1
        if not (n == 2 and i == 2) then
            local dx, dy = sx[j] - sx[i], sy[j] - sy[i]
            local len = sqrt(dx * dx + dy * dy)
            local ax, ay, bx, by = clip(sx[i], sy[i], sx[j], sy[j], inside)
            if ax and len > 0 then
                local ca = sqrt((ax - sx[i]) ^ 2 + (ay - sy[i]) ^ 2)
                local cb = sqrt((bx - sx[i]) ^ 2 + (by - sy[i]) ^ 2)
                DrawLeg(pool, rel, "CENTER", sx[i], sy[i], sx[j], sy[j], color, alpha, width, style, walked, ca, cb, budget)
            end
            walked = walked + len
        end
    end
end

-- Redraws the minimap's lines if you've moved, turned or zoomed (or force)
function GP:DrawMinimap(force)
    local f = self.mm
    if not f then return end
    local pool = f.pool
    local db = self.db
    local radius = C_Minimap and C_Minimap.GetViewRadius and C_Minimap.GetViewRadius()
    local half = Minimap:GetWidth() / 2
    self:DrawRange(force, radius, half)
    if not (db and db.minimap) then
        if f.drew then
            pool:Begin(); pool:Done()
            f.arrows:Begin(); f.arrows:Done()
            f.join:Begin(); f.join:Done()
            f.drew = false; f.last = nil
        end
        return
    end
    if not radius or radius <= 0 or half <= 0 then return end
    local rotate = GetCVar and GetCVar("rotateMinimap") == "1"
    local facing = rotate and GetPlayerFacing and GetPlayerFacing() or 0
    if rotate and not facing then facing = 0 end

    -- your place on each map that has a route showing
    local mc = db.minimapColor
    local maps, key = {}, ("%.1f:%.3f:%.1f:%.1f:%d:%s:%.3f:%.3f:%.3f:%s:%s"):format(radius, facing, half, db.minimapWidth,
        db.minimapAlpha, tostring(db.minimapRouteColor), mc[1], mc[2], mc[3], tostring(db.arrows), tostring(db.arrowsReverse))
        .. ":" .. tostring(db.joinLine) .. ":" .. db.minimapStyle
    if db.routesMine then self:GatherKinds() end   -- (may bump gatherVersion)
    key = key .. ":" .. tostring(db.routesMine) .. ":" .. (self.gatherVersion or 0)
    for _, route in ipairs(db.routes) do
        if GP:Showing(route) and not route.working and maps[route.mapID] == nil then
            local x, y = PlayerPos(route.mapID)
            maps[route.mapID] = x and { x, y } or false
            if x then key = key .. (":%d:%.5f:%.5f"):format(route.mapID, x, y) end
        end
    end
    if not force and key == f.last then return end
    f.last = key

    local pxPerYard = half / radius
    local inside = half - 1
    local clip = MinimapIsRound() and ClipCircle or ClipSquare
    local c, s = cos(facing), sin(facing)
    local alpha = db.minimapAlpha / 100
    local round = MinimapIsRound()
    local size = max(7, db.minimapWidth * 3)
    local arrows = f.arrows
    local join   -- the nearest point of any route: { x, y, distance, color }
    local budget = { n = self.MAX_DASHES }
    pool:Begin()
    arrows:Begin()
    for _, route in ipairs(db.routes) do
        local at = maps[route.mapID]
        local n = self:NodeCount(route)
        if at and GP:Showing(route) and not route.working and n >= 2 then
            local w, h = Yards(route.mapID)
            local p = route.points
            local color = self:LineColor(route, "minimap")
            -- every stop, in pixels from the minimap's middle (right and up)
            local sx, sy = Project(p, n, at, w, h, pxPerYard, rotate, c, s)
            DrawLegs(pool, f, sx, sy, n, clip, inside, color, alpha, db.minimapWidth, db.minimapStyle, budget)
            if db.joinLine then
                local x, y, d = NearestOnLoop(sx, sy, n, 0, 0)
                if x and (not join or d < join[3]) then join = { x, y, d, color } end
            end
            if db.arrows then
                -- only arrows wholly on the minimap
                local room = inside - size
                for _, a in ipairs(ArrowMarks(sx, sy, n, self.ARROW_GAP.minimap, db.arrowsReverse)) do
                    local x, y = a[1], a[2]
                    if (round and x * x + y * y <= room * room) or (not round and math.abs(x) <= room and math.abs(y) <= room) then
                        DrawArrow(arrows, f, "CENTER", x, y, a[3], a[4], size, color, alpha, db.minimapWidth)
                    end
                end
            end
        end
    end
    pool:Done()
    arrows:Done()
    f.join:Begin()
    -- off the route: dashes from you toward it, up to the minimap's edge
    if join and join[3] > self.JOIN_MIN * pxPerYard then
        local reach = inside
        if not round then
            -- to the square's edge in that direction
            local ax, ay = math.abs(join[1]) / join[3], math.abs(join[2]) / join[3]
            reach = inside / max(ax, ay, 0.001)
        end
        DrawJoin(f.join, f, join[1], join[2], reach, join[4], alpha, max(1, db.minimapWidth - 1))
    end
    f.join:Done()
    f.drew = true
end

---------------------------------------------------------------------------
-- HUD (since 1.14.0): a see-through round radar in the middle of the screen
-- with the routes round you, their arrows, the line to the route and
-- GatherMate2's nodes, so you can follow a route without watching the
-- minimap. Our own frame on UIParent, never takes the mouse. Up is the way
-- you face (db.hudRotate), else north. Hidden on a flight, and in combat if
-- db.hudCombat is off. A key binding (Bindings.xml) turns it on and off.
---------------------------------------------------------------------------
GP.HUD_KIND_COLORS = {
    ["Herb Gathering"] = { 0.35, 0.95, 0.35 },
    ["Mining"] = { 1.00, 0.62, 0.25 },
    ["Fishing"] = { 0.35, 0.70, 1.00 },
    ["Treasure"] = { 1.00, 0.85, 0.20 },
}
GP.HUD_DOT = 6           -- node dot size (pixels)
GP.HUD_RING = 0.25       -- the edge ring's opacity (times the HUD's)
GP.HUD_PICKED_SIDES = 8  -- a picked node's empty ring, in lines
GP.HUD_UP_WIDTH = 1.25   -- the white ring round a node seen up
GP.nodeVersion = 0       -- bumped when GatherMate2 adds or deletes a node, or the skip list changes
GP.PICK_YARDS = 15       -- GatherMate2 adding a node this close to you means you just gathered it
GP.PICK_MAX = 200        -- picked nodes remembered at most
GP.pickedVersion = 0     -- bumped when a node is marked or a mark runs out

local function Now()
    if time then return time() end
    return GetTime()
end

-- Nobody can see whether a herb or vein is really up: the game draws the
-- minimap's tracking blips itself and doesn't tell addons where they are
-- (UnitClosestGameObjectPosition's answers are secret, and herbs and ore
-- aren't vignettes). What we do know is when you gather one: GatherMate2
-- adds (or moves) the node where you're standing. Mark it as picked for
-- db.hudRespawn minutes, the time it might take to come back.
function GP:MarkPicked(mapID, kind, x, y, name)
    local db = self.db
    if not (db and type(mapID) == "number" and type(kind) == "string") then return end
    local px, py = PlayerPos(mapID)
    if not px then return end
    local w, h = Yards(mapID)
    local dx, dy = (px - x) * w, (py - y) * h
    if dx * dx + dy * dy > self.PICK_YARDS * self.PICK_YARDS then return end
    self:AddPicked(mapID, kind, x, y)
    self:SharePick(mapID, kind, x, y)
    self:CountGather(mapID, kind, x, y, name)
    return true
end

-- Marks a node as picked (by you or someone in your party or guild)
function GP:AddPicked(mapID, kind, x, y)
    local db = self.db
    local w, h = Yards(mapID)
    self:ClearUp(mapID, x, y, w, h)
    local list = db.picked
    -- picking the same node again restarts its time
    for i = #list, 1, -1 do
        local p = list[i]
        if p[1] == mapID and ((p[2] - x) * w) ^ 2 + ((p[3] - y) * h) ^ 2 <= self.PICK_YARDS * self.PICK_YARDS then
            table.remove(list, i)
        end
    end
    list[#list + 1] = { mapID, x, y, kind, Now() }
    while #list > self.PICK_MAX do table.remove(list, 1) end
    self.pickedVersion = self.pickedVersion + 1
end

-- Drops the marks whose time is up
function GP:ExpirePicked()
    local list, cutoff = self.db.picked, Now() - self.db.hudRespawn * 60
    local gone = false
    for i = #list, 1, -1 do
        if list[i][5] <= cutoff then table.remove(list, i); gone = true end
    end
    local up, upCut = self.up, Now() - self.UP_KEEP
    for i = #up, 1, -1 do
        if up[i][4] <= upCut then table.remove(up, i); gone = true end
    end
    if gone then self.pickedVersion = self.pickedVersion + 1 end
end

---------------------------------------------------------------------------
-- Nodes seen up (since 1.17.0): the game's soft targeting (the interact
-- key's) picks the herb or vein in front of you, up to SOFT_RANGE yards,
-- as the "softinteract" unit. Its name, matched to the nearest GatherMate2
-- node of that name, tells us that node is up right now. Marked for
-- UP_KEEP seconds, or until it's picked.
---------------------------------------------------------------------------
GP.UP_KEEP = 300
GP.SOFT_RANGE = 30   -- yards we set the soft target's reach to
GP.SOFT_MATCH = 45   -- yards from you a node may be to match it
GP.up = {}           -- { { mapID, x, y, time }, ... }
GP.SOFT_CVARS = { SoftTargetInteract = "3", SoftTargetInteractRange = tostring(GP.SOFT_RANGE), SoftTargetInteractArc = "2" }

local function Readable(v)
    return v ~= nil and not (issecretvalue and issecretvalue(v))
end

function GP:ClearUp(mapID, x, y, w, h)
    local up, r2 = self.up, self.PICK_YARDS * self.PICK_YARDS
    for i = #up, 1, -1 do
        local u = up[i]
        if u[1] == mapID and ((u[2] - x) * w) ^ 2 + ((u[3] - y) * h) ^ 2 <= r2 then table.remove(up, i) end
    end
end

function GP:IsUp(mapID, x, y, w, h)
    local r2 = self.PICK_YARDS * self.PICK_YARDS
    for _, u in ipairs(self.up) do
        if u[1] == mapID and ((u[2] - x) * w) ^ 2 + ((u[3] - y) * h) ^ 2 <= r2 then return true end
    end
    return false
end

-- What the soft target is now: a node of one of your routes? Then it's up.
function GP:CheckSoftTarget()
    local db = self.db
    if not (db and db.hud and db.hudNodes and UnitExists and UnitName) then return end
    local ok, exists = pcall(UnitExists, "softinteract")
    if not (ok and Readable(exists) and exists) then return end
    if UnitIsGameObject then
        local ok2, obj = pcall(UnitIsGameObject, "softinteract")
        if ok2 and Readable(obj) and not obj then return end
    end
    local ok3, name = pcall(UnitName, "softinteract")
    if not (ok3 and Readable(name) and type(name) == "string" and name ~= "") then return end
    local best, bestD, bestMap
    for _, route in ipairs(db.routes) do
        if GP:Showing(route) and not route.working then
            local px, py = PlayerPos(route.mapID)
            if px then
                local w, h = Yards(route.mapID)
                for kind, names in pairs(route.kinds) do
                    if names[name] then
                        self:EachNode(route.mapID, kind, function(x, y, n)
                            if n == name then
                                local d = ((x - px) * w) ^ 2 + ((y - py) * h) ^ 2
                                if d <= self.SOFT_MATCH * self.SOFT_MATCH and (not bestD or d < bestD) then
                                    best, bestD, bestMap = { x, y }, d, route.mapID
                                end
                            end
                        end)
                    end
                end
            end
        end
    end
    if not best then return end
    local w, h = Yards(bestMap)
    self:ClearUp(bestMap, best[1], best[2], w, h)
    -- it's up, so it grew back: no longer picked
    local list, r2 = db.picked, self.PICK_YARDS * self.PICK_YARDS
    for i = #list, 1, -1 do
        local p = list[i]
        if p[1] == bestMap and ((p[2] - best[1]) * w) ^ 2 + ((p[3] - best[2]) * h) ^ 2 <= r2 then table.remove(list, i) end
    end
    table.insert(self.up, { bestMap, best[1], best[2], Now() })
    while #self.up > self.PICK_MAX do table.remove(self.up, 1) end
    self.pickedVersion = self.pickedVersion + 1
    return true
end

-- Spot nodes near me: sets the soft targeting CVars (keeping what they were,
-- to put back when it's turned off)
function GP:ApplySoftTargeting()
    local db = self.db
    if not (GetCVar and SetCVar) then return end
    if db.hudSoft then
        if not db.softWas then
            local was = {}
            for k in pairs(self.SOFT_CVARS) do was[k] = GetCVar(k) end
            db.softWas = was
        end
        for k, v in pairs(self.SOFT_CVARS) do pcall(SetCVar, k, v) end
    elseif db.softWas then
        for k, v in pairs(db.softWas) do
            if type(v) == "string" then pcall(SetCVar, k, v) end
        end
        db.softWas = nil
    end
end

---------------------------------------------------------------------------
-- Shared picks (since 1.17.0): when you pick a node, party (or raid) and
-- guild members with GatherPath hear about it, and theirs reach you.
-- Message: "P1:mapID:x:y:kind#" (x, y 0-1 to 4 places, kind = its place in GP.KINDS).
---------------------------------------------------------------------------
GP.SHARE_PREFIX = "GPForever"

function GP:SharePick(mapID, kind, x, y)
    local db = self.db
    if not (db.hudShare and C_ChatInfo and C_ChatInfo.SendAddonMessage) then return end
    local k
    for i, v in ipairs(self.KINDS) do if v == kind then k = i end end
    if not k then return end
    local msg = ("P1:%d:%.4f:%.4f:%d"):format(mapID, x, y, k)
    if IsInGroup and IsInGroup() then
        local chan = (IsInRaid and IsInRaid()) and "RAID" or "PARTY"
        pcall(C_ChatInfo.SendAddonMessage, self.SHARE_PREFIX, msg, chan)
    end
    if IsInGuild and IsInGuild() then
        pcall(C_ChatInfo.SendAddonMessage, self.SHARE_PREFIX, msg, "GUILD")
    end
    return msg
end

function GP:OnShareMessage(prefix, text, channel, sender)
    local db = self.db
    if not db or prefix ~= self.SHARE_PREFIX then return end
    if not (Readable(text) and Readable(sender) and type(text) == "string" and type(sender) == "string") then return end
    local me = UnitName and UnitName("player")
    local short = sender:match("^([^%-]+)") or sender
    if me and (sender == me or short == me) then return end
    -- a piece of a shared route (Share.lua)
    if text:sub(1, 3) == "R1:" then return self.OnRoutePiece and self:OnRoutePiece(text, sender, channel) end
    if not db.hudShare then return end
    local mapID, x, y, k = text:match("^P1:(%d+):([%d%.]+):([%d%.]+):(%d+)$")
    mapID, x, y, k = tonumber(mapID), tonumber(x), tonumber(y), tonumber(k)
    if not (mapID and x and y and k) or x < 0 or x > 1 or y < 0 or y > 1 or not self.KINDS[k] then return end
    self:AddPicked(mapID, self.KINDS[k], x, y)
    return true
end

-- Whether a node at x, y on this map was gathered lately
function GP:IsPicked(mapID, x, y, w, h)
    local r2 = self.PICK_YARDS * self.PICK_YARDS
    for _, p in ipairs(self.db.picked) do
        if p[1] == mapID and ((p[2] - x) * w) ^ 2 + ((p[3] - y) * h) ^ 2 <= r2 then return true end
    end
    return false
end

-- The nodes a route is made from, by kind: { x, y, kind } map positions.
-- Cached on the route until its points, GatherMate2's nodes or the skip list change.
function GP:HudNodes(route)
    local key = tostring(route.points) .. ":" .. #route.points .. ":" .. tostring(route.kinds) .. ":" .. self.nodeVersion
    local cache = self.hudCache or setmetatable({}, { __mode = "k" })
    self.hudCache = cache
    local c = cache[route]
    if c and c.key == key then return c.list end
    local list, skip = {}, self.db.skip
    local w, h = Yards(route.mapID)
    local r2 = self.PICK_YARDS * self.PICK_YARDS
    for kind, names in pairs(route.kinds) do
        local seen = {}
        self:EachNode(route.mapID, kind, function(x, y, name)
            if names[name] and not skip[name] then
                -- the same herb or vein saved more than once in one place: one dot
                local same = seen[name]
                if not same then same = {}; seen[name] = same end
                for _, o in ipairs(same) do
                    if ((o[1] - x) * w) ^ 2 + ((o[2] - y) * h) ^ 2 <= r2 then return end
                end
                same[#same + 1] = { x, y }
                list[#list + 1] = { x, y, kind }
            end
        end)
    end
    cache[route] = { key = key, list = list }
    return list
end

function GP:SetupHud()
    if self.hud then return self.hud end
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetFrameStrata("BACKGROUND")
    if f.EnableMouse then f:EnableMouse(false) end
    f.ring = LinePool(f, "BACKGROUND")
    f.dots = LinePool(f, "BORDER")
    f.pool = LinePool(f, "ARTWORK")
    f.arrows = LinePool(f, "ARTWORK")
    f.join = LinePool(f, "ARTWORK")
    f.me = LinePool(f, "OVERLAY")
    f.bags = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")   -- "2 free bag slots", in red, when low
    f.bags:SetPoint("TOP", f, "BOTTOM", 0, -4)
    f.bags:SetTextColor(1, 0.31, 0.31)
    f.bags:Hide()
    f:Hide()
    self.hud = f
    return f
end

local function HudClear(f)
    for _, k in ipairs({ "ring", "dots", "pool", "arrows", "join", "me" }) do f[k]:Begin(); f[k]:Done() end
    f.last = nil
    f:Hide()
end

-- Why the HUD isn't showing now (nil = it can show)
-- Without a route (since 1.18.0): a stand-in "route" with no line, whose
-- nodes are every herb and ore node GatherMate2 knows in the zone
GP.HUD_FREE_KINDS = { "Herb Gathering", "Mining" }
local EVERY_NAME = setmetatable({}, { __index = function() return true end })

-- Only my professions (since 1.21.0, db.hudMine): the gathering kinds this
-- character knows, from its profession skill lines (GetProfessions +
-- GetProfessionInfo's 7th return), else the Find Herbs / Find Minerals spells.
-- Kept until SKILL_LINES_CHANGED or SPELLS_CHANGED clears GP.gatherKinds.
GP.GATHER_SKILL_LINES = { [182] = "Herb Gathering", [186] = "Mining" }
GP.GATHER_SPELLS = { [2383] = "Herb Gathering", [2580] = "Mining" }   -- Find Herbs, Find Minerals
local function Known(id)
    local f = C_SpellBook and C_SpellBook.IsSpellKnown or IsSpellKnown
    if not f then return false end
    local ok, known = pcall(function(i) return f(i) == true end, id)
    return ok and known
end
GP.GATHER_RETRY = 10   -- seconds: nothing known yet (professions not loaded at login?) is asked again
function GP:GatherKinds()
    local now = Now()
    if self.gatherKinds and (next(self.gatherKinds) or now - (self.gatherKindsAt or 0) < self.GATHER_RETRY) then
        return self.gatherKinds
    end
    local kinds = {}
    if GetProfessions and GetProfessionInfo then
        local ok, p1, p2 = pcall(GetProfessions)
        if ok then
            for _, index in ipairs({ p1 or false, p2 or false }) do
                if index then
                    local ok2, line = pcall(function(i) return (select(7, GetProfessionInfo(i))) end, index)
                    local kind = ok2 and type(line) == "number" and self.GATHER_SKILL_LINES[line]
                    if kind then kinds[kind] = true end
                end
            end
        end
    end
    for id, kind in pairs(self.GATHER_SPELLS) do
        if not kinds[kind] and Known(id) then kinds[kind] = true end
    end
    self.gatherKinds, self.gatherKindsAt = kinds, now
    -- a different answer (learned a profession, or they loaded after login):
    -- the minimap and HUD keys carry gatherVersion, so they draw again
    local sig = (kinds["Herb Gathering"] and "H" or "") .. (kinds.Mining and "M" or "")
    if sig ~= self.gatherSig then
        self.gatherSig = sig
        self.gatherVersion = (self.gatherVersion or 0) + 1
    end
    return kinds
end

-- The kinds the HUD shows without a route: both, unless Only my professions
-- is on and you know just one of them
function GP:FreeKinds()
    local list = {}
    local mine = self.db.hudMine and self:GatherKinds() or {}
    local any = false
    for _, k in ipairs(self.HUD_FREE_KINDS) do if mine[k] then any = true end end
    for _, k in ipairs(self.HUD_FREE_KINDS) do
        if not any or mine[k] then list[#list + 1] = k end
    end
    return list
end

-- Only my professions for routes (since 1.25.0, db.routesMine, Routes tab):
-- route.shown is account-wide, so a herb route would show on a mining alt
-- too. A route is for this character unless every kind it has nodes of is
-- Herbalism or Mining and the character knows neither of those. A route with
-- fishing or treasure, or one with both herbs and ore and either profession
-- known, stays. Knowing no gathering profession (or not being able to tell)
-- shows everything, as the HUD does. route.shown is never changed.
GP.PROFESSION_KINDS = { ["Herb Gathering"] = true, Mining = true }
function GP:ForMe(route)
    if route.free or not (self.db and self.db.routesMine) then return true end
    local known = self:GatherKinds()
    if not (known["Herb Gathering"] or known.Mining) then return true end
    local any = false
    for kind, names in pairs(route.kinds or {}) do
        if next(names) then
            if not self.PROFESSION_KINDS[kind] or known[kind] then return true end
            any = true
        end
    end
    return not any
end
-- Drawn and followed: switched on, and for this character
function GP:Showing(route)
    return route.shown and self:ForMe(route) or false
end

function GP:FreeRoute(mapID)
    self.freeRoutes = self.freeRoutes or {}
    local list = self:FreeKinds()
    local sig = table.concat(list, ",")
    local r = self.freeRoutes[mapID]
    if not r or r.sig ~= sig then
        local kinds = {}
        for _, k in ipairs(list) do kinds[k] = EVERY_NAME end
        r = { mapID = mapID, kinds = kinds, points = {}, shown = true, free = true, color = { 1, 1, 1 }, sig = sig }
        self.freeRoutes[mapID] = r
    end
    return r
end

function GP:HudHidden()
    if not self.db.hud then return "off" end
    if not self.db.hudCombat and InCombatLockdown and InCombatLockdown() then return "combat" end
    if UnitOnTaxi and UnitOnTaxi("player") then return "taxi" end
end

-- Redraws the HUD if you've moved or turned (or force). Called from the
-- minimap frame's OnUpdate (about 30 times a second) and from Changed.
function GP:DrawHud(force)
    local db = self.db
    if not db then return end
    if not db.hud and not self.hud then return end
    local f = self:SetupHud()
    if self:HudHidden() then
        if f.last or f:IsShown() then HudClear(f) end
        return
    end
    local size, half = db.hudSize, db.hudSize / 2
    self:ExpirePicked()
    -- the way you face (nil indoors in some places: north); north up still turns your arrow
    local facing = GetPlayerFacing and GetPlayerFacing() or 0

    local mc = db.minimapColor
    local maps, any = {}, false
    local key = ("%d:%d:%d:%d:%s:%s:%.3f:%.1f:%d:%s:%.3f:%.3f:%.3f:%s:%s:%s:%d:%s:%s:%d"):format(size, db.hudYards,
        db.hudAlpha, db.hudY, tostring(db.hudRotate), tostring(db.hudNodes), facing, db.minimapWidth, db.minimapAlpha,
        tostring(db.minimapRouteColor), mc[1], mc[2], mc[3], tostring(db.arrows), tostring(db.arrowsReverse),
        tostring(db.joinLine), self.nodeVersion, tostring(db.hudPicked), tostring(db.hudPickedHide),
        self.pickedVersion) .. ":" .. db.minimapStyle .. ":" .. tostring(self.bagsLow)
    if db.routesMine or db.hudMine then self:GatherKinds() end   -- (may bump gatherVersion)
    key = key .. ":" .. tostring(db.routesMine) .. ":" .. (self.gatherVersion or 0)
    local routes = db.routes
    for _, route in ipairs(routes) do
        if GP:Showing(route) and not route.working and maps[route.mapID] == nil then
            local x, y = PlayerPos(route.mapID)
            maps[route.mapID] = x and { x, y } or false
            if x then key = key .. (":%d:%.5f:%.5f"):format(route.mapID, x, y); any = true end
        end
    end
    -- no route showing here: every herb and ore node in the zone, if that's on
    if not any and db.hudFree and db.hudNodes then
        local here = self:PlayerMap()
        local x, y
        if here then x, y = PlayerPos(here) end
        if x then
            routes = { self:FreeRoute(here) }
            maps = { [here] = { x, y } }
            key = key .. (":free:%d:%.5f:%.5f:%s"):format(here, x, y, routes[1].sig)
            any = true
        end
    end
    if not any then
        if f.last or f:IsShown() then HudClear(f) end
        return
    end
    if not force and key == f.last and f:IsShown() then return end
    f.last = key

    f:ClearAllPoints()
    f:SetPoint("CENTER", UIParent, "CENTER", 0, db.hudY)
    f:SetSize(size, size)
    f:SetAlpha(db.hudAlpha / 100)
    f:Show()

    local pxPerYard = half / db.hudYards
    local inside = half - 1
    local rotate = db.hudRotate
    local c, s = cos(facing), sin(facing)
    local width = db.minimapWidth
    local alpha = db.minimapAlpha / 100
    local asize = max(8, width * 3)

    -- the edge, faint
    f.ring:Begin()
    for i = 1, RING_SIDES do
        local a1, a2 = (i - 1) / RING_SIDES * 2 * math.pi, i / RING_SIDES * 2 * math.pi
        local line = f.ring:Get()
        Paint(line, { 1, 1, 1 }, self.HUD_RING, 1)
        line:SetStartPoint("CENTER", f, inside * cos(a1), inside * sin(a1))
        line:SetEndPoint("CENTER", f, inside * cos(a2), inside * sin(a2))
    end
    f.ring:Done()

    local join
    local budget = { n = self.MAX_DASHES }
    f.dots:Begin(); f.pool:Begin(); f.arrows:Begin()
    local dot = self.HUD_DOT
    for _, route in ipairs(routes) do
        local at = maps[route.mapID]
        local n = self:NodeCount(route)
        if at and GP:Showing(route) and not route.working and (n >= 2 or route.free) then
            local w, h = Yards(route.mapID)
            local color = self:LineColor(route, "minimap")
            if db.hudNodes then
                local r2 = (inside - dot) ^ 2
                local marks = db.hudPicked and #db.picked > 0   -- (the up rings show whatever this is)
                for _, node in ipairs(self:HudNodes(route)) do
                    local dx = (node[1] - at[1]) * w * pxPerYard
                    local dy = (node[2] - at[2]) * h * pxPerYard
                    local picked = marks and self:IsPicked(route.mapID, node[1], node[2], w, h)
                    if dx * dx + dy * dy <= r2 and not (picked and db.hudPickedHide) then
                        if rotate then dx, dy = dx * c - dy * s, dx * s + dy * c end
                        local color = self.HUD_KIND_COLORS[node[3]] or { 1, 1, 1 }
                        if picked then
                            -- an empty ring: picked, not back yet
                            local rr = dot / 2 + 1
                            for i = 1, self.HUD_PICKED_SIDES do
                                local a1 = (i - 1) / self.HUD_PICKED_SIDES * 2 * math.pi
                                local a2 = i / self.HUD_PICKED_SIDES * 2 * math.pi
                                local line = f.dots:Get()
                                Paint(line, color, 0.8, 1.5)
                                line:SetStartPoint("CENTER", f, dx + rr * cos(a1), -dy + rr * sin(a1))
                                line:SetEndPoint("CENTER", f, dx + rr * cos(a2), -dy + rr * sin(a2))
                            end
                        else
                            if #self.up > 0 and self:IsUp(route.mapID, node[1], node[2], w, h) then
                                -- seen up: a white ring round its dot
                                local rr = dot / 2 + 2.5
                                for i = 1, self.HUD_PICKED_SIDES do
                                    local a1 = (i - 1) / self.HUD_PICKED_SIDES * 2 * math.pi
                                    local a2 = i / self.HUD_PICKED_SIDES * 2 * math.pi
                                    local line = f.dots:Get()
                                    Paint(line, { 1, 1, 1 }, 0.9, self.HUD_UP_WIDTH)
                                    line:SetStartPoint("CENTER", f, dx + rr * cos(a1), -dy + rr * sin(a1))
                                    line:SetEndPoint("CENTER", f, dx + rr * cos(a2), -dy + rr * sin(a2))
                                end
                            end
                            local line = f.dots:Get()
                            Paint(line, color, 1, dot)
                            line:SetStartPoint("CENTER", f, dx - dot / 2, -dy)
                            line:SetEndPoint("CENTER", f, dx + dot / 2, -dy)
                        end
                    end
                end
            end
            local sx, sy = Project(route.points, n, at, w, h, pxPerYard, rotate, c, s)
            if route.free then n = 0 end   -- no line, no arrows
            DrawLegs(f.pool, f, sx, sy, n, ClipCircle, inside, color, alpha, width, db.minimapStyle, budget)
            if db.joinLine and n >= 2 then
                local x, y, d = NearestOnLoop(sx, sy, n, 0, 0)
                if x and (not join or d < join[3]) then join = { x, y, d, color } end
            end
            if db.arrows and n >= 2 then
                local room = inside - asize
                for _, a in ipairs(ArrowMarks(sx, sy, n, self.ARROW_GAP.hud, db.arrowsReverse)) do
                    if a[1] * a[1] + a[2] * a[2] <= room * room then
                        DrawArrow(f.arrows, f, "CENTER", a[1], a[2], a[3], a[4], asize, color, alpha, width)
                    end
                end
            end
        end
    end
    f.dots:Done(); f.pool:Done(); f.arrows:Done()

    f.join:Begin()
    if join and join[3] > self.JOIN_MIN * pxPerYard then
        DrawJoin(f.join, f, join[1], join[2], inside, join[4], alpha, max(1, width - 1))
    end
    f.join:Done()

    -- bags nearly full: how many slots are left, under the HUD
    local low = self.bagsLow
    if low then f.bags:SetText(low == 0 and "Bags full" or ("%d free bag slot%s"):format(low, low == 1 and "" or "s")) end
    f.bags:SetShown(low ~= nil)

    -- you: an arrow in the middle, the way you face (straight up when it turns with you)
    f.me:Begin()
    local fx, fy = 0, 1
    if not rotate then fx, fy = -sin(facing), cos(facing) end
    DrawArrow(f.me, f, "CENTER", 0, 0, fx, fy, 12, { 1, 1, 1 }, 1, 2)
    f.me:Done()
end

-- on: true/false to set it, nil to switch it the other way
function GP:ToggleHud(fromKey, on)
    if on == nil then on = not self.db.hud end
    self.db.hud = on and true or false
    if fromKey then
        Print(self.db.hud and "HUD on." or "HUD off.")
    else
        Print(self.db.hud and "HUD on. Set its size, zoom and opacity on the HUD tab (/gpf)."
            or "HUD off.")
    end
    self:Changed()
end

-- The key binding (Bindings.xml): Key Bindings > AddOns > GatherPath Forever
BINDING_HEADER_GATHERPATHFOREVER = "GatherPath Forever"
BINDING_NAME_GATHERPATHFOREVER_HUD = "Show or hide the HUD"
function GatherPathForever_ToggleHud()
    if GP.db then GP:ToggleHud(true) end
end
BINDING_NAME_GATHERPATHFOREVER_TRACKING = "Switch Find Herbs / Find Minerals"
function GatherPathForever_SwitchTracking()
    if GP.db then GP:SwitchTracking() end
end
BINDING_NAME_GATHERPATHFOREVER_TRAIL = "Start or stop recording a trail"
function GatherPathForever_ToggleTrail()
    if GP.db then GP:ToggleTrail() end
end

---------------------------------------------------------------------------
-- Minimap test (/gpf scantest, since 1.16.1): can we read the minimap's
-- tracking dots? WoW: Forever's minimap can be asked what's under a point
-- without the mouse (Minimap:UpdateMouseoverAtPoint, screen pixels) and
-- C_TooltipInfo.GetMinimapMouseover gives the names its tooltip would show.
-- One sweep of a grid over the minimap, then a report in chat, so we know
-- whether live nodes on the HUD can work on today's client.
---------------------------------------------------------------------------
GP.SCAN_STEP = 4   -- pixels between the points read

-- A tooltip line's names: one per line, without icons, colors or spaces round them
function GP.TooltipNames(text)
    local names = {}
    if type(text) ~= "string" or (issecretvalue and issecretvalue(text)) then return names end
    for line in text:gmatch("[^\n]+") do
        line = line:gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        line = line:match("^%s*(.-)%s*$")
        if line ~= "" then names[#names + 1] = line end
    end
    return names
end

function GP:ScanTest()
    local probe = Minimap and Minimap.UpdateMouseoverAtPoint
    local read = C_TooltipInfo and C_TooltipInfo.GetMinimapMouseover
    if type(probe) ~= "function" or type(read) ~= "function" then
        Print("minimap test: this client has no way for addons to read the minimap. Live nodes can't work.")
        return "noapi"
    end
    if InCombatLockdown and InCombatLockdown() then
        Print("minimap test: try again out of combat.")
        return "combat"
    end
    if not Minimap:IsVisible() then
        Print("minimap test: show your minimap first.")
        return "hidden"
    end
    if Minimap:IsMouseOver() then
        Print("minimap test: move the mouse off the minimap, then try again.")
        return "mouse"
    end
    local cx, cy = Minimap:GetCenter()
    if not cx then return "hidden" end
    local scale = Minimap:GetEffectiveScale()
    local half = Minimap:GetWidth() / 2 - 2
    local radius = C_Minimap and C_Minimap.GetViewRadius and C_Minimap.GetViewRadius()
    local soft = type(Minimap.SetUsingSoftCursor) == "function"
    if soft then pcall(Minimap.SetUsingSoftCursor, Minimap, true) end
    local points, answered, secret, failed = 0, 0, 0, 0
    local found, order = {}, {}
    local start = debugprofilestop and debugprofilestop() or 0
    local step = self.SCAN_STEP
    for oy = -half, half, step do
        for ox = -half, half, step do
            if ox * ox + oy * oy <= half * half then
                points = points + 1
                if pcall(probe, Minimap, (cx + ox) * scale, (cy + oy) * scale) then
                    local ok, data = pcall(read)
                    if not ok then
                        failed = failed + 1
                    elseif data and issecretvalue and issecretvalue(data) then
                        secret = secret + 1
                    elseif type(data) == "table" and type(data.lines) == "table" and #data.lines > 0 then
                        answered = answered + 1
                        for _, l in ipairs(data.lines) do
                            for _, name in ipairs(GP.TooltipNames(l.leftText)) do
                                local f = found[name]
                                if not f then f = { n = 0, x = 0, y = 0 }; found[name] = f; order[#order + 1] = name end
                                f.n, f.x, f.y = f.n + 1, f.x + ox, f.y + oy
                            end
                            if l.leftText and issecretvalue and issecretvalue(l.leftText) then secret = secret + 1 end
                        end
                    end
                else
                    failed = failed + 1
                end
            end
        end
    end
    pcall(probe, Minimap, -10000, -10000)
    if soft then pcall(Minimap.SetUsingSoftCursor, Minimap, false) end
    local ms = (debugprofilestop and debugprofilestop() or 0) - start

    -- the names GatherMate2 knows in your zone
    local known = {}
    local mapID = C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if mapID and self:HasGatherMate() then
        for _, kind in ipairs(self.KINDS) do
            self:EachNode(mapID, kind, function(_, _, name) known[name] = true end)
        end
    end
    Print(("minimap test: read %d points in %d ms; %d answered, %d hidden from addons, %d errors.")
        :format(points, ms, answered, secret, failed))
    if #order == 0 then
        Print("nothing found. If Find Herbs or Find Minerals is on and there are dots on your minimap, the game "
            .. "isn't letting addons read it right now, so live nodes can't work yet.")
        return "nothing"
    end
    local parts, nodes = {}, 0
    for _, name in ipairs(order) do
        local f = found[name]
        local text = name
        if radius and half > 0 then
            local px = sqrt((f.x / f.n) ^ 2 + (f.y / f.n) ^ 2)
            text = ("%s (%d yd)"):format(name, floor(px * radius / (half + 2) + 0.5))
        end
        if known[name] then text = "|cff60ff60" .. text .. "|r"; nodes = nodes + 1 end
        parts[#parts + 1] = text
    end
    Print("on your minimap: " .. table.concat(parts, ", "))
    if nodes > 0 then
        Print("it works: green names are nodes GatherMate2 knows here, so live nodes on the HUD can work.")
        return "works"
    end
    Print("the minimap answers, but none of those are herb or ore nodes GatherMate2 knows here. "
        .. "Turn on Find Herbs or Find Minerals near some nodes and try again.")
    return "answers"
end

---------------------------------------------------------------------------
-- Following a route (guidance): the stop you're riding to on the route
-- showing in your zone, the nearest one to start with, then each next stop
-- the way the arrows go, moving on once you're within db.arriveYards yards
-- (20 until 1.24.0). Runs whenever a route is showing, so laps are timed and
-- picked stops passed over with or without TomTom.
-- TomTom waypoint (optional): TomTom's arrow points at that stop. Only
-- TomTom's public AddWaypoint / RemoveWaypoint are used, in pcall.
---------------------------------------------------------------------------
GP.TOMTOM_LOST = 250     -- yards: further than this from it, and a stop half as far away, starts again there
GP.LAP_MIN_SECS = 30     -- a lap quicker than this isn't a lap (rode past stop 1 twice)

function GP:ArriveYards()
    local v = self.db and self.db.arriveYards
    return type(v) == "number" and v or self.DEFAULTS.arriveYards
end

function GP:HasTomTom()
    return type(TomTom) == "table" and type(TomTom.AddWaypoint) == "function"
        and type(TomTom.RemoveWaypoint) == "function"
end

-- The stop after stop i on a loop of n stops (the other way round if reverse)
local function NextStop(n, i, reverse)
    if reverse then return i == 1 and n or i - 1 end
    return i % n + 1
end
GP.NextStop = NextStop

-- The stop of a loop (xs, ys in yards, n stops) nearest to px, py: index, yards
local function NearestStop(xs, ys, n, px, py)
    local best, bd
    for i = 1, n do
        local d = (xs[i] - px) ^ 2 + (ys[i] - py) ^ 2
        if not bd or d < bd then best, bd = i, d end
    end
    if best then return best, sqrt(bd) end
end
GP.NearestStop = NearestStop

-- A route's stops in yards, and you in yards on its map (nil if you're not on it)
local function StopsInYards(route)
    local px, py = PlayerPos(route.mapID)
    if not px then return nil end
    local w, h = Yards(route.mapID)
    local p, xs, ys = route.points, {}, {}
    local n = GP:NodeCount(route)
    for i = 1, n do xs[i], ys[i] = p[2 * i - 1] * w, p[2 * i] * h end
    return xs, ys, n, px * w, py * h
end

-- Skipping picked stops (since 1.24.0, db.skipPicked): each of a route's
-- nodes belongs to the point of the loop nearest to it (within its "passes
-- within" distance + PICK_YARDS). A point whose nodes were all just picked,
-- by you or your group (the HUD's picked marks), is passed over. Points with
-- no node of their own (bends round hills, taboo areas, along trails) never are.
-- { [point] = { { x, y }, ... } }, cached on the route's points and the nodes.
function GP:StopNodes(route)
    local key = tostring(route.points) .. ":" .. #route.points .. ":" .. tostring(route.kinds) .. ":" .. self.nodeVersion
    local cache = self.stopCache or setmetatable({}, { __mode = "k" })
    self.stopCache = cache
    local c = cache[route]
    if c and c.key == key then return c.owned end
    local owned = {}
    local w, h = Yards(route.mapID)
    local p, n = route.points, self:NodeCount(route)
    local reach2 = ((route.sight or 0) + self.PICK_YARDS) ^ 2
    for _, node in ipairs(self:HudNodes(route)) do
        local nx, ny = node[1] * w, node[2] * h
        local best, bd
        for i = 1, n do
            local d = (p[2 * i - 1] * w - nx) ^ 2 + (p[2 * i] * h - ny) ^ 2
            if not bd or d < bd then best, bd = i, d end
        end
        if best and bd <= reach2 then
            owned[best] = owned[best] or {}
            table.insert(owned[best], { node[1], node[2] })
        end
    end
    cache[route] = { key = key, owned = owned }
    return owned
end

-- Were all of stop i's nodes picked lately? (false if it has none, or skipping is off)
function GP:StopPicked(route, i)
    local db = self.db
    if not (db.skipPicked and #db.picked > 0) then return false end
    local list = self:StopNodes(route)[i]
    if not list then return false end
    local w, h = Yards(route.mapID)
    for _, node in ipairs(list) do
        if not self:IsPicked(route.mapID, node[1], node[2], w, h) then return false end
    end
    return true
end

-- "4:05", "1:02:30"
function GP.FormatClock(secs)
    secs = floor((secs or 0) + 0.5)
    local h, m, sec = floor(secs / 3600), floor(secs % 3600 / 60), secs % 60
    if h > 0 then return ("%d:%02d:%02d"):format(h, m, sec) end
    return ("%d:%02d"):format(m, sec)
end

-- Laps (since 1.24.0): a lap is timed from stop 1 round to stop 1 again,
-- following the stops (reached, or passed over when picked). Going off
-- somewhere else on the route (the "lost" jump) starts the lap again.
function GP:EndLap(route, secs)
    local s = self.session[route.id]
    if not s then s = { nodes = 0, secs = 0 }; self.session[route.id] = s end
    s.laps = (s.laps or 0) + 1
    route.stats = route.stats or { total = 0 }
    local best = route.stats.bestLap
    local isBest = not best or secs < best
    if isBest then route.stats.bestLap = secs end
    if self.db.lapChat then
        local note
        if isBest and best then
            note = (" - new best lap (was %s)."):format(self.FormatClock(best))
        elseif isBest then
            note = "."
        else
            note = (" (best %s)."):format(self.FormatClock(best))
        end
        Print(("lap %d on |cffffd100%s|r: %s%s"):format(s.laps, route.name, self.FormatClock(secs), note))
    end
    if self.RefreshConfig then self:RefreshConfig() end
    return isBest
end

-- You reached (or passed over) stop i of the route being followed
local function Passed(self, st, i, n)
    if i ~= 1 then return end
    local now = Now()
    if st.lapAt and now - st.lapAt >= self.LAP_MIN_SECS then
        self:EndLap(st.route, now - st.lapAt)
    end
    st.lapAt = now
end

-- The stop after i, passing over picked ones (each still counts as passed)
local function Advance(self, st, i, n)
    local rev = self.db.arrowsReverse
    i = NextStop(n, i, rev)
    for _ = 1, n - 1 do
        if not self:StopPicked(st.route, i) then break end
        Passed(self, st, i, n)
        i = NextStop(n, i, rev)
    end
    return i
end

-- Starts following route at stop i (smart start: stop 1)
function GP:FollowFrom(route, i)
    local p = route.points
    self.follow = { route = route, i = i, x = p[2 * i - 1], y = p[2 * i] }
    return self.follow
end

-- Run a few times a second: moves on to the next stop, or starts or stops
-- following. Returns the state ({ route, i, ... }) or nil.
function GP:UpdateFollow()
    local db = self.db
    if not db then return nil end
    local mapID = self:PlayerMap()
    local arrive = self:ArriveYards()
    local st = self.follow
    -- still following a route here whose stop hasn't moved?
    if st then
        local r, kept = st.route, false
        for _, other in ipairs(db.routes) do if other == r then kept = true break end end
        if kept and self:Showing(r) and not r.working and r.mapID == mapID and self:NodeCount(r) >= 2
            and r.points[2 * st.i - 1] == st.x and r.points[2 * st.i] == st.y then
            local xs, ys, n, px, py = StopsInYards(r)
            if xs then
                local i = st.i
                local d = sqrt((xs[i] - px) ^ 2 + (ys[i] - py) ^ 2)
                local near, nd = NearestStop(xs, ys, n, px, py)
                if d > self.TOMTOM_LOST and nd < d / 2 then
                    i, d = near, nd   -- gone off to another part of it: the lap starts again
                    st.lapAt = nil
                end
                if d <= arrive then
                    Passed(self, st, i, n)
                    i = Advance(self, st, i, n)
                elseif self:StopPicked(r, i) then
                    -- the stop you're riding to was just picked (by you or your group): on to the next
                    Passed(self, st, i, n)
                    i = Advance(self, st, i, n)
                end
                st.i, st.x, st.y = i, r.points[2 * i - 1], r.points[2 * i]
                return st
            end
        end
    end
    -- start: the nearest stop of any route showing in your zone
    local route, i, bestD, bestN
    for _, r in ipairs(db.routes) do
        if self:Showing(r) and not r.working and r.mapID == mapID and self:NodeCount(r) >= 2 then
            local xs, ys, n, px, py = StopsInYards(r)
            if xs then
                local k, d = NearestStop(xs, ys, n, px, py)
                if not bestD or d < bestD then route, i, bestD, bestN = r, k, d, n end
            end
        end
    end
    if not route then
        self.follow = nil
        return nil
    end
    st = self:FollowFrom(route, i)
    if bestD <= arrive then
        Passed(self, st, i, bestN)
        i = Advance(self, st, i, bestN)
    elseif self:StopPicked(route, i) then
        Passed(self, st, i, bestN)
        i = Advance(self, st, i, bestN)
    end
    st.i, st.x, st.y = i, route.points[2 * i - 1], route.points[2 * i]
    return st
end

function GP:ClearWaypoint()
    local wp = self.wp
    self.wp = nil
    if wp and wp.uid and self:HasTomTom() then pcall(TomTom.RemoveWaypoint, TomTom, wp.uid) end
end

-- Puts the waypoint on stop i of route (if it isn't there already)
local function SetWaypoint(self, route, i, n)
    local wp = self.wp
    local x, y = route.points[2 * i - 1], route.points[2 * i]
    if wp and wp.route == route and wp.i == i and wp.x == x and wp.y == y then return end
    self:ClearWaypoint()
    local title = ("%s - stop %d of %d"):format(route.name, i, n)
    local ok, uid = pcall(TomTom.AddWaypoint, TomTom, route.mapID, x, y, {
        title = title, from = "GatherPath Forever", persistent = false, silent = true,
        crazy = true, minimap = true, world = true,
        cleardistance = 0,   -- we move it on ourselves
        arrivaldistance = self:ArriveYards(),
    })
    self.wp = { route = route, i = i, x = x, y = y, uid = ok and uid or nil }
end

-- Run every few frames: follows the route, and puts TomTom's waypoint on
-- the stop you're riding to (or clears it)
function GP:UpdateWaypoint()
    local st = self:UpdateFollow()
    local db = self.db
    if not (db and db.tomtom and self:HasTomTom()) or not st then
        if self.wp then self:ClearWaypoint() end
        return
    end
    SetWaypoint(self, st.route, st.i, self:NodeCount(st.route))
end

function GP:ToggleTomTom()
    if not self:HasTomTom() then
        Print("the waypoint needs the |cffffd100TomTom|r addon. Install it from CurseForge, then /reload.")
        return
    end
    self.db.tomtom = not self.db.tomtom
    Print(self.db.tomtom and "TomTom waypoint on: it points to the next stop of the route you're on."
        or "TomTom waypoint off.")
    self:Changed()
end

---------------------------------------------------------------------------
-- Run stats (since 1.18.0): nodes you gather on a route are counted. A run
-- is gathering on one route with no gap longer than RUN_IDLE; its rate is
-- nodes an hour. Saved per route: all-time total and the best run.
-- This session's totals are kept in memory only (GP.session).
---------------------------------------------------------------------------
GP.RUN_IDLE = 600         -- seconds with nothing gathered on the route: the run is over
GP.RUN_MIN_SECS = 300     -- a run shorter than this can't be the best run
GP.RUN_MIN_NODES = 5      -- nor one with fewer nodes
GP.STATS_YARDS = 100      -- a node this far past "passes within" from the line still counts for the route
GP.session = {}           -- { [route id] = { nodes, secs, run = { start, last, nodes } } }

-- Saved stats as they should be: { total = n, best = { rate, nodes, secs, when } } (or nil)
function GP.CleanStats(st)
    if type(st) ~= "table" then return nil end
    local out = { total = (type(st.total) == "number" and st.total >= 0) and floor(st.total) or 0 }
    local b = st.best
    if type(b) == "table" and type(b.rate) == "number" and type(b.nodes) == "number" and type(b.secs) == "number"
        and b.rate > 0 and b.secs > 0 then
        out.best = { rate = b.rate, nodes = floor(b.nodes), secs = b.secs, when = type(b.when) == "number" and b.when or nil,
            copper = (type(b.copper) == "number" and b.copper > 0) and floor(b.copper) or nil }
    end
    if type(st.bestLap) == "number" and st.bestLap > 0 then out.bestLap = st.bestLap end
    if out.total == 0 and not out.best and not out.bestLap then return nil end
    return out
end

-- Nodes an hour for n nodes picked over secs seconds (n - 1 gaps between them)
function GP.RunRate(nodes, secs)
    if not (nodes and secs) or nodes < 2 or secs <= 0 then return nil end
    return (nodes - 1) * 3600 / secs
end

-- The route a node you just gathered belongs to: a route showing on that
-- map with that node in it, the one whose line is nearest
function GP:StatsRoute(mapID, kind, x, y, name)
    local w, h = Yards(mapID)
    local px, py = x * w, y * h
    local best, bestD
    for _, r in ipairs(self.db.routes) do
        local names = r.mapID == mapID and self:Showing(r) and not r.working and r.kinds[kind]
        if names and (name == nil or names[name]) and self:NodeCount(r) >= 2 then
            local p, xs, ys = r.points, {}, {}
            local n = self:NodeCount(r)
            for i = 1, n do xs[i], ys[i] = p[2 * i - 1] * w, p[2 * i] * h end
            local _, _, d = NearestOnLoop(xs, ys, n, px, py)
            if d and d <= (r.sight or 0) + self.STATS_YARDS and (not bestD or d < bestD) then best, bestD = r, d end
        end
    end
    return best
end

local function SessionFor(route)
    local s = GP.session[route.id]
    if not s then s = { nodes = 0, secs = 0 }; GP.session[route.id] = s end
    return s
end

-- Ends the route's run: its time goes into the session, and it's the best
-- run if it's long enough and quicker than the last best
function GP:EndRun(route)
    local s = self.session[route.id]
    local run = s and s.run
    if not run then return end
    s.run = nil
    local secs = run.last - run.start
    s.secs = s.secs + secs
    local rate = self.RunRate(run.nodes, secs)
    if rate and run.nodes >= self.RUN_MIN_NODES and secs >= self.RUN_MIN_SECS then
        route.stats = route.stats or { total = 0 }
        local best = route.stats.best
        if not best or rate > best.rate then
            local before = self:BestHere(route.mapID)
            route.stats.best = { rate = rate, nodes = run.nodes, secs = secs, when = Now(),
                copper = (run.copper or 0) > 0 and run.copper or nil }
            local now = self:BestHere(route.mapID)
            Print(("new best run on |cffffd100%s|r: %d nodes in %s, %d an hour.%s"):format(route.name, run.nodes,
                self.FormatMinutes(secs), floor(rate + 0.5), (now == route and before ~= route)
                and (" It's now your best route in %s."):format(self:MapName(route.mapID)) or ""))
            return true
        end
    end
end

-- Ends runs that have gone quiet (and, with left, those on maps you're no longer on)
function GP:EndIdleRuns(left)
    local now = Now()
    for _, r in ipairs(self.db.routes) do
        local s = self.session[r.id]
        if s and s.run and (now - s.run.last > self.RUN_IDLE or (left and not PlayerPos(r.mapID))) then self:EndRun(r) end
    end
end

-- Counts a node you just gathered for the route it belongs to
function GP:CountGather(mapID, kind, x, y, name)
    local route = self:StatsRoute(mapID, kind, x, y, name)
    if not route then return nil end
    local now = Now()
    local s = SessionFor(route)
    if s.run and now - s.run.last > self.RUN_IDLE then self:EndRun(route) end
    if not s.run then s.run = { start = now, last = now, nodes = 0 } end
    s.run.nodes = s.run.nodes + 1
    s.run.last = now
    s.nodes = s.nodes + 1
    self.lastGather = { route = route, time = now }
    self:TakeLoot(route, now)   -- loot that came in just before the node was counted
    route.stats = route.stats or { total = 0 }
    route.stats.total = route.stats.total + 1
    if self.RefreshConfig then self:RefreshConfig() end
    return route
end

-- "12 min", "1 h 05 min"
function GP.FormatMinutes(secs)
    local mins = floor(secs / 60 + 0.5)
    if mins < 60 then return mins .. " min" end
    return ("%d h %02d min"):format(floor(mins / 60), mins % 60)
end

-- The route's stats in words, one line ("" if there's nothing yet)
function GP:StatsText(route)
    local parts = {}
    if self:BestHere(route.mapID) == route then parts[1] = "|cff60ff60Best here|r" end
    local s = self.session[route.id]
    if s and s.nodes == 0 and (s.laps or 0) > 0 then
        parts[#parts + 1] = ("this session %d lap%s"):format(s.laps, s.laps == 1 and "" or "s")
    end
    if s and s.nodes > 0 then
        local secs = s.secs + (s.run and (s.run.last - s.run.start) or 0)
        local rate = s.run and self.RunRate(s.run.nodes, s.run.last - s.run.start)
        local text = ("This session %d node%s"):format(s.nodes, s.nodes == 1 and "" or "s")
        if (s.laps or 0) > 0 then text = text .. (", %d lap%s"):format(s.laps, s.laps == 1 and "" or "s") end
        if (s.copper or 0) > 0 then text = text .. " (" .. self.FormatGold(s.copper) .. ")" end
        if secs >= 60 then text = text .. " in " .. self.FormatMinutes(secs) end
        if rate and s.run.last - s.run.start >= 60 then
            text = text .. (", %d an hour now"):format(floor(rate + 0.5))
            local gold = self.GoldRate(s.run.copper, s.run.nodes, rate)
            if gold then text = text .. ", " .. self.FormatGold(gold) .. " an hour" end
        end
        parts[#parts + 1] = text
    end
    local st = route.stats
    if st and st.best then
        local gold = self.GoldRate(st.best.copper, st.best.nodes, st.best.rate)
        parts[#parts + 1] = ("best run %d an hour (%d in %s%s)"):format(floor(st.best.rate + 0.5), st.best.nodes,
            self.FormatMinutes(st.best.secs), gold and (", " .. self.FormatGold(gold) .. " an hour") or "")
    end
    if st and st.bestLap then parts[#parts + 1] = "best lap " .. self.FormatClock(st.bestLap) end
    if st and st.total > 0 then parts[#parts + 1] = st.total .. " picked in all" end
    local text = table.concat(parts, "  -  ")
    return (text:gsub("^%l", string.upper))
end

---------------------------------------------------------------------------
-- Gold per hour (since 1.20.0): what you loot from a node on a route,
-- priced by the price addon you already have (looked for at run time, in
-- pcall; none of their code is copied). No price addon: no gold shown.
---------------------------------------------------------------------------
GP.LOOT_WINDOW = 5        -- seconds: loot this close to a counted node is from it
GP.LOOT_CLASSES = { [7] = true, [3] = true }   -- Tradeskill (herbs, ore, stone, motes) and Gems
GP.recentLoot = {}        -- loot not yet matched to a node: { { time, copper } }

local function Number(v)
    if v == nil or (issecretvalue and issecretvalue(v)) or type(v) ~= "number" or v <= 0 then return nil end
    return v
end

-- Price addons, the first one installed that knows the item gives its price (copper each)
GP.PRICE_SOURCES = {
    {
        name = "auxForever",
        has = function()
            local a = rawget(_G, "AuxForeverAPI")
            return type(a) == "table" and type(a.GetUsualPrice) == "function"
        end,
        price = function(id)
            local a = AuxForeverAPI
            if type(a.IsReady) == "function" and not a.IsReady() then return nil end
            local p = Number((a.GetUsualPrice(id)))
            if not p and type(a.GetLatestPrice) == "function" then p = Number((a.GetLatestPrice(id))) end
            return p
        end,
    },
    {
        name = "Auctionator",
        has = function()
            local a = rawget(_G, "Auctionator")
            return type(a) == "table" and type(a.API) == "table" and type(a.API.v1) == "table"
                and type(a.API.v1.GetAuctionPriceByItemID) == "function"
        end,
        price = function(id) return Number((Auctionator.API.v1.GetAuctionPriceByItemID("GatherPath Forever", id))) end,
    },
    {
        name = "TradeSkillMaster",
        has = function()
            local a = rawget(_G, "TSM_API")
            return type(a) == "table" and type(a.GetCustomPriceValue) == "function"
        end,
        price = function(id) return Number((TSM_API.GetCustomPriceValue("DBMarket", "i:" .. id))) end,
    },
}

-- The first price addon installed (or nil)
function GP:PriceSource()
    for _, src in ipairs(self.PRICE_SOURCES) do
        local ok, has = pcall(src.has)
        if ok and has then return src end
    end
end

-- Copper for one of an item, and the addon it came from (nil if none knows it)
function GP:ItemPrice(id)
    for _, src in ipairs(self.PRICE_SOURCES) do
        local ok, has = pcall(src.has)
        if ok and has then
            local ok2, p = pcall(src.price, id)
            if ok2 and p then return floor(p + 0.5), src.name end
        end
    end
end

-- "1,240g", "12g" (10g and more: whole gold), "7g 50s", "45s", "8c"
function GP.FormatGold(copper)
    copper = floor((copper or 0) + 0.5)
    if copper >= 100000 then
        local g = tostring(floor(copper / 10000 + 0.5)):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
        return g .. "g"
    elseif copper >= 10000 then
        local g, sv = floor(copper / 10000), floor(copper % 10000 / 100 + 0.5)
        if sv == 100 then g, sv = g + 1, 0 end
        return sv > 0 and (g .. "g " .. sv .. "s") or (g .. "g")
    elseif copper >= 100 then
        return floor(copper / 100 + 0.5) .. "s"
    end
    return copper .. "c"
end

-- Copper an hour: a run's copper per node times its nodes an hour (nil without copper)
function GP.GoldRate(copper, nodes, rate)
    if not (copper and copper > 0 and nodes and nodes > 0 and rate) then return nil end
    return copper / nodes * rate
end

-- Lua patterns for "You receive loot: %s." and the like, from the game's own strings
local lootPatterns
local function LootPatterns()
    if lootPatterns then return lootPatterns end
    lootPatterns = {}
    local list = {
        { rawget(_G, "LOOT_ITEM_SELF_MULTIPLE") or "You receive loot: %sx%d.", true },
        { rawget(_G, "LOOT_ITEM_PUSHED_SELF_MULTIPLE") or "You receive item: %sx%d.", true },
        { rawget(_G, "LOOT_ITEM_SELF") or "You receive loot: %s.", false },
        { rawget(_G, "LOOT_ITEM_PUSHED_SELF") or "You receive item: %s.", false },
    }
    for _, e in ipairs(list) do
        if type(e[1]) == "string" then
            local pat = e[1]:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")
            pat = pat:gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)")
            lootPatterns[#lootPatterns + 1] = { "^" .. pat .. "$", e[2] }
        end
    end
    return lootPatterns
end

-- Your own loot in a CHAT_MSG_LOOT line: item ID and how many (nil if it's someone else's)
function GP.ParseLoot(text)
    if type(text) ~= "string" or (issecretvalue and issecretvalue(text)) then return nil end
    for _, e in ipairs(LootPatterns()) do
        local link, count = text:match(e[1])
        if link then
            local id = tonumber(link:match("item:(%d+)"))
            if id then return id, e[2] and tonumber(count) or 1 end
        end
    end
end

-- Adds copper to a route's run and session
local function AddCopper(route, copper)
    local s = GP.session[route.id]
    if not (s and s.run) then return end
    s.run.copper = (s.run.copper or 0) + copper
    s.copper = (s.copper or 0) + copper
end

-- Loot that came in just before a node was counted goes to its route
function GP:TakeLoot(route, now)
    for _, l in ipairs(self.recentLoot) do
        if now - l[1] <= self.LOOT_WINDOW then AddCopper(route, l[2]) end
    end
    self.recentLoot = {}
end

-- CHAT_MSG_LOOT: herbs, ore and gems you loot right after (or just before)
-- a node on a route count, at the price addon's price
function GP:OnLoot(text)
    local id, count = self.ParseLoot(text)
    if not id then return end
    if GetItemInfoInstant then
        local ok, _, _, _, _, _, classID = pcall(GetItemInfoInstant, id)
        if ok and type(classID) == "number" and not self.LOOT_CLASSES[classID] then return end
    end
    local price = self:ItemPrice(id)
    if not price then return end
    local copper = price * count
    local now, g = Now(), self.lastGather
    if g and now - g.time <= self.LOOT_WINDOW then
        AddCopper(g.route, copper)
        if self.RefreshConfig then self:RefreshConfig() end
    else
        local list = self.recentLoot
        for i = #list, 1, -1 do if now - list[i][1] > self.LOOT_WINDOW then table.remove(list, i) end end
        list[#list + 1] = { now, copper }
    end
end

-- Best here (since 1.24.0): in a zone with two or more routes, the one with
-- the best run (most nodes an hour) is flagged on the Routes tab. nil when
-- the zone has one route, or no best runs yet.
function GP:BestHere(mapID)
    local count, best = 0, nil
    for _, r in ipairs(self.db.routes) do
        if r.mapID == mapID then
            count = count + 1
            local b = r.stats and r.stats.best
            if b and (not best or b.rate > best.stats.best.rate) then best = r end
        end
    end
    if count < 2 then return nil end
    return best
end

-- Clears a route's stats (saved and this session's)
function GP:ResetStats(route)
    route.stats = nil
    self.session[route.id] = nil
    self:Changed()
end

-- /gpf stats: the routes in your zone (or every route with any)
function GP:PrintStats()
    self:EndIdleRuns()
    local here, any = self:PlayerMap(), false
    for _, r in ipairs(self.db.routes) do
        local text = self:StatsText(r)
        if text ~= "" and (r.mapID == here or not here) then
            if not any then Print("run stats:") end
            any = true
            print(("  |cffffd100%s|r: %s"):format(r.name, text))
        end
    end
    if not any then
        Print("nothing gathered on a route in this zone yet. Show a route and gather along it, and each node counts.")
    end
    local source = self:PriceSource()
    if source then
        print("  Gold is what you looted, at |cffffd100" .. source.name .. "|r prices.")
    else
        print("  For gold an hour too, install a price addon: auxForever, Auctionator or TradeSkillMaster.")
    end
end

---------------------------------------------------------------------------
-- Bags nearly full (since 1.24.0, db.bagWarn): while a route is showing
-- where you are, a chat line (and a sound, db.bagSound) once your free bag
-- slots drop to db.bagSlots, and again when they're full; the HUD shows
-- the free slots in red meanwhile. Counts every bag you wear (and the
-- reagent bag, where the game has one).
---------------------------------------------------------------------------
function GP:FreeSlots()
    local get = (C_Container and C_Container.GetContainerNumFreeSlots) or rawget(_G, "GetContainerNumFreeSlots")
    if type(get) ~= "function" then return nil end
    local last = rawget(_G, "NUM_TOTAL_EQUIPPED_BAG_SLOTS") or rawget(_G, "NUM_BAG_SLOTS") or 4
    local total, any = 0, false
    for bag = 0, last do
        local ok, free = pcall(get, bag)
        if ok and Readable(free) and type(free) == "number" then total, any = total + free, true end
    end
    return any and total or nil
end

-- Is a route showing on the map you're on?
function GP:OnRouteHere()
    for _, r in ipairs(self.db.routes) do
        if self:Showing(r) and not r.working and PlayerPos(r.mapID) then return true end
    end
    return false
end

local function Alert()
    if not (GP.db.bagSound and PlaySound) then return end
    local kit = rawget(_G, "SOUNDKIT")
    pcall(PlaySound, type(kit) == "table" and kit.RAID_WARNING or 8959)
end

-- BAG_UPDATE_DELAYED and zone changes. Returns "low", "full" or nil (no warning).
function GP:CheckBags()
    local db = self.db
    if not db then return nil end
    local free = db.bagWarn and self:FreeSlots()
    local was = self.bagsLow
    self.bagsLow = free and free <= db.bagSlots and free or nil
    if was ~= self.bagsLow then self:DrawHud(true) end
    if not self.bagsLow then self.bagWarned = nil; return nil end
    if not self:OnRouteHere() then return nil end
    local said
    if free == 0 and self.bagWarned ~= "full" then
        Print("|cffff5050your bags are full.|r Nothing more fits until you make room.")
        self.bagWarned, said = "full", "full"
    elseif free > 0 and not self.bagWarned then
        Print(("|cffff5050bags nearly full:|r %d free slot%s left."):format(free, free == 1 and "" or "s"))
        self.bagWarned, said = "low", "low"
    end
    if said then Alert() end
    return said
end

---------------------------------------------------------------------------
-- Find Herbs / Find Minerals switch (since 1.24.0): a key binding (and
-- /gpf track) that turns one tracking on and the other off, through the
-- minimap's tracking list (C_Minimap.GetTrackingInfo / SetTracking).
---------------------------------------------------------------------------
GP.TRACKING = {
    { kind = "Herb Gathering", spell = 2383, name = "Find Herbs" },
    { kind = "Mining", spell = 2580, name = "Find Minerals" },
}

-- { [1] = { index, active } or nil, [2] = ... } for Find Herbs and Find Minerals
function GP:TrackingState()
    local out = {}
    local M = C_Minimap
    if not (M and M.GetNumTrackingTypes and M.GetTrackingInfo) then return out end
    local ok, count = pcall(M.GetNumTrackingTypes)
    if not (ok and type(count) == "number") then return out end
    for i = 1, count do
        local ok2, info = pcall(M.GetTrackingInfo, i)
        if ok2 and type(info) == "table" then
            for k, t in ipairs(self.TRACKING) do
                if (Readable(info.spellID) and info.spellID == t.spell) or (Readable(info.name) and info.name == t.name) then
                    out[k] = { index = i, active = Readable(info.active) and info.active == true }
                end
            end
        end
    end
    return out
end

-- Switches to the other one. Returns the name of the one now on, or nil.
function GP:SwitchTracking()
    local M = C_Minimap
    local st = self:TrackingState()
    local herb, ore = st[1], st[2]
    if not (herb or ore) or not (M and M.SetTracking) then
        Print("this character knows neither Find Herbs nor Find Minerals (Herbalism or Mining).")
        return nil
    end
    local want
    if herb and ore then
        want = (herb.active and not ore.active) and 2 or 1
    else
        want = herb and 1 or 2
    end
    local on, other = st[want], st[3 - want]
    if other and other.active then pcall(M.SetTracking, other.index, false) end
    if not on.active then pcall(M.SetTracking, on.index, true) end
    Print(self.TRACKING[want].name .. " on.")
    return self.TRACKING[want].name
end

---------------------------------------------------------------------------
-- Favourite routes and Reverse (since 1.18.0)
---------------------------------------------------------------------------
-- One route per zone can be its favourite: entering the zone shows it
-- and hides the zone's other routes
function GP:SetFavourite(route, on)
    for _, r in ipairs(self.db.routes) do
        if r.mapID == route.mapID then r.favourite = nil end
    end
    route.favourite = on and true or nil
    if on then self.pickedZone = nil; self:PickFavourite() end
    self:Changed()
end

function GP:FavouriteOn(mapID)
    for _, r in ipairs(self.db.routes) do
        if r.mapID == mapID and r.favourite then return r end
    end
end

-- On entering a zone: its favourite on, its other routes off. Only once a
-- visit: going into a cave or building of the zone (a map inside it) and out
-- again doesn't undo what you switched yourself.
function GP:PickFavourite()
    local mapID = self:PlayerMap()
    if not mapID or mapID == self.pickedZone then return false end
    local info = C_Map.GetMapInfo(mapID)
    if self.pickedZone and info and info.parentMapID == self.pickedZone then return false end
    self.pickedZone = mapID
    local fav = self:FavouriteOn(mapID)
    -- (Only my professions: another profession's favourite, and its routes, are left alone)
    if not fav or not self:ForMe(fav) then return false end
    local changed = false
    for _, r in ipairs(self.db.routes) do
        if r.mapID == mapID and self:ForMe(r) then
            local want = r == fav
            if r.shown ~= want then r.shown = want; changed = true end
        end
    end
    if changed then
        Print(("showing |cffffd100%s|r, your favourite route in %s."):format(fav.name, self:MapName(mapID)))
        self:Changed()
    end
    return changed
end

-- Turns a route round: you ride its loop the other way (its arrows and the
-- TomTom waypoint follow). Rebuild keeps the new way round.
function GP:ReverseRoute(route)
    if route.working or self:NodeCount(route) < 3 then return false end
    route.points = ReversePoints(route.points)
    route.reversed = not route.reversed or nil
    self:Changed()
    return true
end

---------------------------------------------------------------------------
-- Smart start (since 1.20.0): when you start on a route, its first stop is
-- the stop you'll reach first from where you are, and the loop goes the way
-- you're facing (or, facing across it, toward the closer stop). Done once
-- for each route as you come near it after coming into its zone, showing it,
-- making or rebuilding it, and on /gpf start.
---------------------------------------------------------------------------
GP.START_CLEAR = 0.35     -- facing at least this much along the route (cosine) decides the way round
GP.START_NEAR = 150       -- yards from a route's line where its smart start happens
GP.started = {}           -- { [route id] = true }: smart start done this zone visit

-- Which way to join a loop at leg i -> j (yards): true to ride toward j.
-- jx, jy: the join point; facing: radians, 0 = north, anticlockwise (or nil)
function GP.StartForward(xs, ys, i, j, jx, jy, facing)
    local dx, dy = xs[j] - xs[i], ys[j] - ys[i]
    local len = sqrt(dx * dx + dy * dy)
    if facing and len > 0 then
        -- map y runs south: facing north is (0, -1), west is (-1, 0)
        local c = (dx * -sin(facing) + dy * -cos(facing)) / len
        if c >= GP.START_CLEAR then return true end
        if c <= -GP.START_CLEAR then return false end
    end
    -- facing across the line (or unknown): toward the closer end
    return (xs[j] - jx) ^ 2 + (ys[j] - jy) ^ 2 <= (xs[i] - jx) ^ 2 + (ys[i] - jy) ^ 2
end

local function Facing()
    if not GetPlayerFacing then return nil end
    local ok, f = pcall(GetPlayerFacing)
    if not ok or (issecretvalue and issecretvalue(f)) or type(f) ~= "number" then return nil end
    return f
end

-- Makes the stop you'll reach first stop 1, and turns the loop the way you'd
-- ride it. Returns the yards to that stop and whether the loop was turned
-- round, or nil (not on its map, working, under 3 stops).
function GP:SmartStart(route)
    if route.working or self:NodeCount(route) < 3 then return nil end
    local xs, ys, n, px, py = StopsInYards(route)
    if not xs then return nil end
    local jx, jy, _, i = NearestOnLoop(xs, ys, n, px, py)
    local j = i % n + 1
    local forward = self.StartForward(xs, ys, i, j, jx, jy, Facing())
    local first = forward and j or i
    local p, out = route.points, {}
    for k = 0, n - 1 do
        local s = (first - 1 + k) % n + 1
        out[#out + 1] = p[2 * s - 1]
        out[#out + 1] = p[2 * s]
    end
    -- riding backward (or forward with the arrows turned round) is the stored order turned round
    if (not forward) ~= (self.db.arrowsReverse and true or false) then out = ReversePoints(out) end
    local was = route.reversed and true or false
    route.points = out
    route.reversed = not Clockwise(out) or nil   -- so Rebuild keeps this way round
    self.started[route.id] = true
    self:FollowFrom(route, 1)   -- guidance (and TomTom) on stop 1
    self:Changed()
    return sqrt((xs[first] - px) ^ 2 + (ys[first] - py) ^ 2), was ~= (route.reversed and true or false)
end

-- Each shown route gets its smart start once, when you come within
-- START_NEAR yards of its line (run a few times a second)
function GP:AutoStart()
    local db = self.db
    if not (db and db.smartStart) then return end
    for _, r in ipairs(db.routes) do
        if self:Showing(r) and not r.working and not self.started[r.id] and self:NodeCount(r) >= 3 then
            local xs, ys, n, px, py = StopsInYards(r)
            if xs then
                local _, _, d = NearestOnLoop(xs, ys, n, px, py)
                if d <= self.START_NEAR then self:SmartStart(r) end
            end
        end
    end
end

-- Coming into a zone: its routes start again from where you are. A map inside
-- the zone (a mine, a building) doesn't count as leaving it.
function GP:StartZone()
    local mapID = self:PlayerMap()
    if not mapID or mapID == self.startZone then return end
    local info = C_Map.GetMapInfo(mapID)
    if self.startZone and info and info.parentMapID == self.startZone then return end
    self.startZone = mapID
    self.started = {}
end

-- /gpf start: the nearest route showing here starts from where you are
function GP:StartHere()
    local best, bestD
    for _, r in ipairs(self.db.routes) do
        if self:Showing(r) and not r.working and self:NodeCount(r) >= 3 then
            local xs, ys, n, px, py = StopsInYards(r)
            if xs then
                local _, _, d = NearestOnLoop(xs, ys, n, px, py)
                if not bestD or d < bestD then best, bestD = r, d end
            end
        end
    end
    if not best then
        Print("no route with 3 or more stops is showing where you are.")
        return nil
    end
    local d = self:SmartStart(best)
    Print(("|cffffd100%s|r starts at the stop %d yards from you, going the way you're facing."):format(best.name,
        floor(d + 0.5)))
    return best
end

---------------------------------------------------------------------------
-- What's New: once per version, a few seconds after logging in (or after
-- combat ends, if you're fighting then). Its own tick box (db.whatsNewShow)
-- stops it opening by itself for good.
---------------------------------------------------------------------------
function GP:WhatsNewDue()
    return self.db and self.db.whatsNew ~= self.WHATS_NEW.version
end

function GP:WhatsNewLater()
    if not self:WhatsNewDue() then return end
    if not self.db.whatsNewShow then
        self.db.whatsNew = self.WHATS_NEW.version   -- so turning it back on doesn't bring up old news
        return
    end
    local function show()
        if InCombatLockdown and InCombatLockdown() then self.whatsNewWaiting = true return end
        self:ShowWhatsNew()
    end
    if C_Timer and C_Timer.After then C_Timer.After(self.WHATS_NEW_DELAY, show) else show() end
end

-- Shows the window (Options.lua builds it) and remembers it was seen
function GP:ShowWhatsNew()
    self.whatsNewWaiting = nil
    if self.db then self.db.whatsNew = self.WHATS_NEW.version end
    if self.BuildWhatsNew then self:BuildWhatsNew():Show() end
end

---------------------------------------------------------------------------
-- Redraw everything after a change
---------------------------------------------------------------------------
function GP:Changed()
    self:DrawWorldMap()
    self:DrawMinimap(true)
    self:DrawHud(true)
    self:UpdateWaypoint()
    if self.RefreshConfig then self:RefreshConfig() end
end

---------------------------------------------------------------------------
-- Minimap button
---------------------------------------------------------------------------
function GP:PositionMinimapButton()
    local angle = math.rad(self.db.minimapAngle or 200)
    local radius = (Minimap:GetWidth() / 2) + 10
    self.minimapButton:ClearAllPoints()
    self.minimapButton:SetPoint("CENTER", Minimap, "CENTER", cos(angle) * radius, sin(angle) * radius)
end

function GP:BuildMinimapButton()
    local b = CreateFrame("Button", "GatherPathForeverMinimapButton", Minimap)
    b:SetSize(31, 31)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp", "MiddleButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    local icon = b:CreateTexture(nil, "BACKGROUND")
    icon:SetSize(22, 22)
    icon:SetTexture(self.ICON)
    icon:SetPoint("TOPLEFT", 5, -4)
    local border = b:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetPoint("TOPLEFT")
    b:SetScript("OnClick", function(_, button)
        if button == "RightButton" then
            GP:ToggleLines()
        elseif button == "MiddleButton" then
            GP:SwitchTracking()
        else
            GP:OpenConfig()
        end
    end)
    b:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local px, py = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            GP.db.minimapAngle = math.deg(math.atan2(py / scale - my, px / scale - mx))
            GP:PositionMinimapButton()
        end)
    end)
    b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine(GP.LOGO_TEXT .. " " .. T.NAME)
        GameTooltip:AddLine("Left-click: routes and options", 1, 1, 1)
        GameTooltip:AddLine("Right-click: show or hide the lines", 1, 1, 1)
        GameTooltip:AddLine("Middle-click: Find Herbs or Find Minerals", 1, 1, 1)
        GameTooltip:AddLine("Drag: move this button", 1, 1, 1)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    self.minimapButton = b
    self:PositionMinimapButton()
end

function GP:UpdateMinimapButton()
    if self.minimapButton then self.minimapButton:SetShown(self.db.minimapButton) end
end

-- Right-click on the button: all lines off, or back as they were
function GP:ToggleLines()
    local db = self.db
    if db.worldMap or db.minimap then
        db.hiddenWas = { worldMap = db.worldMap, minimap = db.minimap }
        db.worldMap, db.minimap = false, false
        Print("lines hidden. Right-click the button again to show them.")
    else
        local was = db.hiddenWas or {}
        db.worldMap = was.worldMap ~= false
        db.minimap = was.minimap ~= false
        db.hiddenWas = nil
        Print("lines shown.")
    end
    self:Changed()
end

---------------------------------------------------------------------------
-- Slash command
---------------------------------------------------------------------------
local function Help()
    Print("commands:")
    print("  |cffffd100/gpf|r  routes and options")
    print("  |cffffd100/gpf new|r  make a new route")
    print("  |cffffd100/gpf show|r, |cffffd100/gpf hide|r  show or hide all the lines")
    print("  |cffffd100/gpf skipped|r  the nodes on your skip list")
    print("  |cffffd100/gpf tomtom|r  turn the TomTom waypoint on or off")
    print("  |cffffd100/gpf trail|r  start or stop recording a trail for your routes to follow")
    print("  |cffffd100/gpf terrain|r  is there a map of the land for your zone, and can you walk where you stand "
        .. "(|cffffd100/gpf terrain on|r / |cffffd100off|r: routes go round mountains, or straight)")
    print("  |cffffd100/gpf start|r  start the route you're on from the stop ahead of you, the way you're facing")
    print("  |cffffd100/gpf stats|r  nodes (and gold, with a price addon) gathered on the routes in your zone: "
        .. "this session and your best run")
    print("  |cffffd100/gpf whatsnew|r  what's new in this version")
    print("  |cffffd100/gpf track|r  switch between Find Herbs and Find Minerals (or set a key for it)")
    print("  |cffffd100/gpf combine|r  combine GatherMate2 nodes saved more than once in the same place")
    print("  |cffffd100/gpf hud|r  turn the HUD in the middle of the screen on or off (|cffffd100/gpf hud on|r, "
        .. "|cffffd100/gpf hud off|r set it; all three work in a macro, or set a key for it)")
end

SLASH_GATHERPATHFOREVER1 = "/gpf"
SLASH_GATHERPATHFOREVER2 = "/gatherpath"
SlashCmdList.GATHERPATHFOREVER = function(msg)
    local cmd = (msg or ""):lower():match("^%s*(%S*)")
    if cmd == "" or cmd == "options" or cmd == "config" then
        GP:OpenConfig()
    elseif cmd == "new" then
        GP:OpenConfig("new")
    elseif cmd == "skipped" or cmd == "skip" then
        local list = GP:SkippedNames()
        if #list == 0 then
            Print("no nodes are skipped. Right-click a node on the New route tab to skip it in every route.")
        else
            Print("skipped (right-click one on the New route tab to stop skipping it): " .. table.concat(list, ", "))
        end
    elseif cmd == "tomtom" or cmd == "waypoint" then
        GP:ToggleTomTom()
    elseif cmd == "trail" or cmd == "record" then
        -- "/gpf trail" switches recording; "/gpf trail start" and "/gpf trail stop" set it
        local arg = (msg or ""):lower():match("^%s*%S+%s+(%S+)")
        if arg == "start" or arg == "on" then
            if not GP:IsRecording() then GP:StartTrail() end
        elseif arg == "stop" or arg == "off" then
            if GP:IsRecording() then GP:StopTrail() else Print("not recording a trail.") end
        else
            GP:ToggleTrail()
        end
    elseif cmd == "terrain" or cmd == "land" then
        local arg = (msg or ""):lower():match("^%s*%S+%s+(%S+)")
        if arg == "on" or arg == "off" then
            GP:SetTerrain(arg == "on")
        end
        GP:TerrainReport()
    elseif cmd == "hud" then
        -- "/gpf hud" switches it; "/gpf hud on" and "/gpf hud off" set it (for macros)
        local arg = (msg or ""):lower():match("^%s*%S+%s+(%S+)")
        if arg == "on" or arg == "show" then
            GP:ToggleHud(true, true)
        elseif arg == "off" or arg == "hide" then
            GP:ToggleHud(true, false)
        else
            GP:ToggleHud(true)
        end
    elseif cmd == "whatsnew" or cmd == "news" then
        GP:ShowWhatsNew()
    elseif cmd == "track" or cmd == "tracking" then
        GP:SwitchTracking()
    elseif cmd == "scantest" then
        GP:ScanTest()
    elseif cmd == "stats" then
        GP:PrintStats()
    elseif cmd == "start" then
        GP:StartHere()
    elseif cmd == "combine" or cmd == "cleanup" then
        GP:CombineDuplicates()
    elseif cmd == "show" or cmd == "hide" then
        local on = cmd == "show"
        if (GP.db.worldMap or GP.db.minimap) ~= on then GP:ToggleLines() end
    else
        Help()
    end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
pcall(events.RegisterEvent, events, "ZONE_CHANGED_NEW_AREA")
pcall(events.RegisterEvent, events, "PLAYER_REGEN_DISABLED")   -- the HUD can hide in combat
pcall(events.RegisterEvent, events, "PLAYER_REGEN_ENABLED")
pcall(events.RegisterEvent, events, "PLAYER_SOFT_INTERACT_CHANGED")   -- a node in front of you: up
pcall(events.RegisterEvent, events, "CHAT_MSG_ADDON")                  -- party and guild picks
pcall(events.RegisterEvent, events, "CHAT_MSG_LOOT")                   -- gold an hour on run stats
pcall(events.RegisterEvent, events, "PLAYER_LOGOUT")                   -- runs under way count for the best run
pcall(events.RegisterEvent, events, "SKILL_LINES_CHANGED")             -- Only my professions on the HUD
pcall(events.RegisterEvent, events, "SPELLS_CHANGED")
pcall(events.RegisterEvent, events, "BAG_UPDATE_DELAYED")              -- bags nearly full
if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
    pcall(C_ChatInfo.RegisterAddonMessagePrefix, GP.SHARE_PREFIX)
end
events:SetScript("OnEvent", function(_, event, arg1, ...)
    if event == "ADDON_LOADED" then
        if arg1 == ADDON then
            GP:LoadSettings()
        elseif arg1 == "GatherMate2" then
            GP:ListenToGatherMate()
        elseif arg1 == "Blizzard_WorldMap" then
            GP:SetupWorldMap()
        end
    elseif event == "PLAYER_LOGIN" then
        GP:SetupWorldMap()
        GP:SetupMinimap()
        GP:BuildMinimapButton()
        GP:UpdateMinimapButton()
        GP:ListenToGatherMate()
        if not GP:HasGatherMate() then
            Print("needs |cffffd100GatherMate2|r for its herb and ore nodes. Install it from CurseForge, then /reload.")
        end
        GP:WhatsNewLater()
    elseif event == "PLAYER_SOFT_INTERACT_CHANGED" then
        GP:CheckSoftTarget()
    elseif event == "CHAT_MSG_ADDON" then
        GP:OnShareMessage(arg1, ...)
    elseif event == "CHAT_MSG_LOOT" then
        if GP.db then GP:OnLoot(arg1) end
    elseif event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then
        GP:DrawHud(true)
        if event == "PLAYER_REGEN_ENABLED" and GP.whatsNewWaiting then GP:ShowWhatsNew() end
    elseif event == "BAG_UPDATE_DELAYED" then
        if GP.db then GP:CheckBags() end
    elseif event == "SKILL_LINES_CHANGED" or event == "SPELLS_CHANGED" then
        GP.gatherKinds = nil   -- learned or dropped a profession
        if GP.db then
            local was = GP.gatherVersion
            GP:GatherKinds()
            if GP.gatherVersion ~= was then GP:Changed() else GP:DrawHud() end
        end
    elseif event == "PLAYER_LOGOUT" then
        if GP.db then for _, r in ipairs(GP.db.routes) do GP:EndRun(r) end end
        if GP.recording then GP:StopTrail() end   -- keep what was walked
    else
        if GP.db then
            GP:EndIdleRuns(true)   -- left the zone: its runs are over
            GP:PickFavourite()
            GP:StartZone()
            GP:CheckBags()
        end
        GP:DrawMinimap(true)
        GP:DrawHud(true)
        if GP.RefreshConfig then GP:RefreshConfig() end
    end
end)
