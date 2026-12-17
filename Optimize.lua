-- GatherPath Forever: finding the shortest loop through a set of nodes.
-- Plain Lua with no game calls, so the tests can run it as it is.
--
-- A point is { x, y } in yards. A tour is a list of point numbers, visited in
-- that order and back to the first. Long jobs call O.Pause() now and then;
-- in the game that hands the rest of the work to the next frame (Core.lua
-- runs it in a coroutine), in the tests it does nothing.

local _, ns = ...
ns = ns or {}
local O = {}
ns.Optimize = O

local sqrt = math.sqrt
local EPS = 1e-6

-- Called every few thousand steps. Core.lua replaces it with a yield.
function O.Pause() end

local work = 0
local function Step(n)
    work = work + n
    if work >= 4000 then
        work = 0
        O.Pause()
    end
end

-- Straight-line yards between two points
local function Euclid(a, b)
    local dx, dy = a[1] - b[1], a[2] - b[2]
    return sqrt(dx * dx + dy * dy)
end
O.Euclid = Euclid

-- Taboo areas the route keeps out of (O.Walls), or recorded trails it keeps
-- to (O.Trails, which goes round taboo areas too), while one is being worked
-- out (O.SetWalls). nil: none, every leg is a straight line.
local walls

-- Yards to travel from a to b: straight, or round the taboo areas in the way
local function Dist(a, b)
    if walls then return walls:Dist(a, b) end
    local dx, dy = a[1] - b[1], a[2] - b[2]
    return sqrt(dx * dx + dy * dy)
end
O.Dist = Dist

---------------------------------------------------------------------------
-- Taboo areas: polygons (lists of { x, y } in yards) a route never goes into.
-- A leg that would cross one goes round it instead, by way of its corners
-- (pushed out by MARGIN so the line doesn't touch the edge). Distances round
-- them come from the shortest paths between those corners (worked out once,
-- Floyd-Warshall) and, for each point, which corners it can see.
---------------------------------------------------------------------------
local MARGIN = 3      -- yards a line going round an area keeps from its corners
local HUGE = math.huge
O.WALL_MARGIN = MARGIN

local function Orient(ax, ay, bx, by, cx, cy)
    return (bx - ax) * (cy - ay) - (by - ay) * (cx - ax)
end

-- Do segments a-b and c-d touch or cross? (touching counts: better a short
-- way round than a line along an edge)
local function Crosses(ax, ay, bx, by, cx, cy, dx, dy)
    local o1, o2 = Orient(ax, ay, bx, by, cx, cy), Orient(ax, ay, bx, by, dx, dy)
    if (o1 > 0 and o2 > 0) or (o1 < 0 and o2 < 0) then return false end
    local o3, o4 = Orient(cx, cy, dx, dy, ax, ay), Orient(cx, cy, dx, dy, bx, by)
    if (o3 > 0 and o4 > 0) or (o3 < 0 and o4 < 0) then return false end
    if o1 == 0 and o2 == 0 and o3 == 0 and o4 == 0 then
        -- on one line: only if they overlap
        return math.max(math.min(ax, bx), math.min(cx, dx)) <= math.min(math.max(ax, bx), math.max(cx, dx))
            and math.max(math.min(ay, by), math.min(cy, dy)) <= math.min(math.max(ay, by), math.max(cy, dy))
    end
    return true
end
O.Crosses = Crosses

-- Is (x, y) inside the polygon (flat list x1, y1, x2, y2...)? Ray casting.
local function InPoly(xy, x, y)
    local inside = false
    local n = #xy / 2
    local j = n
    for i = 1, n do
        local xi, yi, xj, yj = xy[2 * i - 1], xy[2 * i], xy[2 * j - 1], xy[2 * j]
        if (yi > y) ~= (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi) + xi then inside = not inside end
        j = i
    end
    return inside
end

-- Does a polygon's outline cross itself? (flat list)
function O.SelfCrossing(xy)
    local n = #xy / 2
    for i = 1, n do
        local i2 = i % n + 1
        for j = i + 1, n do
            local j2 = j % n + 1
            if j ~= i2 and j2 ~= i then
                if Crosses(xy[2 * i - 1], xy[2 * i], xy[2 * i2 - 1], xy[2 * i2],
                    xy[2 * j - 1], xy[2 * j], xy[2 * j2 - 1], xy[2 * j2]) then
                    return true
                end
            end
        end
    end
    return false
end

local Walls = {}
Walls.__index = Walls

-- polys: a list of polygons, each a flat list { x1, y1, x2, y2, ... } in yards
-- (3 corners or more). Returns the walls, or nil if there are none.
function O.Walls(polys)
    local w = setmetatable({ polys = {}, edges = {}, verts = {}, info = setmetatable({}, { __mode = "k" }) }, Walls)
    local minX, minY, maxX, maxY = HUGE, HUGE, -HUGE, -HUGE
    for _, xy in ipairs(polys or {}) do
        local n = math.floor(#xy / 2)
        if n >= 3 then
            local poly = { n = n }
            local area = 0
            for i = 1, n do
                local j = i % n + 1
                area = area + xy[2 * i - 1] * xy[2 * j] - xy[2 * j - 1] * xy[2 * i]
            end
            -- corners anticlockwise (x right, y up in the maths; any way works if consistent)
            local flat = {}
            for i = 1, n do
                local k = area >= 0 and i or n - i + 1
                flat[2 * i - 1], flat[2 * i] = xy[2 * k - 1], xy[2 * k]
            end
            poly.xy = flat
            local pminX, pminY, pmaxX, pmaxY = HUGE, HUGE, -HUGE, -HUGE
            for i = 1, n do
                local x, y = flat[2 * i - 1], flat[2 * i]
                pminX, pmaxX = math.min(pminX, x), math.max(pmaxX, x)
                pminY, pmaxY = math.min(pminY, y), math.max(pmaxY, y)
                local j = i % n + 1
                local x2, y2 = flat[2 * j - 1], flat[2 * j]
                w.edges[#w.edges + 1] = { x, y, x2, y2,
                    math.min(x, x2), math.min(y, y2), math.max(x, x2), math.max(y, y2) }
            end
            poly.box = { pminX, pminY, pmaxX, pmaxY }
            minX, minY = math.min(minX, pminX), math.min(minY, pminY)
            maxX, maxY = math.max(maxX, pmaxX), math.max(maxY, pmaxY)
            w.polys[#w.polys + 1] = poly
        end
    end
    if #w.polys == 0 then return nil end
    w.box = { minX - 1, minY - 1, maxX + 1, maxY + 1 }
    -- the corners a way round can bend at: each corner that sticks out,
    -- pushed out from both its edges by MARGIN
    for _, poly in ipairs(w.polys) do
        local xy, n = poly.xy, poly.n
        for i = 1, n do
            local h, j = (i - 2) % n + 1, i % n + 1
            local px, py = xy[2 * h - 1], xy[2 * h]
            local x, y = xy[2 * i - 1], xy[2 * i]
            local nx, ny = xy[2 * j - 1], xy[2 * j]
            if Orient(px, py, x, y, nx, ny) > 0 then   -- turns left: sticks out (anticlockwise)
                local d1x, d1y = x - px, y - py
                local d2x, d2y = nx - x, ny - y
                local l1, l2 = sqrt(d1x * d1x + d1y * d1y), sqrt(d2x * d2x + d2y * d2y)
                if l1 > 0 and l2 > 0 then
                    -- outward normals (right of the way round)
                    local n1x, n1y = d1y / l1, -d1x / l1
                    local n2x, n2y = d2y / l2, -d2x / l2
                    local k = MARGIN / math.max(0.25, 1 + n1x * n2x + n1y * n2y)
                    local v = { x + (n1x + n2x) * k, y + (n1y + n2y) * k }
                    if not w:Inside(v) then w.verts[#w.verts + 1] = v end
                end
            end
        end
    end
    -- shortest ways between the corners
    local V = #w.verts
    local D, nxt = {}, {}
    for i = 1, V do
        D[i], nxt[i] = {}, {}
        for j = 1, V do D[i][j] = i == j and 0 or HUGE end
    end
    for i = 1, V do
        for j = i + 1, V do
            if not w:Blocked(w.verts[i], w.verts[j]) then
                local d = Euclid(w.verts[i], w.verts[j])
                D[i][j], D[j][i], nxt[i][j], nxt[j][i] = d, d, j, i
            end
        end
        O.Pause()
    end
    for k = 1, V do
        local Dk = D[k]
        for i = 1, V do
            local Di, dik = D[i], D[i][k]
            if dik < HUGE then
                local Ni = nxt[i]
                for j = 1, V do
                    local d = dik + Dk[j]
                    if d < Di[j] then Di[j], Ni[j] = d, Ni[k] end
                end
            end
        end
        O.Pause()
    end
    w.D, w.nxt = D, nxt
    return w
end

-- Is the point inside a taboo area?
function Walls:Inside(p)
    local x, y = p[1], p[2]
    for _, poly in ipairs(self.polys) do
        local b = poly.box
        if x >= b[1] and x <= b[3] and y >= b[2] and y <= b[4] and InPoly(poly.xy, x, y) then return true end
    end
    return false
end

-- Does the straight line a-b touch a taboo area?
function Walls:Blocked(a, b)
    local ax, ay, bx, by = a[1], a[2], b[1], b[2]
    local x1, y1, x2, y2 = math.min(ax, bx), math.min(ay, by), math.max(ax, bx), math.max(ay, by)
    local box = self.box
    if x2 < box[1] or x1 > box[3] or y2 < box[2] or y1 > box[4] then return false end
    for _, e in ipairs(self.edges) do
        if not (x2 < e[5] or x1 > e[7] or y2 < e[6] or y1 > e[8])
            and Crosses(ax, ay, bx, by, e[1], e[2], e[3], e[4]) then
            return true
        end
    end
    return false
end

-- What's known about one point: the corners it can see (and how far), the
-- yards from it to every corner, and distances to other points already worked
-- out. Kept while the point stays where it is.
function Walls:Info(p)
    local info = self.info[p]
    if info and info.x == p[1] and info.y == p[2] then return info end
    info = { x = p[1], y = p[2], pair = setmetatable({}, { __mode = "k" }) }
    self.info[p] = info
    return info
end

function Walls:Seen(info, p)
    if info.seen then return info.seen end
    local seen = {}
    for i, v in ipairs(self.verts) do
        if not self:Blocked(p, v) then seen[#seen + 1] = i; seen[#seen + 1] = Euclid(p, v) end
    end
    Step(#self.verts)
    info.seen = seen
    return seen
end

-- Yards from p to every corner, going round
function Walls:To(info, p)
    if info.to then return info.to end
    local seen = self:Seen(info, p)
    local to, via = {}, {}
    local D = self.D
    for j = 1, #self.verts do to[j] = HUGE end
    for k = 1, #seen, 2 do
        local u, du = seen[k], seen[k + 1]
        local Du = D[u]
        for j = 1, #self.verts do
            local d = du + Du[j]
            if d < to[j] then to[j], via[j] = d, u end
        end
    end
    Step(#seen * 2)
    info.to, info.via = to, via
    return to
end

-- The way from a to b round the taboo areas: its length, and the corners it
-- bends at (indices), or nil when a can't get to b at all
function Walls:Way(a, b)
    local ia, ib = self:Info(a), self:Info(b)
    local to = self:To(ia, a)
    local seen = self:Seen(ib, b)
    local best, last = HUGE, nil
    for k = 1, #seen, 2 do
        local v = seen[k]
        local d = to[v] + seen[k + 1]
        if d < best then best, last = d, v end
    end
    return best, last, ia
end

function Walls:Dist(a, b)
    local ib = self:Info(b)
    local ia = self:Info(a)
    local d = ia.pair[ib]
    if d then return d end
    if not self:Blocked(a, b) then
        d = Euclid(a, b)
    else
        d = self:Way(a, b)
        if d == HUGE then d = Euclid(a, b) * 100 end   -- shut in: straight through, but never chosen if it can help it
    end
    ia.pair[ib] = d
    ib.pair[ia] = d
    return d
end

-- The corners (as { x, y }) a leg from a to b bends round, in order; empty
-- when the straight line is clear (or there's no way round)
function Walls:Path(a, b)
    if not self:Blocked(a, b) then return {} end
    local d, last, ia = self:Way(a, b)
    if d == HUGE or not last then return {} end
    local first = ia.via[last]
    local out = {}
    local k = first
    while k do
        out[#out + 1] = { self.verts[k][1], self.verts[k][2] }
        if k == last then break end
        k = self.nxt[k][last]
    end
    return out
end

-- Use these walls (or trails, O.Trails, or none) for every distance from now on
function O.SetWalls(w) walls = w end
function O.GetWalls() return walls end

---------------------------------------------------------------------------
-- Recorded trails (since 1.22.0): lines the player walked (lists of { x, y }
-- in yards, flat). Addons can't see hills, trees or walls, so a straight leg
-- may run over a mountain; a trail is a way known to be walkable. Walking on
-- a trail costs its yards. Walking off one costs OFF_TRAIL a yard for the
-- first OFF_SHORT yards of a leg (a short hop out to a node and back) and
-- OFF_FAR a yard after that, so a long leg across country only wins when the
-- trails would take more than several times as far. Distances along the
-- trails come from the shortest paths between every two trail points (worked
-- out once, Dijkstra from each), and for each point the few places it would
-- join the trails (the nearest point of each nearby stretch). Off the trails
-- a leg goes straight (or round taboo areas: `base`).
---------------------------------------------------------------------------
local OFF_TRAIL = 3        -- each yard off a trail costs this many...
local OFF_SHORT = 100      -- ...for this many yards of a leg,
local OFF_FAR = 10         -- and this many after that
local TRAIL_LINK = 25      -- yards: trail points this close join (two trails crossing, or a loop closing)
local TRAIL_REACH = 300    -- yards: furthest a point looks for a way onto the trails
local TRAIL_ENTRIES = 6    -- ways onto the trails kept for each point
local CELL = 50            -- yards: the grid the trail points are filed in
local TRAIL_MAX = 800      -- trail points the solver works with at most
O.TRAIL_MAX = TRAIL_MAX
local SNAP = 2             -- yards: points this close share what Info works out
O.OFF_TRAIL, O.OFF_SHORT, O.OFF_FAR, O.TRAIL_LINK, O.TRAIL_REACH = OFF_TRAIL, OFF_SHORT, OFF_FAR, TRAIL_LINK, TRAIL_REACH

-- What walking d yards off the trails costs
local function OffCost(d)
    if d <= OFF_SHORT then return d * OFF_TRAIL end
    return OFF_SHORT * OFF_TRAIL + (d - OFF_SHORT) * OFF_FAR
end
O.OffCost = OffCost

local Trails = {}
Trails.__index = Trails

local function Key(gx, gy) return gx * 65536 + gy end

-- A small binary heap of { cost, vertex } for Dijkstra
local function HeapPush(h, c, v)
    local i = #h + 1
    h[i] = { c, v }
    while i > 1 do
        local p = math.floor(i / 2)
        if h[p][1] <= h[i][1] then break end
        h[p], h[i] = h[i], h[p]
        i = p
    end
end
local function HeapPop(h)
    local top = h[1]
    local last = table.remove(h)
    if #h > 0 then
        h[1] = last
        local i, n = 1, #h
        while true do
            local l, r, m = 2 * i, 2 * i + 1, i
            if l <= n and h[l][1] < h[m][1] then m = l end
            if r <= n and h[r][1] < h[m][1] then m = r end
            if m == i then break end
            h[m], h[i] = h[i], h[m]
            i = m
        end
    end
    return top
end

-- The trails as a network for the solver, on top of `base` (taboo areas, or
-- nil). nil with no usable trail: then just `base`.
function O.Trails(lines, base)
    local verts, adj, grid, cells = {}, {}, {}, {}
    local function Link(i, j, d)
        adj[i][#adj[i] + 1] = j; adj[i][#adj[i] + 1] = d
        adj[j][#adj[j] + 1] = i; adj[j][#adj[j] + 1] = d
    end
    -- past TRAIL_MAX points every k-th is kept (and each trail's ends), so
    -- the table of distances (points x points) stays a sensible size
    local total = 0
    for _, xy in ipairs(lines or {}) do total = total + math.floor(#xy / 2) end
    local every = math.max(1, math.ceil(total / TRAIL_MAX))
    for li, xy in ipairs(lines or {}) do
        if #xy >= 4 then
            local prev
            local last = #xy - 1
            for k = 1, last, 2 do
                if ((k - 1) / 2) % every == 0 or k == last then
                    local v = { xy[k], xy[k + 1], line = li }
                    local i = #verts + 1
                    verts[i], adj[i] = v, {}
                    if prev then v.prev = prev; verts[prev].next = i; Link(prev, i, Euclid(verts[prev], v)) end
                    prev = i
                    local gx, gy = math.floor(v[1] / CELL), math.floor(v[2] / CELL)
                    local key = Key(gx, gy)
                    if not grid[key] then
                        grid[key] = { gx = gx, gy = gy }
                        cells[#cells + 1] = grid[key]
                    end
                    table.insert(grid[key], i)
                end
            end
        end
    end
    if #verts < 2 then return base end
    -- where trails meet (or come close), and where one comes back near itself
    for i, v in ipairs(verts) do
        local cx, cy = math.floor(v[1] / CELL), math.floor(v[2] / CELL)
        for gx = cx - 1, cx + 1 do
            for gy = cy - 1, cy + 1 do
                for _, j in ipairs(grid[Key(gx, gy)] or {}) do
                    local u = verts[j]
                    if j > i and v.next ~= j and v.prev ~= j then
                        local d = Euclid(v, u)
                        if d <= TRAIL_LINK and not (base and base:Blocked(v, u)) then Link(i, j, d) end
                    end
                end
            end
        end
        Step(9)
    end
    -- yards along the trails from every point to every other
    local D = {}
    local n = #verts
    for s = 1, n do
        local dist = {}
        for j = 1, n do dist[j] = HUGE end
        dist[s] = 0
        local heap = { { 0, s } }
        while #heap > 0 do
            local top = HeapPop(heap)
            local c, u = top[1], top[2]
            if c <= dist[u] then
                local a = adj[u]
                for k = 1, #a, 2 do
                    local w, nc = a[k], c + a[k + 1]
                    if nc < dist[w] then dist[w] = nc; HeapPush(heap, nc, w) end
                end
            end
        end
        D[s] = dist
        Step(n)
    end
    return setmetatable({ base = base, verts = verts, adj = adj, cells = cells, D = D, snap = {},
        info = setmetatable({}, { __mode = "k" }) }, Trails)
end

function Trails:Inside(p) return self.base ~= nil and self.base:Inside(p) end
function Trails:Prepare(points) if self.base and self.base.Prepare then self.base:Prepare(points) end end
function Trails:Rest() if self.base and self.base.Rest then self.base:Rest() end end
function Trails:Blocked(a, b) return self.base ~= nil and self.base:Blocked(a, b) end

-- Yards (or the way's corners) straight from a to b, or round taboo areas
function Trails:BaseDist(a, b) return self.base and self.base:Dist(a, b) or Euclid(a, b) end
function Trails:BasePath(a, b) return self.base and self.base:Path(a, b) or {} end

-- Where a point joins the trails: the nearest point of each stretch of trail
-- within reach (a trail point no further than the ones either side of it),
-- the TRAIL_ENTRIES cheapest, as a flat { vertex, cost, ... }. Kept while
-- the point stays where it is.
function Trails:Info(p)
    local info = self.info[p]
    if info and info.x == p[1] and info.y == p[2] then return info end
    info = { x = p[1], y = p[2], pair = setmetatable({}, { __mode = "k" }) }
    self.info[p] = info
    -- points within a yard or so share their ways on (the solver tries many
    -- spots near each other while it slides stops)
    local q = math.floor(p[1] / SNAP) * 1e6 + math.floor(p[2] / SNAP)
    local known = self.snap[q]
    if known then info.entries = known; return info end
    local verts, found = self.verts, {}
    local px, py = p[1], p[2]
    local near = {}
    for _, cell in ipairs(self.cells) do
        -- yards from p to the cell's square
        local x0, y0 = cell.gx * CELL, cell.gy * CELL
        local dx = px < x0 and x0 - px or (px > x0 + CELL and px - x0 - CELL or 0)
        local dy = py < y0 and y0 - py or (py > y0 + CELL and py - y0 - CELL or 0)
        if dx * dx + dy * dy <= TRAIL_REACH * TRAIL_REACH then
            for _, i in ipairs(cell) do
                local d = Euclid(p, verts[i])
                if d <= TRAIL_REACH then near[i] = d end
            end
        end
    end
    for i, d in pairs(near) do
        local v = verts[i]
        local dp = v.prev and (near[v.prev] or Euclid(p, verts[v.prev]))
        local dn = v.next and (near[v.next] or Euclid(p, verts[v.next]))
        if (not dp or d <= dp) and (not dn or d <= dn) then found[#found + 1] = { i, d } end
    end
    table.sort(found, function(x, y) return x[2] < y[2] end)
    local entries = {}
    for k = 1, math.min(#found, TRAIL_ENTRIES) do
        local i = found[k][1]
        local d = self.base and self:BaseDist(p, verts[i]) or found[k][2]
        entries[#entries + 1] = i
        entries[#entries + 1] = OffCost(d)
    end
    Step(#found + 4)
    info.entries = entries
    self.snap[q] = entries
    return info
end

-- The cheapest way from a to b by the trails: its cost and the trail points
-- it gets on and off at (nil, nil when no trail is in reach of both)
function Trails:Way(a, b)
    local ea, eb = self:Info(a).entries, self:Info(b).entries
    local best, on, off = HUGE, nil, nil
    local D = self.D
    for i = 1, #ea, 2 do
        local u, cu = ea[i], ea[i + 1]
        local Du = D[u]
        for j = 1, #eb, 2 do
            local v = eb[j]
            local c = cu + Du[v] + eb[j + 1]
            if c < best then best, on, off = c, u, v end
        end
    end
    return best, on, off
end

-- What a leg from a to b costs: straight across (OffCost), or onto
-- the trails, along them and off again, whichever is less
function Trails:Dist(a, b)
    local ia, ib = self:Info(a), self:Info(b)
    local d = ia.pair[ib]
    if d then return d end
    d = math.min(OffCost(self:BaseDist(a, b)), (self:Way(a, b)))
    ia.pair[ib] = d
    ib.pair[ia] = d
    return d
end

-- The points a leg from a to b bends at, in order: along the trails if
-- that's the cheaper way (with any corners of taboo areas on the way on and
-- off), else the straight leg's (none, or round taboo areas)
function Trails:Path(a, b)
    local way, on, off = self:Way(a, b)
    if not on or OffCost(self:BaseDist(a, b)) <= way then return self:BasePath(a, b) end
    local verts, adj, D = self.verts, self.adj, self.D
    local out = self:BasePath(a, verts[on])
    local u = on
    local guard = #verts
    while true do
        out[#out + 1] = { verts[u][1], verts[u][2], trail = true }
        if u == off or guard <= 0 then break end
        guard = guard - 1
        -- step to the neighbour that the shortest way to `off` goes through
        local a2, nextU, left = adj[u], nil, D[u][off]
        for k = 1, #a2, 2 do
            local w = a2[k]
            if math.abs(a2[k + 1] + D[w][off] - left) < 1e-6 * (1 + left) then nextU = w; break end
        end
        if not nextU then break end
        u = nextU
    end
    for _, v in ipairs(self:BasePath(verts[off], b)) do out[#out + 1] = v end
    return out
end

---------------------------------------------------------------------------
-- Terrain (since 1.23.0): walking grids made from the game's own terrain
-- (tools/terrain), so legs go round mountains, cliffs and lakes instead of
-- straight over them. The world is cut into cells about 8 yards across; a
-- cell knows which of its 8 neighbours you can walk to, and whether it is
-- water (swimming) or steep. Distances are worked out by Dijkstra over the
-- cells, out to TERRAIN_REACH yards from a point ("a field", a few kept at
-- a time). Further than that, or where there's no grid, a leg counts as
-- straight (or round taboo areas: `base`) at TERRAIN_FAR a yard on top of
-- the reach, so it is only used when nothing nearer will do.
---------------------------------------------------------------------------
local TERRAIN_REACH = 800   -- yards a field reaches
local TERRAIN_FAR = 2      -- each straight yard past the reach costs this many
local TERRAIN_SNAP = 3     -- cells a point looks round for walkable ground
local TERRAIN_FIELDS = 4   -- whole fields kept (for drawing legs)
local WATER_COST = 2       -- a yard swum costs this many
local STEEP_COST = 1.5     -- a yard of steep ground costs this many
local ROOT2 = sqrt(2)
O.TERRAIN_REACH, O.TERRAIN_FAR, O.WATER_COST = TERRAIN_REACH, TERRAIN_FAR, WATER_COST

local B64 = {}
do
    local abc = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    for i = 1, 64 do B64[abc:byte(i)] = i - 1 end
end

-- One map tile's string as a list of 64 x 64 cell codes (row by row)
function O.DecodeTile(s, size)
    local out, n, i, len = {}, 0, 1, #s
    local byte = string.byte
    while i <= len do
        local c = byte(s, i)
        if c == 33 then   -- '!': a run of 4 to 67
            local run = B64[byte(s, i + 1)] + 4
            local code = B64[byte(s, i + 2)]
            for k = n + 1, n + run do out[k] = code end
            n = n + run
            i = i + 3
        elseif c == 35 then   -- '#': a longer run
            local run = B64[byte(s, i + 1)] * 64 + B64[byte(s, i + 2)] + 4
            local code = B64[byte(s, i + 3)]
            for k = n + 1, n + run do out[k] = code end
            n = n + run
            i = i + 4
        else
            n = n + 1
            out[n] = B64[c]
            i = i + 1
        end
    end
    local want = size * size
    if n ~= want then return nil end
    return out
end

local Terrain = {}
Terrain.__index = Terrain

-- The walking grid of one map (data: { cells, tile, tiles = { ["tx_ty"] = string } })
-- for points in yards, where `xf` = { ox, oy, sx, sy } turns yards into
-- cells: cell x = ox + x * sx, cell y = oy + y * sy. On top of `base`
-- (taboo areas, or nil). nil without a usable grid: then just `base`.
function O.Terrain(data, xf, base)
    if type(data) ~= "table" or type(data.tiles) ~= "table" or not xf then return base end
    local size = data.cells or 64
    local cell = (data.tile or 1600 / 3) / size
    return setmetatable({ base = base, data = data, size = size, cell = cell, xf = xf,
        decoded = {}, fields = {}, order = {}, pair = {}, snaps = {}, taboo = {}, memo = {},
        interest = {}, interestN = 0, done = {} }, Terrain)
end

-- The code of cell (gx, gy): links (1 E, 2 S, 4 SE, 8 SW), 16 water, 32 steep
function Terrain:Code(gx, gy)
    local size = self.size
    local tx, ty = math.floor(gx / size), math.floor(gy / size)
    local key = tx * 4096 + ty
    local codes = self.decoded[key]
    if codes == nil then
        local s = self.data.tiles[tx .. "_" .. ty]
        codes = s and O.DecodeTile(s, size) or false
        self.decoded[key] = codes
    end
    if not codes then return 0 end
    return codes[(gy - ty * size) * size + (gx - tx * size) + 1] or 0
end

-- The code of a cell by id (gy * 4096 + gx), remembered
function Terrain:CodeId(id)
    local c = self.memo[id]
    if c == nil then
        c = self:Code(id % 4096, math.floor(id / 4096))
        self.memo[id] = c
    end
    return c
end

-- Points the solver works with: their cells are the ones a field notes
-- distances to (see Field). Snapping a point makes its cell one of them.
function Terrain:Prepare(points)
    for _, p in ipairs(points) do self:Snap(p) end
end

-- Yards <-> cells (fractional)
function Terrain:ToCell(p)
    local xf = self.xf
    return xf[1] + p[1] * xf[3], xf[2] + p[2] * xf[4]
end
function Terrain:ToYards(fx, fy)
    local xf = self.xf
    return (fx - xf[1]) / xf[3], (fy - xf[2]) / xf[4]
end

local DX = { 1, 0, 1, -1, -1, 0, -1, 1 }
local DY = { 0, 1, 1, 1, 0, -1, -1, -1 }

-- Can you walk from cell (gx, gy) to its neighbour in direction d (1-8:
-- E, S, SE, SW, W, N, NW, NE)? The link is kept by whichever of the two
-- cells is further west/north.
function Terrain:Linked(gx, gy, d)
    if d <= 4 then
        local bit = 2 ^ (d - 1)
        return self:Code(gx, gy) % (bit * 2) >= bit
    end
    local bit = 2 ^ (d - 5)
    return self:Code(gx + DX[d], gy + DY[d]) % (bit * 2) >= bit
end

-- Is the cell inside a taboo area (base)?
function Terrain:Taboo(gx, gy)
    if not self.base then return false end
    local id = gy * 4096 + gx
    local t = self.taboo[id]
    if t == nil then
        local x, y = self:ToYards(gx + 0.5, gy + 0.5)
        t = self.base:Inside({ x, y })
        self.taboo[id] = t
    end
    return t
end

-- What a yard of walking into cell (gx, gy) costs
function Terrain:Mult(gx, gy)
    local c = self:Code(gx, gy)
    if c >= 32 then return STEEP_COST end
    if c >= 16 then return WATER_COST end
    return 1
end

local function HasLink(code) return code % 16 > 0 end

-- The walkable cell a point stands on (or the nearest one within
-- TERRAIN_SNAP cells), as id, gx, gy and the yards from the point to it;
-- nil when there's none
function Terrain:Snap(p)
    local fx, fy = self:ToCell(p)
    local key = math.floor(fx * 4) * 1e6 + math.floor(fy * 4)
    local s = self.snaps[key]
    if s == nil then
        s = false
        local cx, cy = math.floor(fx), math.floor(fy)
        local best = HUGE
        for r = 0, TERRAIN_SNAP do
            for gy = cy - r, cy + r do
                for gx = cx - r, cx + r do
                    if math.max(math.abs(gx - cx), math.abs(gy - cy)) == r then
                        local walk = HasLink(self:Code(gx, gy))
                        if not walk then
                            -- linked from the west or north only
                            for d = 5, 8 do if self:Linked(gx, gy, d) then walk = true; break end end
                        end
                        if walk and not self:Taboo(gx, gy) then
                            local dx, dy = gx + 0.5 - fx, gy + 0.5 - fy
                            local d = sqrt(dx * dx + dy * dy)
                            if d < best then best, s = d, { gy * 4096 + gx, gx, gy, d * self.cell } end
                        end
                    end
                end
            end
            if s then break end
        end
        self.snaps[key] = s
        if s and not self.interest[s[1]] then
            self.interestN = self.interestN + 1
            self.interest[s[1]] = self.interestN
        end
    end
    if not s then return nil end
    return s[1], s[2], s[3], s[4]
end

-- Dijkstra from one cell out to TERRAIN_REACH yards: cell id -> yards. The
-- yards to every cell of interest (a point's, see Snap) it reaches are kept
-- both ways in `pair`; the last few whole fields are kept for drawing legs.
local OWN = { 1, 2, 4, 8 }           -- link bits a cell keeps for E, S, SE, SW
local OFF = { 1, 4096, 4097, 4095 }  -- and the id steps to those neighbours
function Terrain:Field(id, stop)
    local f = not stop and self.fields[id]
    if f then return f end
    local limit = TERRAIN_REACH
    local cellYd = self.cell
    local diagYd = cellYd * ROOT2
    local memo = self.memo
    local base = self.base
    local floor = math.floor
    local dist = { [id] = 0 }
    -- A bucket queue, each bucket one cell's yards wide: no step is shorter
    -- than that, so a cell can't be made nearer by another cell from its own
    -- bucket, and taking them bucket by bucket is as exact as a heap (and
    -- much quicker in a big zone).
    local buckets = { [0] = { id } }
    local top = floor(limit / cellYd)
    local work = 0
    -- the cells of interest near enough to reach: once they all have their
    -- yards, the rest of the field isn't needed (no walk is shorter than the
    -- straight line, so the ones further away are out of reach anyway)
    local want, wanted = 0, {}
    if not stop then
        local gx, gy = id % 4096, floor(id / 4096)
        local r2 = top * top
        for v in pairs(self.interest) do
            local dx, dy = v % 4096 - gx, floor(v / 4096) - gy
            if v ~= id and dx * dx + dy * dy <= r2 then
                wanted[v] = true
                want = want + 1
            end
        end
    end
    local function code(v)
        local c = memo[v]
        if c == nil then c = self:CodeId(v) end
        return c
    end
    local function relax(c, v, step)
        if base and self:Taboo(v % 4096, floor(v / 4096)) then return end
        local cv = code(v)
        local nc = c + step * (cv >= 32 and STEEP_COST or (cv >= 16 and WATER_COST or 1))
        if nc <= limit and nc < (dist[v] or HUGE) then
            dist[v] = nc
            local k = floor(nc / cellYd)
            local b = buckets[k]
            if b then b[#b + 1] = v else buckets[k] = { v } end
        end
    end
    for k = 0, top do
        local b = buckets[k]
        local i = 1
        while b and b[i] do
            local u = b[i]
            i = i + 1
            local c = dist[u]
            if floor(c / cellYd) == k then   -- else it was put in an earlier bucket since
                if u == stop then return dist end   -- far enough for one leg's drawing
                if wanted[u] then
                    wanted[u] = nil
                    want = want - 1
                end
                local own = code(u) % 16
                -- the links this cell keeps: east, south, south-east, south-west
                if own > 0 then
                    if own % 2 == 1 then relax(c, u + 1, cellYd) end
                    if own % 4 >= 2 then relax(c, u + 4096, cellYd) end
                    if own % 8 >= 4 then relax(c, u + 4097, diagYd) end
                    if own >= 8 then relax(c, u + 4095, diagYd) end
                end
                -- and the ones its neighbours keep to it: west, north, north-west, north-east
                local v = u - 1;    if code(v) % 2 == 1 then relax(c, v, cellYd) end
                v = u - 4096;       if code(v) % 4 >= 2 then relax(c, v, cellYd) end
                v = u - 4097;       if code(v) % 8 >= 4 then relax(c, v, diagYd) end
                v = u - 4095;       if code(v) % 16 >= 8 then relax(c, v, diagYd) end
                work = work + 8
                if work >= 2000 then Step(work); work = 0 end
            end
        end
        buckets[k] = nil
        if want == 0 and not stop then break end
    end
    -- note the yards to every cell of interest it reached
    local pair = self.pair
    local row = pair[id]
    if not row then row = {}; pair[id] = row end
    for v in pairs(self.interest) do
        local d = dist[v]
        if d then
            row[v] = d
            local back = pair[v]
            if not back then back = {}; pair[v] = back end
            back[id] = d
        end
    end
    self.done[id] = self.interestN
    local order = self.order
    order[#order + 1] = id
    self.fields[id] = dist
    if #order > TERRAIN_FIELDS then
        self.fields[table.remove(order, 1)] = nil
    end
    return dist
end

-- Lets go of the whole fields (the distances between points are kept)
function Terrain:Rest()
    self.fields, self.order = {}, {}
end

-- What a leg costs when the grid can't say: straight (or round taboo
-- areas), past the reach
function Terrain:Far(a, b)
    local d = self.base and self.base:Dist(a, b) or Euclid(a, b)
    return TERRAIN_REACH + d * TERRAIN_FAR
end

function Terrain:Inside(p)
    return (self.base ~= nil and self.base:Inside(p)) or false
end

-- Is there no walk along the straight line a-b, cell to linked cell?
function Terrain:Blocked(a, b)
    if self.base and self.base:Blocked(a, b) then return true end
    return not self:Sight(a, b)
end

-- Can you walk the straight line from a to b (every cell it passes linked
-- to the next)? Points off the grid count as seeing everything.
function Terrain:Sight(a, b)
    local ax, ay = self:ToCell(a)
    local bx, by = self:ToCell(b)
    local cx, cy = math.floor(ax), math.floor(ay)
    local ex, ey = math.floor(bx), math.floor(by)
    if not HasLink(self:Code(cx, cy)) and not HasLink(self:Code(ex, ey)) then return true end
    local steps = math.ceil(math.max(math.abs(bx - ax), math.abs(by - ay)) * 2)
    for k = 1, steps do
        local t = k / steps
        local nx, ny = math.floor(ax + (bx - ax) * t), math.floor(ay + (by - ay) * t)
        if nx ~= cx or ny ~= cy then
            local dx, dy = nx - cx, ny - cy
            if math.abs(dx) > 1 or math.abs(dy) > 1 then return false end
            local dir
            for d = 1, 8 do if DX[d] == dx and DY[d] == dy then dir = d; break end end
            if not self:Linked(cx, cy, dir) then return false end
            cx, cy = nx, ny
        end
    end
    return true
end

-- Yards (weighted for water and steep ground) to walk from a to b.
-- A stop that Shortcut slid off its spot (p.node, a point the solver
-- prepared) is counted as its spot's walk, with the straight part changed:
-- working out a new field for every place a stop is tried at would take
-- minutes in a big zone.
function Terrain:Dist(a, b)
    local na, nb = a.node, b.node
    if na and (na[1] == a[1] and na[2] == a[2]) then na = nil end
    if nb and (nb[1] == b[1] and nb[2] == b[2]) then nb = nil end
    if na or nb then
        local A, B = na or a, nb or b
        local e = Euclid(a, b)
        return math.max(e, self:Dist(A, B) - Euclid(A, B) + e)
    end
    local ia, ax, ay, sa = self:Snap(a)
    local ib, bx, by, sb = self:Snap(b)
    if not ia or not ib then return self:Far(a, b) end
    if ia == ib then return Euclid(a, b) end
    local row = self.pair[ia]
    local d = row and row[ib]
    if d then return d + sa + sb end
    local dx, dy = (ax - bx) * self.cell, (ay - by) * self.cell
    if dx * dx + dy * dy > TERRAIN_REACH * TERRAIN_REACH then return self:Far(a, b) end
    -- a field from either end that already looked for the other: out of reach
    local done, interest = self.done, self.interest
    if (done[ia] and interest[ib] <= done[ia]) or (done[ib] and interest[ia] <= done[ib]) then
        return self:Far(a, b)
    end
    self:Field(done[ia] and ib or ia)
    row = self.pair[ia]
    d = row and row[ib]
    if not d then return self:Far(a, b) end
    return d + sa + sb
end

-- The points a leg from a to b bends at, in order (yards): along the cells
-- of the cheapest walk, straightened where the walk can go straight
function Terrain:Path(a, b)
    local ia, ax, ay = self:Snap(a)
    local ib, bx, by = self:Snap(b)
    if not ia or not ib or ia == ib then return self.base and self.base:Path(a, b) or {} end
    local f = self:Field(ib, ia)   -- out from b until it gets to a
    if not f[ia] then return self.base and self.base:Path(a, b) or {} end
    -- walk downhill from a to b over b's field
    local cells = { { ax, ay } }
    local gx, gy = ax, ay
    local guard = 10000
    while (gx ~= bx or gy ~= by) and guard > 0 do
        guard = guard - 1
        local here = f[gy * 4096 + gx]
        local best, bnx, bny = here, nil, nil
        for d = 1, 8 do
            if self:Linked(gx, gy, d) then
                local nx, ny = gx + DX[d], gy + DY[d]
                local v = f[ny * 4096 + nx]
                if v and v < best then best, bnx, bny = v, nx, ny end
            end
        end
        if not bnx then break end
        gx, gy = bnx, bny
        cells[#cells + 1] = { gx, gy }
    end
    -- straighten: keep a cell only where the line from the last kept point can't see past it
    local pts = {}
    for i, c in ipairs(cells) do
        local x, y = self:ToYards(c[1] + 0.5, c[2] + 0.5)
        pts[i] = { x, y }
    end
    pts[1] = { a[1], a[2] }
    pts[#pts + 1] = { b[1], b[2] }
    local out = {}
    local from = pts[1]
    local i = 2
    while i < #pts do
        if not self:Sight(from, pts[i + 1]) then
            out[#out + 1] = pts[i]
            from = pts[i]
        end
        i = i + 1
        Step(1)
    end
    return out
end
O.TerrainMeta = Terrain

-- Douglas-Peucker: the points of a line (flat { x, y, ... }) that keep it
-- within `tolerance` yards of where it was; first and last always kept
function O.Simplify(xy, tolerance)
    local n = math.floor(#xy / 2)
    if n <= 2 then return { unpack(xy) } end
    local keep = { [1] = true, [n] = true }
    local stack = { 1, n }
    while #stack > 0 do
        local j = table.remove(stack)
        local i = table.remove(stack)
        local a, b = { xy[2 * i - 1], xy[2 * i] }, { xy[2 * j - 1], xy[2 * j] }
        local far, at = 0, nil
        for k = i + 1, j - 1 do
            local d = O.SegDist(a, b, { xy[2 * k - 1], xy[2 * k] })
            if d > far then far, at = d, k end
        end
        if at and far > tolerance then
            keep[at] = true
            stack[#stack + 1] = i; stack[#stack + 1] = at
            stack[#stack + 1] = at; stack[#stack + 1] = j
        end
    end
    local out = {}
    for k = 1, n do
        if keep[k] then out[#out + 1] = xy[2 * k - 1]; out[#out + 1] = xy[2 * k] end
    end
    return out
end

-- The loop (stops in order) with the corners each blocked leg bends round
-- put in between; those carry bend = true
function O.Expand(stops)
    if not walls or #stops < 2 then return stops end
    local out = {}
    local n = #stops
    for i = 1, n do
        local a, b = stops[i], stops[i % n + 1]
        out[#out + 1] = a
        for _, v in ipairs(walls:Path(a, b)) do
            v.bend = true
            out[#out + 1] = v
        end
        Step(4)
    end
    return out
end

-- The length of a tour, back to the start
function O.Length(points, tour)
    local n = #tour
    if n < 2 then return 0 end
    local total = 0
    for i = 1, n do
        total = total + Dist(points[tour[i]], points[tour[i % n + 1]])
    end
    return total
end

-- Nodes near each other become one spot (Shortcut uses it, so the solver has
-- far fewer points to work with). Each group is the nodes within `radius` of
-- the first one not yet in a group; its spot is their middle, or that first
-- node if the middle would leave one further than `radius` away. So every node
-- is within `radius` of its spot. Returns the spots; each has .count (nodes in
-- it), .reach (yards to its furthest node) and .members (its nodes).
function O.Group(points, radius)
    local out = {}
    if not radius or radius <= 0 then
        for i, p in ipairs(points) do out[i] = { p[1], p[2], count = 1, reach = 0, members = { p } } end
        return out
    end
    local used = {}
    for i, p in ipairs(points) do
        if not used[i] then
            used[i] = true
            local group = { p }
            for j = i + 1, #points do
                if not used[j] and Euclid(p, points[j]) <= radius and not (walls and walls:Blocked(p, points[j])) then
                    used[j] = true
                    group[#group + 1] = points[j]
                end
            end
            Step(#points)
            local sx, sy = 0, 0
            for _, q in ipairs(group) do sx, sy = sx + q[1], sy + q[2] end
            local spot = { sx / #group, sy / #group }
            local function Reach(c)
                local r = 0
                for _, q in ipairs(group) do r = math.max(r, Euclid(c, q)) end
                return r
            end
            local reach = Reach(spot)
            local function Walled(c)
                if not walls then return false end
                if walls:Inside(c) then return true end
                for _, q in ipairs(group) do if walls:Blocked(c, q) then return true end end
                return false
            end
            if reach > radius or Walled(spot) then spot, reach = { p[1], p[2] }, Reach(p) end
            spot.count, spot.reach, spot.members = #group, reach, group
            out[#out + 1] = spot
        end
    end
    return out
end

-- Start with the closest unvisited node each time
local function Nearest(points)
    local n = #points
    local tour, used = { 1 }, { [1] = true }
    local cur = 1
    for _ = 2, n do
        local best, bestD = nil, math.huge
        local cp = points[cur]
        for j = 1, n do
            if not used[j] then
                local d = Dist(cp, points[j])
                if d < bestD then best, bestD = j, d end
            end
        end
        Step(n)
        used[best] = true
        tour[#tour + 1] = best
        cur = best
    end
    return tour
end

-- The k closest points to each point of the tour, nearest first. 2-opt and
-- Or-opt only try joining a point to these: the moves that shorten a loop
-- almost always join near neighbours, and it makes each pass about n * k
-- instead of n * n.
local NEAR = 10
local function Neighbours(points, tour, k)
    local near = {}
    for _, a in ipairs(tour) do
        local list, dist = {}, {}
        local pa = points[a]
        for _, b in ipairs(tour) do
            if b ~= a then
                local d = Dist(pa, points[b])
                local m = #list
                if m < k or d < dist[m] then
                    if m == k then list[m], dist[m] = nil, nil; m = m - 1 end
                    local at = m + 1
                    while at > 1 and dist[at - 1] > d do
                        list[at], dist[at] = list[at - 1], dist[at - 1]
                        at = at - 1
                    end
                    list[at], dist[at] = b, d
                end
            end
        end
        Step(#tour)
        near[a] = list
    end
    return near
end

-- Every change to the tour goes through Put, which keeps pos (point ->
-- position) up to date and, while `undo` is a table, notes what was there
-- so a shake that didn't help can be taken back
local undo
local function Put(tour, pos, i, v)
    if undo then
        undo[#undo + 1] = i
        undo[#undo + 1] = tour[i]
    end
    tour[i] = v
    pos[v] = i
end

-- Turn round the stretch of the loop from position s, len places long
-- (going round past the end)
local function Reverse(tour, pos, s, len)
    local n = #tour
    for k = 0, math.floor(len / 2) - 1 do
        local i, j = (s + k - 1) % n + 1, (s + len - 2 - k) % n + 1
        local ti, tj = tour[i], tour[j]
        Put(tour, pos, i, tj)
        Put(tour, pos, j, ti)
    end
end

-- The legs at positions p (tour[p] -> next) and q become tour[p] -> tour[q]
-- and next(p) -> next(q): turn round whichever side of the loop is shorter
local function Swap(tour, pos, p, q)
    local n = #tour
    local len = (q - p) % n            -- from p + 1 to q
    if len <= n - len then
        Reverse(tour, pos, p % n + 1, len)
    else
        Reverse(tour, pos, q % n + 1, n - len)
    end
end

-- Tries the moves that start at point a. Returns the points whose legs
-- changed (to look at again) and the yards saved, or nil if nothing got
-- shorter.
--   2-opt: where a leg from a and another leg cross (a-b ... c-d), reconnect
--   them as a-c and b-d by turning the stretch between round.
--   Or-opt: move the run of 1 to 3 nodes starting or ending at a to the place
--   next to a near neighbour of either end where it costs least (either way
--   round).
local function TryPoint(points, tour, pos, near, a)
    local n = #tour
    local A = points[a]
    local i = pos[a]
    for side = 1, 2 do
        local p = side == 1 and i or (i - 2) % n + 1
        local x1, x2 = tour[p], tour[p % n + 1]
        local other = side == 1 and x2 or x1
        local leg = Dist(A, points[other])
        for _, c in ipairs(near[a]) do
            local C = points[c]
            local ac = Dist(A, C)
            if ac >= leg - EPS then break end
            local q = pos[c]
            local y = side == 1 and tour[q % n + 1] or tour[(q - 2) % n + 1]
            if c ~= other and y ~= a then
                local Y = points[y]
                local delta = ac + Dist(points[other], Y) - leg - Dist(C, Y)
                if delta < -EPS then
                    if side == 1 then
                        Swap(tour, pos, p, q)                  -- a-c, x2-y
                    else
                        Swap(tour, pos, pos[y], p)             -- y-x1, c-a
                    end
                    return { a, other, c, y }, -delta
                end
            end
        end
    end
    if n < 6 then return nil end
    for len = 1, 3 do
        for back = 0, len - 1, math.max(1, len - 1) do
            local first = (i - back - 1) % n + 1
            local function At(k) return tour[(first + k - 2) % n + 1] end   -- k-th of the run
            local inRun = {}
            for k = 1, len do inRun[At(k)] = true end
            local s1, sL = At(1), At(len)
            local prev, nxt = tour[(first - 2) % n + 1], At(len + 1)
            local P, S1, SL, N = points[prev], points[s1], points[sL], points[nxt]
            local gain = Dist(P, S1) + Dist(SL, N) - Dist(P, N)
            if gain > EPS then
                local bestCost, bestU, bestFlip = gain - EPS, nil, false
                for e = 1, 2 do
                    local S = e == 1 and S1 or SL
                    for _, c in ipairs(near[e == 1 and s1 or sL]) do
                        if Dist(S, points[c]) >= gain then break end
                        if not inRun[c] then
                            local k = pos[c]
                            -- the legs c -> next and before -> c, if outside the run
                            for w = 1, 2 do
                                local u = tour[w == 1 and k or (k - 2) % n + 1]
                                local v = tour[pos[u] % n + 1]
                                if not inRun[u] and not inRun[v] then
                                    local U, V = points[u], points[v]
                                    local uv = Dist(U, V)
                                    local c1 = Dist(U, S1) + Dist(SL, V) - uv
                                    local c2 = Dist(U, SL) + Dist(S1, V) - uv
                                    if c1 < bestCost then bestCost, bestU, bestFlip = c1, u, false end
                                    if c2 < bestCost then bestCost, bestU, bestFlip = c2, u, true end
                                end
                            end
                        end
                    end
                end
                if bestU then
                    local run = {}
                    for k = 1, len do run[k] = At(bestFlip and len - k + 1 or k) end
                    local out = {}
                    for k = 1, n do
                        local t = tour[k]
                        if not inRun[t] then
                            out[#out + 1] = t
                            if t == bestU then
                                for r = 1, len do out[#out + 1] = run[r] end
                            end
                        end
                    end
                    local v = tour[pos[bestU] % n + 1]
                    for k = 1, n do
                        if tour[k] ~= out[k] then Put(tour, pos, k, out[k]) end
                    end
                    return { prev, nxt, s1, sL, bestU, v }, gain - bestCost
                end
            end
        end
    end
    return nil
end

-- Keep trying the points in `start` (and the ends of every leg that changes)
-- until no move makes the loop shorter. Returns the yards saved.
local function Settle(points, tour, pos, near, start)
    local queue, queued = {}, {}
    local head, tail = 1, 0
    local function Add(t)
        if not queued[t] then
            queued[t] = true
            tail = tail + 1
            queue[tail] = t
        end
    end
    for _, t in ipairs(start) do Add(t) end
    local saved = 0
    while head <= tail do
        local a = queue[head]
        queue[head] = nil
        head = head + 1
        queued[a] = nil
        local touched, gain = TryPoint(points, tour, pos, near, a)
        Step(NEAR * 4)
        if touched then
            saved = saved + gain
            for _, t in ipairs(touched) do Add(t) end
        end
    end
    return saved
end

-- 2-opt and Or-opt until neither finds anything shorter. Then shake it up
-- many times (two short stretches next to each other change places, then it
-- settles again) and keep each shake that comes out shorter: this gets out of
-- loops that no single move can shorten.
local SHAKES = 2       -- per point
local function Improve(points, tour)
    local n = #tour
    if n <= 3 then return tour end
    local near = Neighbours(points, tour, math.min(NEAR, n - 1))
    local pos = {}
    for i, k in ipairs(tour) do pos[k] = i end
    Settle(points, tour, pos, near, tour)
    if n < 8 then return tour end
    local seed = 12345
    local function Random(m)               -- the same every time, 1 to m
        seed = (seed * 16807) % 2147483647
        return seed % m + 1
    end
    local function At(k) return tour[(k - 1) % n + 1] end
    local maxRun = math.max(1, math.min(30, math.floor(n / 4)))
    for _ = 1, SHAKES * n do
        local l1, l2 = Random(maxRun), Random(maxRun)
        local p = Random(n)
        -- the l1 after tour[p] and the l2 after those change places:
        -- p, A1..Al1, B1..Bl2, q  becomes  p, B1..Bl2, A1..Al1, q
        local P, A1, Al = points[At(p)], points[At(p + 1)], points[At(p + l1)]
        local B1, Bl, Q = points[At(p + l1 + 1)], points[At(p + l1 + l2)], points[At(p + l1 + l2 + 1)]
        local added = Dist(P, B1) + Dist(Bl, A1) + Dist(Al, Q)
            - Dist(P, A1) - Dist(Al, B1) - Dist(Bl, Q)
        undo = {}
        local run = {}
        for k = 1, l1 + l2 do run[k] = At(p + k) end
        for k = 1, l1 + l2 do
            Put(tour, pos, (p + k - 1) % n + 1, k <= l2 and run[l1 + k] or run[k - l2])
        end
        local ends = {}
        for _, k in ipairs({ p, p + 1, p + l2, p + l2 + 1, p + l1 + l2, p + l1 + l2 + 1 }) do
            ends[#ends + 1] = At(k)
        end
        local gain = Settle(points, tour, pos, near, ends)
        if gain - added <= EPS then
            -- no shorter: take it all back, last change first
            for k = #undo - 1, 1, -2 do
                tour[undo[k]] = undo[k + 1]
                pos[undo[k + 1]] = undo[k]
            end
        end
        undo = nil
        Step(l1 + l2)
    end
    return tour
end

-- The shortest loop it can find through the points. Returns the tour.
function O.Solve(points)
    local n = #points
    if walls and walls.Prepare then walls:Prepare(points) end
    local tour = {}
    if n <= 3 then
        for i = 1, n do tour[i] = i end
        return tour
    end
    return Improve(points, Nearest(points))
end

-- The point of the segment a-b closest to c
local function Closest(a, b, c)
    local dx, dy = b[1] - a[1], b[2] - a[2]
    local len2 = dx * dx + dy * dy
    if len2 < EPS then return { a[1], a[2] } end
    local t = ((c[1] - a[1]) * dx + (c[2] - a[2]) * dy) / len2
    t = t < 0 and 0 or (t > 1 and 1 or t)
    return { a[1] + t * dx, a[2] + t * dy }
end
O.Closest = Closest

-- How far c is from the segment a-b
function O.SegDist(a, b, c) return Euclid(c, Closest(a, b, c)) end

-- Can a stop at p stand for node c: outside the taboo areas, with nothing
-- between it and c?
local function Clear(p, c)
    return not walls or not (walls:Inside(p) or walls:Blocked(p, c))
end

-- Where to walk past node c, coming from a and going on to b, when you only
-- need to get within `radius` of it: the spot that far from c with the
-- shortest a -> spot -> b. On the straight line a-b if that passes close enough.
function O.Place(a, b, c, radius)
    local q = Closest(a, b, c)
    local d = Euclid(q, c)
    q.node = c   -- walks are counted from c (see Terrain:Dist)
    if d <= radius and Clear(q, c) then return q end
    local function At(t)
        return { c[1] + radius * math.cos(t), c[2] + radius * math.sin(t), node = c }
    end
    local function Cost(t)
        local p = At(t)
        if not Clear(p, c) then return HUGE end
        return Dist(a, p) + Dist(p, b)
    end
    -- search the half of the circle facing the line (golden section)
    local t0 = math.atan2(q[2] - c[2], q[1] - c[1])
    local lo, hi = t0 - math.pi / 2, t0 + math.pi / 2
    local g = (sqrt(5) - 1) / 2
    local x1, x2 = hi - g * (hi - lo), lo + g * (hi - lo)
    local f1, f2 = Cost(x1), Cost(x2)
    for _ = 1, 24 do
        if f1 < f2 then
            hi, x2, f2 = x2, x1, f1
            x1 = hi - g * (hi - lo)
            f1 = Cost(x1)
        else
            lo, x1, f1 = x1, x2, f2
            x2 = lo + g * (hi - lo)
            f2 = Cost(x2)
        end
    end
    local best = f1 < f2 and x1 or x2
    if Cost(t0) <= Cost(best) then best = t0 end
    if Cost(best) == HUGE then return { c[1], c[2], node = c } end   -- nowhere clear on the circle: the node itself
    return At(best)
end

-- The route only has to pass within `radius` yards of each node (you can see
-- it on the minimap from there with Find Herbs or Find Minerals). Groups the
-- nodes within half of it (O.Group), then starts from the loop through the
-- groups, slides each stop towards the line between its neighbours (never so
-- far from its group that a node in it is more than `radius` away: a lone node
-- gets all of it), finds the best order again, and drops
-- stops that end up on a straight line. Grouping first makes routes about a
-- quarter shorter on clustered nodes, and the work several times quicker.
-- Returns the stops in loop order, { x, y }.
function O.Shortcut(nodes, radius)
    if radius and radius > 0 then
        local groups = O.Group(nodes, radius / 2)
        nodes = (#groups >= 2 or #nodes < 2) and groups or O.Group(nodes, 0)   -- a loop needs 2 stops
    end
    local tour = O.Solve(nodes)
    local stops = {}
    for i, k in ipairs(tour) do stops[i] = { nodes[k][1], nodes[k][2], node = nodes[k] } end
    if not radius or radius <= 0 or #stops < 3 then return stops end
    for _ = 1, 4 do
        local n = #stops
        local order = {}
        for i = 1, n do order[i] = i end
        for _ = 1, 40 do
            local moved = 0
            for i = 1, n do
                local a, s, b = stops[order[i == 1 and n or i - 1]], stops[order[i]], stops[order[i % n + 1]]
                local before = Dist(a, s) + Dist(s, b)
                local p = O.Place(a, b, s.node, radius - (s.node.reach or 0))
                if Dist(a, p) + Dist(p, b) < before - EPS then
                    moved = math.max(moved, Euclid(p, s))
                    s[1], s[2] = p[1], p[2]
                end
            end
            Step(n * 8)
            if moved < 0.1 then break end
        end
        local again = {}
        for i = 1, n do again[i] = stops[order[i]] end
        stops = again
        for i = 1, n do order[i] = i end
        local before = O.Length(stops, order)
        Improve(stops, order)
        local reordered = {}
        for i = 1, n do reordered[i] = stops[order[i]] end
        stops = reordered
        if O.Length(stops, order) > before - 0.1 then break end
    end
    -- stops on the straight line between their neighbours aren't needed
    local i = 1
    while i <= #stops and #stops > 2 do
        local n = #stops
        local a, b = stops[i == 1 and n or i - 1], stops[i % n + 1]
        if O.SegDist(a, b, stops[i]) < 0.3 then
            table.remove(stops, i)
        else
            i = i + 1
        end
    end
    return stops
end

---------------------------------------------------------------------------
-- Timed runs (since 1.15.0): the busiest loop no longer than maxLen yards.
-- The nodes are grouped as Shortcut groups them (radius / 2). A few busy
-- seeds are picked (the most nodes within maxLen / 2pi, the radius of a
-- circle that long round, spread at least that far apart). From each, a loop
-- grows by cheapest insertion, each time taking the group that brings the
-- most nodes per extra yard while the loop still fits; then the loop is
-- solved again (shorter) and grows on, up to GROW_ROUNDS times. The seed
-- whose loop holds the most nodes wins. Returns its nodes (a subset of
-- `nodes`, the same tables), how many and the loop's length through the
-- groups. All of them if the whole loop fits.
---------------------------------------------------------------------------
O.BUDGET_SEEDS = 8
local GROW_ROUNDS = 3

local function Grow(spots, seed, maxLen)
    local n = #spots
    local reach = maxLen / 2
    local s0 = spots[seed]
    local nxt = { [seed] = seed }
    local inTour = { [seed] = true }
    local length, total, size = 0, s0.count, 1
    -- each candidate's cheapest place: after spot bestU[c], adding bestC[c] yards
    local cands, bestU, bestC = {}, {}, {}
    local function Full(c)
        local p = spots[c]
        local u, bc, bu = seed, math.huge, seed
        repeat
            local v = nxt[u]
            local cost = Dist(spots[u], p) + Dist(p, spots[v]) - Dist(spots[u], spots[v])
            if cost < bc then bc, bu = cost, u end
            u = v
        until u == seed
        bestU[c], bestC[c] = bu, bc
        Step(size)
    end
    for c = 1, n do
        if c ~= seed and Euclid(s0, spots[c]) <= reach then
            cands[#cands + 1] = c
            Full(c)
        end
    end
    Step(n)
    for round = 1, GROW_ROUNDS do
        local added = 0
        while true do
            local pick, ratio = nil, -1
            for _, c in ipairs(cands) do
                if not inTour[c] and length + bestC[c] <= maxLen then
                    local r = spots[c].count / (bestC[c] + 1)
                    if r > ratio then pick, ratio = c, r end
                end
            end
            Step(#cands)
            if not pick then break end
            local u = bestU[pick]
            local v = nxt[u]
            nxt[u], nxt[pick] = pick, v
            inTour[pick] = true
            length = length + bestC[pick]
            total = total + spots[pick].count
            size = size + 1
            added = added + 1
            local P = spots[pick]
            for _, c in ipairs(cands) do
                if not inTour[c] then
                    if bestU[c] == u then
                        Full(c)   -- its best leg is gone
                    else
                        local q = spots[c]
                        local c1 = Dist(spots[u], q) + Dist(q, P) - Dist(spots[u], P)
                        local c2 = Dist(P, q) + Dist(q, spots[v]) - Dist(P, spots[v])
                        if c1 < bestC[c] then bestU[c], bestC[c] = u, c1 end
                        if c2 < bestC[c] then bestU[c], bestC[c] = pick, c2 end
                    end
                end
            end
            Step(#cands * 2)
        end
        if added == 0 or round == GROW_ROUNDS or size < 4 then break end
        -- find the best order for what's in, then grow on from the shorter loop
        local list, back = {}, {}
        local u = seed
        repeat list[#list + 1] = spots[u]; back[#list] = u; u = nxt[u] until u == seed
        local tour = O.Solve(list)
        local newLen = O.Length(list, tour)
        if newLen >= length - 1 then break end
        length = newLen
        nxt = {}
        for i = 1, #tour do nxt[back[tour[i]]] = back[tour[i % #tour + 1]] end
        seed = back[tour[1]]
        size = #tour
        for _, c in ipairs(cands) do if not inTour[c] then Full(c) end end
    end
    local chosen = {}
    for c in pairs(inTour) do chosen[#chosen + 1] = c end
    table.sort(chosen)
    return chosen, total, length
end

function O.Budget(nodes, maxLen, radius)
    if #nodes < 2 or not maxLen or maxLen <= 0 then return nodes, #nodes, 0 end
    local spots = O.Group(nodes, (radius or 0) > 0 and radius / 2 or 0)
    local n = #spots
    -- busiest seeds: nodes within a circle maxLen round
    local R = maxLen / (2 * math.pi)
    local busy = {}
    for i = 1, n do
        local c = 0
        for j = 1, n do
            if Euclid(spots[i], spots[j]) <= R then c = c + spots[j].count end
        end
        busy[i] = c
        Step(n)
    end
    local order = {}
    for i = 1, n do order[i] = i end
    table.sort(order, function(a, b) if busy[a] ~= busy[b] then return busy[a] > busy[b] end return a < b end)
    local seeds = {}
    for _, i in ipairs(order) do
        local apart = true
        for _, s in ipairs(seeds) do
            if Euclid(spots[i], spots[s]) < R then apart = false break end
        end
        if apart then seeds[#seeds + 1] = i end
        if #seeds >= O.BUDGET_SEEDS then break end
    end
    local best, bestTotal, bestLen
    for _, seed in ipairs(seeds) do
        local chosen, total, len = Grow(spots, seed, maxLen)
        if not best or total > bestTotal or (total == bestTotal and len < bestLen) then
            best, bestTotal, bestLen = chosen, total, len
        end
    end
    local out = {}
    for _, i in ipairs(best) do
        for _, p in ipairs(spots[i].members) do out[#out + 1] = p end
    end
    return out, #out, bestLen
end

-- Where a new point costs least to add to a tour: it goes after tour[at].
-- Returns at and the yards it adds.
function O.BestInsert(points, tour, p)
    local n = #tour
    if n == 0 then return 0, 0 end
    if n == 1 then return 1, 2 * Dist(points[tour[1]], p) end
    local bestAt, bestCost = 1, math.huge
    for k = 1, n do
        local U, V = points[tour[k]], points[tour[k % n + 1]]
        local c = Dist(U, p) + Dist(p, V) - Dist(U, V)
        if c < bestCost then bestAt, bestCost = k, c end
    end
    return bestAt, bestCost
end

return O
