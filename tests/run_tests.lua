-- GatherPath Forever tests. Run from the repo root: lua5.1 tests/run.lua

local function STEP(name) LOG[#LOG + 1] = "STEP " .. name end
local function check(cond, msg) if not cond then error(msg or "check failed", 2) end end
local function near(a, b, eps) return math.abs(a - b) <= (eps or 1e-6) end
local function logHas(text)
    for i = #LOG, 1, -1 do if LOG[i]:find(text, 1, true) then return true end end
    return false
end

---------------------------------------------------------------------------
STEP("route solver")
local O = loadfile("Optimize.lua")("GatherPathForever", {})
math.randomseed(7)
local function perms(a, n, f)
    if n == 0 then f(a) return end
    for i = 1, n do a[n], a[i] = a[i], a[n]; perms(a, n - 1, f); a[n], a[i] = a[i], a[n] end
end
local function isTour(t, n)
    if #t ~= n then return false end
    local seen = {}
    for _, v in ipairs(t) do if seen[v] or v < 1 or v > n then return false end seen[v] = true end
    return true
end
for _ = 1, 25 do
    local pts = {}
    for i = 1, 8 do pts[i] = { math.random() * 1000, math.random() * 700 } end
    local tour = O.Solve(pts)
    check(isTour(tour, 8), "the tour visits every node once")
    local best = math.huge
    local rest = { 2, 3, 4, 5, 6, 7, 8 }
    perms(rest, 7, function(p)
        local t = { 1 }
        for i = 1, 7 do t[i + 1] = p[i] end
        best = math.min(best, O.Length(pts, t))
    end)
    check(O.Length(pts, tour) <= best * 1.02, "8 nodes: within 2% of the shortest loop")
end
do
    -- a ring of nodes, shuffled: the answer is the ring
    local pts = {}
    for i = 1, 40 do
        local a = (i / 40) * 2 * math.pi
        pts[i] = { 500 + 300 * math.cos(a), 500 + 300 * math.sin(a) }
    end
    for i = #pts, 2, -1 do local j = math.random(i); pts[i], pts[j] = pts[j], pts[i] end
    local tour = O.Solve(pts)
    check(isTour(tour, 40))
    local ring = 40 * 2 * 300 * math.sin(math.pi / 40)
    check(near(O.Length(pts, tour), ring, 0.01), "a shuffled ring comes back as the ring")
    -- bigger sets still come back whole
    local big = {}
    for i = 1, 250 do big[i] = { math.random() * 2000, math.random() * 1500 } end
    check(isTour(O.Solve(big), 250), "250 nodes")
    check(#O.Solve({}) == 0 and #O.Solve({ { 1, 1 } }) == 1, "0 and 1 nodes")
end
do
    -- every size from 2 up comes back whole
    for n = 2, 30 do
        local pts = {}
        for i = 1, n do pts[i] = { math.random() * 500, math.random() * 500 } end
        check(isTour(O.Solve(pts), n), n .. " nodes come back whole")
    end
    -- quick: on 600 nodes the old solver handed the frame back 1816 times
    local pts = {}
    for i = 1, 600 do pts[i] = { math.random() * 2000, math.random() * 1500 } end
    local pauses = 0
    O.Pause = function() pauses = pauses + 1 end
    local tour = O.Solve(pts)
    O.Pause = function() end
    check(isTour(tour, 600), "600 nodes")
    check(pauses < 700, "600 nodes take well under half the work they used to (" .. pauses .. ")")
    -- and no longer than untangling every crossing the slow way
    pts = {}
    for i = 1, 250 do pts[i] = { math.random() * 2000, math.random() * 1500 } end
    tour = O.Solve(pts)
    local plain = {}
    for i = 1, #pts do plain[i] = i end
    local better = true
    while better do
        better = false
        for i = 1, #plain - 2 do
            for j = i + 2, #plain do
                if not (i == 1 and j == #plain) then
                    local a, b = pts[plain[i]], pts[plain[i + 1]]
                    local c, d = pts[plain[j]], pts[plain[j % #plain + 1]]
                    if O.Dist(a, c) + O.Dist(b, d) < O.Dist(a, b) + O.Dist(c, d) - 1e-6 then
                        local x, y = i + 1, j
                        while x < y do plain[x], plain[y] = plain[y], plain[x]; x, y = x + 1, y - 1 end
                        better = true
                    end
                end
            end
        end
    end
    -- (0.891 now; 0.906 without the shakes, 0.910 keeping shakes that didn't help)
    check(O.Length(pts, tour) < O.Length(pts, plain) * 0.90, "a tenth shorter than untangling every crossing")
    -- the same nodes give the same route every time
    local again = O.Solve(pts)
    local same = true
    for i = 1, #pts do same = same and again[i] == tour[i] end
    check(same, "the same route every time")
end
do
    local g = O.Group({ { 0, 0 }, { 10, 0 }, { 20, 0 }, { 200, 0 } }, 12)
    check(#g == 3, "nodes within 12 yards of the first group together (not a whole chain)")
    check(near(g[1][1], 5) and g[1].count == 2 and near(g[1].reach, 5), "in the middle of them")
    check(g[3].count == 1 and g[3].reach == 0, "a lone node is its own spot")
    g = O.Group({ { 0, 0 }, { 10, 0 }, { 10, 0 }, { 10, 0 }, { -10, 0 } }, 10)
    check(#g == 1 and g[1].reach <= 10, "never leaves a node further than the radius from its spot")
    check(#O.Group({ { 0, 0 }, { 10, 0 } }, 0) == 2, "radius 0 keeps every node")
    local pts = { { 0, 0 }, { 100, 0 }, { 100, 100 }, { 0, 100 } }
    local at, cost = O.BestInsert(pts, { 1, 2, 3, 4 }, { 50, -10 })
    check(at == 1 and cost > 0 and cost < 5, "a new node goes in the leg it's beside")
end
do
    -- passing within a distance of each node
    local function covered(nodes, stops, r)
        for _, c in ipairs(nodes) do
            local best = math.huge
            for i = 1, #stops do
                best = math.min(best, O.SegDist(stops[i], stops[i % #stops + 1], c))
            end
            if best > r + 0.5 then return false end
        end
        return true
    end
    local function loopLength(stops)
        local t = {}
        for i = 1, #stops do t[i] = i end
        return O.Length(stops, t)
    end
    local p = O.Place({ 0, 0 }, { 100, 0 }, { 50, 30 }, 40)
    check(near(p[1], 50) and near(p[2], 0), "a line that passes close enough is walked straight")
    p = O.Place({ 0, 0 }, { 100, 0 }, { 50, 100 }, 40)
    check(near(p[1], 50, 0.01) and near(p[2], 60, 0.01), "else the closest spot on the circle")
    check(near(O.SegDist({ 0, 0 }, { 10, 0 }, { 20, 0 }), 10) and near(O.SegDist({ 0, 0 }, { 10, 0 }, { 5, 3 }), 3))
    -- a square of nodes 200 apart, 40 yards: each corner cut
    local sq = { { 0, 0 }, { 200, 0 }, { 200, 200 }, { 0, 200 } }
    local stops = O.Shortcut(sq, 40)
    check(#stops == 4 and covered(sq, stops, 40), "every node still within reach")
    check(near(loopLength(stops), 4 * (200 - 80 / math.sqrt(2)), 1), "each corner cut 40 yards in")
    check(near(loopLength(O.Shortcut(sq, 0)), 800, 0.01), "off: right up to every node")
    -- a zigzag along a line: one straight run instead
    local zig = {}
    for i = 0, 10 do zig[#zig + 1] = { i * 50, (i % 2 == 0) and 0 or 60 } end
    stops = O.Shortcut(zig, 40)
    check(covered(zig, stops, 40), "zigzag covered")
    check(#stops < #zig, "stops on a straight line are dropped")
    check(loopLength(stops) < O.Length(zig, O.Solve(zig)) * 0.9, "and it's shorter")
    -- random fields: always covered, never longer
    for _ = 1, 15 do
        local f = {}
        for i = 1, 60 do f[i] = { math.random() * 1200, math.random() * 900 } end
        local full = O.Length(f, O.Solve(f))
        for _, r in ipairs({ 20, 50, 120 }) do
            local s2 = O.Shortcut(f, r)
            check(#s2 >= 2 and covered(f, s2, r), "random nodes covered at " .. r)
            -- clustered too (herbs grow in patches)
            local patch = {}
            for c = 1, 15 do
                local cx, cy = math.random() * 1200, math.random() * 900
                for _ = 1, 4 do patch[#patch + 1] = { cx + math.random() * 30, cy + math.random() * 30 } end
            end
            check(covered(patch, O.Shortcut(patch, r), r), "patches covered at " .. r)
            check(loopLength(s2) <= full + 0.01, "never longer than going to every node")
        end
    end
    check(#O.Shortcut({ { 0, 0 }, { 10, 0 } }, 50) == 2, "two nodes stay two stops")
    -- patches of nodes: one stop each, and the route only comes within reach of them
    local patches = {}
    for c = 0, 4 do
        for k = 0, 4 do patches[#patches + 1] = { c * 400 + (k % 2) * 12, (c % 2) * 300 + math.floor(k / 2) * 12 } end
    end
    local ps = O.Shortcut(patches, 60)
    check(#ps <= 5 and covered(patches, ps, 60), "a patch of nodes is one stop")
    check(loopLength(ps) < O.Length(patches, O.Solve(patches)) - 300, "and cuts the corners")
end

---------------------------------------------------------------------------
STEP("timed runs in the solver")
do
    local function Loop(ps)
        local t, n = 0, #ps
        for i = 1, n do t = t + O.Euclid(ps[i], ps[i % n + 1]) end
        return t
    end
    -- a busy patch (30 nodes in 120 x 120 yards) far from 30 nodes spread over 2000 x 2000
    local rnd = 12345
    local function R() rnd = (rnd * 1103515245 + 12345) % 2147483648; return rnd / 2147483648 end
    local pts, busy = {}, {}
    for i = 1, 30 do local p = { 3000 + R() * 120, 3000 + R() * 120 }; pts[#pts + 1] = p; busy[p] = true end
    for i = 1, 30 do pts[#pts + 1] = { R() * 2000, R() * 2000 } end
    local groups = O.Group(pts, 50)
    local members = 0
    for _, g in ipairs(groups) do members = members + #g.members; check(#g.members == g.count) end
    check(members == #pts, "every node is in one group's members")
    -- 800 yards: room for the patch, nothing like the whole field
    local sub, k, len = O.Budget(pts, 800, 0)
    check(k == #sub and k >= 25, "most of the busy patch fits")
    local inPatch = 0
    for _, p in ipairs(sub) do if busy[p] then inPatch = inPatch + 1 end end
    check(inPatch == k, "only nodes from the busy patch")
    check(len <= 800, "the loop fits the time")
    local solved = {}
    for i, p in ipairs(sub) do solved[i] = p end
    local t = O.Solve(solved)
    check(O.Length(solved, t) <= 800 + 1e-6, "and so does the solved loop")
    -- on a spread field too, every budget's nodes make a loop that fits it
    local spread = {}
    for i = 1, 120 do spread[i] = { R() * 1500, R() * 1500 } end
    for _, L in ipairs({ 300, 600, 1200, 2400 }) do
        local s1, k1, l1 = O.Budget(spread, L, 0)
        local idx = {}
        for i = 1, #s1 do idx[i] = i end
        check(l1 <= L and k1 >= 3, L .. " yards: fits")
        check(O.Length(s1, O.Solve(s1)) <= l1 + 1e-6, "its length is the loop's (" .. L .. ")")
    end
    local sub2 = O.Budget(pts, 800, 0)
    check(#sub2 == #sub, "the same nodes every time")
    -- with passes within
    local subS = O.Budget(pts, 400, 100)
    local stops = O.Shortcut(subS, 100)
    check(#subS >= 25 and Loop(stops) <= 400, "passes within: the patch in a short loop")
    -- the whole field fits a big budget
    local all, n = O.Budget(pts, 1e7, 0)
    check(n == #pts and all[1], "a long enough time takes every node")
    -- more time, more nodes
    local _, kSmall = O.Budget(pts, 300, 0)
    local _, kBig = O.Budget(pts, 3000, 0)
    check(kSmall < k and k <= kBig, "more time takes in more nodes")
    check(#O.Budget({ { 0, 0 } }, 100, 0) == 1, "one node: nothing to do")
    -- worth the ride: 6 nodes together 150 yards off beat 6 singles strung out close by
    local fieldA, far = {}, {}
    for i = 1, 12 do fieldA[#fieldA + 1] = { (i % 4) * 3, math.floor(i / 4) * 3 } end
    for i = 1, 6 do local p = { 150 + (i % 3) * 3, (i % 2) * 3 }; fieldA[#fieldA + 1] = p; far[p] = true end
    for i = 1, 6 do fieldA[#fieldA + 1] = { -5, -60 * i } end
    O.BUDGET_SEEDS = 1   -- grown from the busiest patch only
    local subA = O.Budget(fieldA, 330, 40)
    O.BUDGET_SEEDS = 8
    local got = 0
    for _, p in ipairs(subA) do if far[p] then got = got + 1 end end
    check(got == 6 and #subA >= 18, "the most nodes per yard ridden, not just the nearest")
    -- the busiest patch is found even when it's listed last among many
    local patches = {}
    for pi = 1, 12 do
        local size = pi == 12 and 15 or 3
        for i = 1, size do patches[#patches + 1] = { pi * 1000 + (i % 4) * 5, (i % 3) * 5 } end
    end
    local _, kP = O.Budget(patches, 200, 0)
    check(kP == 15, "the busiest of a dozen patches")
end

---------------------------------------------------------------------------
STEP("taboo areas in the solver")
do
    -- a tall block in the middle of a 1000 x 1000 field
    local block = { 450, -10, 550, -10, 550, 900, 450, 900 }
    local W = O.Walls({ block })
    check(W and #W.verts == 4, "its four corners to go round")
    check(O.Walls({}) == nil and O.Walls({ { 0, 0, 1, 1 } }) == nil, "no areas (or one with 2 corners): no walls")
    check(W:Inside({ 500, 500 }) and not W:Inside({ 400, 500 }), "inside and outside")
    check(W:Blocked({ 100, 500 }, { 900, 500 }) and not W:Blocked({ 100, 950 }, { 900, 950 }), "a line through it is blocked")
    check(not W:Blocked({ 100, 500 }, { 300, 500 }), "a line beside it isn't")
    -- round the top: (100,500) -> (447,903) -> (553,903) -> (900,500)
    local d = W:Dist({ 100, 500 }, { 900, 500 })
    local over = 2 * math.sqrt(347 ^ 2 + 403 ^ 2) + 106
    check(near(d, over, 0.01), "the way round is the distance (" .. d .. ")")
    local path = W:Path({ 100, 500 }, { 900, 500 })
    check(#path == 2 and near(path[1][1], 450 - O.WALL_MARGIN) and near(path[1][2], 900 + O.WALL_MARGIN)
        and near(path[2][1], 550 + O.WALL_MARGIN), "bending round the two top corners, a little out from them")
    check(#W:Path({ 100, 950 }, { 900, 950 }) == 0, "no bends on a clear line")
    -- a U: from inside its pocket out under it goes up, over an arm and down
    local U = { 300, 200, 700, 200, 700, 1000, 600, 1000, 600, 300, 400, 300, 400, 1000, 300, 1000 }
    local WU = O.Walls({ U })
    check(not WU:Inside({ 500, 600 }) and WU:Inside({ 350, 600 }), "the pocket isn't inside, the arm is")
    local up = WU:Path({ 500, 600 }, { 500, 100 })
    check(#up == 3 and up[1][2] > 1000 and up[3][2] < 200, "out of the pocket and round an arm")
    check(near(WU:Dist({ 500, 600 }, { 500, 100 }), WU:Dist({ 500, 100 }, { 500, 600 })), "the same both ways")
    check(O.SelfCrossing({ 0, 0, 10, 10, 10, 0, 0, 10 }) and not O.SelfCrossing(U), "edges that cross are found")
    -- random fields round the block, every way: no leg goes through it
    local function covered(nodes, stops, r)
        for _, c in ipairs(nodes) do
            local best = math.huge
            for i = 1, #stops do best = math.min(best, O.SegDist(stops[i], stops[i % #stops + 1], c)) end
            if best > r + 0.5 then return false end
        end
        return true
    end
    local function blockedLegs(stops, w)
        local bad = 0
        for i = 1, #stops do if w:Blocked(stops[i], stops[i % #stops + 1]) then bad = bad + 1 end end
        return bad
    end
    for _, r in ipairs({ 0, 60 }) do
        for _ = 1, 4 do
            local pts = {}
            while #pts < 80 do
                local q = { math.random() * 1000, math.random() * 1000 }
                if not W:Inside(q) then pts[#pts + 1] = q end
            end
            O.SetWalls(W)
            local stops = O.Expand(O.Shortcut(pts, r))
            O.SetWalls(nil)
            check(blockedLegs(stops, W) == 0, "no leg crosses the area (passes within " .. r .. ")")
            local bends, inside = 0, 0
            for _, st in ipairs(stops) do
                if st.bend then bends = bends + 1 end
                if W:Inside(st) then inside = inside + 1 end
            end
            check(bends > 0 and inside == 0, "it bends round, and no stop is in it")
            if r == 0 then check(#stops - bends == 80, "every node is still a stop") end
            if r > 0 then check(covered(pts, stops, r), "every node is still passed within reach") end
            -- without the area the same nodes go straight through
            check(blockedLegs(O.Shortcut(pts, r), W) > 0, "(which they would without it)")
        end
    end
    check(O.GetWalls() == nil and O.Dist({ 0, 0 }, { 3, 4 }) == 5, "walls off again: straight lines")
    -- a stop that passes within reach never stands behind the area from its node
    O.SetWalls(W)
    local spot = O.Place({ 400, 500 }, { 400, 600 }, { 560, 550 }, 120)
    O.SetWalls(nil)
    check(not W:Inside(spot) and not W:Blocked(spot, { 560, 550 }), "the stop stays on the node's side")
end

---------------------------------------------------------------------------
STEP("trails in the solver")
do
    check(O.Trails({}) == nil and O.Trails({ { 1, 1 } }) == nil, "no trail (or one point): nothing to follow")
    local Wb = O.Walls({ { 2000, 2000, 2100, 2000, 2100, 2100 } })
    check(O.Trails({}, Wb) == Wb, "no trail: just the taboo areas")
    check(O.OffCost(50) == 50 * O.OFF_TRAIL and O.OffCost(300) == O.OFF_SHORT * O.OFF_TRAIL + 200 * O.OFF_FAR,
        "off the trails: cheap for a short hop, dear for a long way")
    -- a mountain between x 400 and 600, from y 0 to 800 (the solver can't see it);
    -- the trail goes round its foot: down x 300, along y 900, up x 700
    local trail = {}
    local function Add(x, y) trail[#trail + 1] = x; trail[#trail + 1] = y end
    for y = 100, 900, 50 do Add(300, y) end
    for x = 350, 700, 50 do Add(x, 900) end
    for y = 850, 100, -50 do Add(700, y) end
    local T = O.Trails({ trail })
    check(T and #T.verts == #trail / 2, "a point for each trail point")
    check(not T:Inside({ 500, 500 }) and not T:Blocked({ 100, 500 }, { 900, 500 }), "no taboo areas under it")
    local a, b = { 280, 150 }, { 720, 150 }
    local path = T:Path(a, b)
    check(#path > 10 and path[1][1] == 300 and path[1][2] == 150 and path[#path][1] == 700 and path[#path][2] == 150,
        "from one side to the other: on at the nearest point, round the foot, off at the nearest")
    local lowest = 0
    for _, v in ipairs(path) do lowest = math.max(lowest, v[2]); check(v.trail, "every bend is on the trail") end
    check(lowest == 900, "it goes all the way round")
    check(near(T:Dist(a, b), 20 * O.OFF_TRAIL * 2 + 750 * 2 + 400, 0.01), "costed: 20 yards off at each end, 1900 along")
    check(near(T:Dist(a, b), T:Dist(b, a)), "the same both ways")
    check(#T:Path({ 280, 150 }, { 280, 190 }) == 0, "two points close together off the trail: straight across")
    check(#T:Path({ 3000, 3000 }, { 3500, 3000 }) == 0, "far from any trail: straight across")
    -- a field of nodes on both sides: with the trail no leg goes over the mountain
    local function overMountain(stops)
        local bad = 0
        for i = 1, #stops do
            local p, q = stops[i], stops[i % #stops + 1]
            for s = 0, 1, 0.02 do
                local x, y = p[1] + (q[1] - p[1]) * s, p[2] + (q[2] - p[2]) * s
                if x > 400 and x < 600 and y < 800 then bad = bad + 1; break end
            end
        end
        return bad
    end
    local function covered(nodes, stops, r)
        for _, c in ipairs(nodes) do
            local best = math.huge
            for i = 1, #stops do best = math.min(best, O.SegDist(stops[i], stops[i % #stops + 1], c)) end
            if best > r + 0.5 then return false end
        end
        return true
    end
    for _, r in ipairs({ 0, 60 }) do
        for _ = 1, 3 do
            local pts = {}
            for _ = 1, 15 do pts[#pts + 1] = { 200 + math.random() * 150, 100 + math.random() * 600 } end
            for _ = 1, 15 do pts[#pts + 1] = { 650 + math.random() * 150, 100 + math.random() * 600 } end
            check(overMountain(O.Shortcut(pts, r)) > 0, "(straight lines go over it)")
            O.SetWalls(T)
            local stops = O.Expand(O.Shortcut(pts, r))
            O.SetWalls(nil)
            check(overMountain(stops) == 0, "with the trail, nothing goes over the mountain (passes within " .. r .. ")")
            local onTrail, nodes = 0, 0
            for _, st in ipairs(stops) do
                if st.trail then onTrail = onTrail + 1 elseif not st.bend then nodes = nodes + 1 end
            end
            check(onTrail > 10, "the loop bends along the trail")
            if r == 0 then check(nodes == 30, "every node is still a stop") end
            if r > 0 then check(covered(pts, stops, r), "every node is still passed within reach") end
        end
    end
    check(O.GetWalls() == nil, "trails off again")
    -- trails on top of taboo areas: the way on and off the trail goes round them
    local block = O.Walls({ { 250, 300, 290, 300, 290, 500, 250, 500 } })
    local TW = O.Trails({ trail }, block)
    check(TW:Inside({ 270, 400 }) and TW:Blocked({ 200, 400 }, { 350, 400 }), "taboo areas still count")
    O.SetWalls(TW)
    local pts = { { 200, 400 }, { 200, 200 }, { 750, 300 }, { 750, 600 } }
    local stops = O.Expand(O.Shortcut(pts, 0))
    O.SetWalls(nil)
    local bad = 0
    for i = 1, #stops do if block:Blocked(stops[i], stops[i % #stops + 1]) then bad = bad + 1 end end
    check(bad == 0 and overMountain(stops) == 0, "no leg through the taboo area or over the mountain")
    -- trails that cross are joined where they meet
    local cross = O.Trails({ { 0, 500, 1000, 500 }, { 500, 0, 500, 1000 } })
    check(#cross.verts == 4 and cross.D[1][3] == math.huge, "two straight trails that don't share a point aren't joined")
    local cross2 = O.Trails({ { 0, 500, 500, 500, 1000, 500 }, { 500, 0, 505, 505, 500, 1000 } })
    check(cross2.D[1][6] < 1100, "trails with points close together are")
    -- a great many trail points: every k-th is used, ends kept
    local long = {}
    for i = 1, 3000 do long[#long + 1] = i * 5; long[#long + 1] = (i % 7) * 3 end
    local TL = O.Trails({ long })
    check(#TL.verts <= O.TRAIL_MAX and #TL.verts > O.TRAIL_MAX / 2 and TL.verts[#TL.verts][1] == 15000,
        "past " .. O.TRAIL_MAX .. " points it keeps fewer, and the trail's end")
    -- keeping fewer points
    local wobbly = {}
    for x = 0, 500, 10 do wobbly[#wobbly + 1] = x; wobbly[#wobbly + 1] = 100 + (x % 20 == 0 and 1 or -1) end
    check(#O.Simplify(wobbly, 3) == 4, "a wobbly straight line keeps its two ends")
    local bent = { 0, 0, 100, 0, 200, 0, 200, 100, 200, 200 }
    local s = O.Simplify(bent, 3)
    check(#s == 6 and s[3] == 200 and s[4] == 0, "a corner is kept")
end

---------------------------------------------------------------------------
STEP("terrain grids in the solver")
do
    local B = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    local function enc(codes)
        local out, i = {}, 1
        while i <= #codes do
            local j = i
            while j <= #codes and codes[j] == codes[i] do j = j + 1 end
            local run = j - i
            local ch = B:sub(codes[i] + 1, codes[i] + 1)
            if run >= 68 then
                local r = run - 4
                out[#out + 1] = "#" .. B:sub(math.floor(r / 64) + 1, math.floor(r / 64) + 1) .. B:sub(r % 64 + 1, r % 64 + 1) .. ch
            elseif run >= 4 then
                out[#out + 1] = "!" .. B:sub(run - 3, run - 3) .. ch
            else
                out[#out + 1] = ch:rep(run)
            end
            i = j
        end
        return table.concat(out)
    end
    -- one 64 x 64 tile, cells 8.33 yd; walk(x, y) says where you can stand
    local function grid(walk, water)
        local codes = {}
        local function w(x, y) return x >= 0 and y >= 0 and x < 64 and y < 64 and walk(x, y) end
        for y = 0, 63 do
            for x = 0, 63 do
                local c = 0
                if w(x, y) then
                    if w(x + 1, y) then c = c + 1 end
                    if w(x, y + 1) then c = c + 2 end
                    if w(x + 1, y + 1) and w(x + 1, y) and w(x, y + 1) then c = c + 4 end
                    if w(x - 1, y + 1) and w(x - 1, y) and w(x, y + 1) then c = c + 8 end
                    if water and water(x, y) then c = c + 16 end
                end
                codes[#codes + 1] = c
            end
        end
        return { cells = 64, tile = 1600 / 3, tiles = { ["0_0"] = enc(codes) } }, codes
    end
    local cell = 1600 / 3 / 64
    local xf = { 0, 0, 1 / cell, 1 / cell }
    local function at(cx, cy) return { (cx + 0.5) * cell, (cy + 0.5) * cell } end

    local open, codes = grid(function() return true end)
    local dec = O.DecodeTile(open.tiles["0_0"], 64)
    check(dec and #dec == 4096, "a tile decodes to 64 x 64 cells")
    for i = 1, 4096 do check(dec[i] == codes[i], "every cell's code comes back") end
    check(O.DecodeTile("!AP", 64) == nil, "a tile of the wrong size is turned down")
    local mixed = O.DecodeTile("!BP" .. "ABC" .. "#/0A", 64)   -- 5 x 15, three cells, then the rest
    check(mixed and mixed[5] == 15 and mixed[6] == 0 and mixed[7] == 1 and mixed[8] == 2 and mixed[4096] == 0,
        "short and long runs both come back")
    check(O.Terrain(nil, xf) == nil, "no grid: nothing")

    local T = O.Terrain(open, xf)
    local a, b = at(10, 20), at(40, 20)
    local d = T:Dist(a, b)
    check(math.abs(d - O.Euclid(a, b)) < 1, "open ground: as the crow flies (" .. d .. ")")
    check(#T:Path(a, b) == 0, "open ground: a straight leg")
    check(T:Dist(a, b) == d and T:Dist(b, a) == d, "the same both ways, and kept")
    local diag = T:Dist(at(10, 10), at(40, 30))
    local e = O.Euclid(at(10, 10), at(40, 30))
    check(diag >= e - 1 and diag <= e * 1.09, "open ground at a slant: close to straight (" .. diag .. " vs " .. e .. ")")

    -- a cliff at x = 30 from the top down to y = 35: the way round is under it
    local cliff = grid(function(x, y) return not (x == 30 and y <= 35) end)
    local C = O.Terrain(cliff, xf)
    local dc = C:Dist(a, b)
    check(dc > O.Euclid(a, b) * 1.5 and dc < O.TERRAIN_REACH, "a cliff in the way: the walk goes round (" .. dc .. ")")
    check(C:Blocked(a, b) and not C:Blocked(a, at(25, 20)), "no walking through the cliff, fine on this side")
    local bends = C:Path(a, b)
    check(#bends >= 1, "the leg bends round the cliff")
    local prev = a
    for _, p in ipairs(bends) do
        check(C:Sight(prev, p), "every stretch of the leg can be walked")
        prev = p
    end
    check(C:Sight(prev, b), "and the last one too")
    local low = false
    for _, p in ipairs(bends) do if p[2] >= 35 * cell then low = true end end
    check(low, "it goes round the bottom of the cliff")

    -- a node on the cliff itself (no ground): the nearest ground counts
    local onCliff = at(30, 20)
    check(C:Dist(onCliff, at(29, 20)) < 2 * cell, "a node just off the grid snaps to the ground next to it")

    -- far apart (past the reach): straight, at a cost that keeps it last choice
    local walled = grid(function(x, y) return x ~= 30 end)
    local Wd = O.Terrain(walled, xf)
    local far = Wd:Dist(a, b)
    check(far >= O.TERRAIN_REACH, "no way across at all: past the reach (" .. far .. ")")

    -- water costs more
    local lake = grid(function() return true end, function(x) return x >= 20 and x <= 29 end)
    local L = O.Terrain(lake, xf)
    local swim = L:Dist(a, b)
    check(swim > d + 9 * cell * 0.9, "a lake on the way costs more (" .. swim .. ")")

    -- the solver keeps to one side of the cliff before crossing
    local pts = { at(10, 5), at(40, 5), at(10, 15), at(40, 15) }
    O.SetWalls(C)
    local tour = O.Solve(pts)
    O.SetWalls(nil)
    local function pos(i) for k, v in ipairs(tour) do if v == i then return k end end end
    local function nextTo(i, j) local d2 = math.abs(pos(i) - pos(j)); return d2 == 1 or d2 == 3 end
    check(nextTo(1, 3) and nextTo(2, 4), "both nodes this side of the cliff, then both on the other")

    -- the grids that ship: every tile decodes to 64 x 64 cells
    for _, id in ipairs({ 0, 1, 2991 }) do
        local into = {}
        assert(loadfile("Terrain/Map" .. id .. ".lua"))("GatherPathForever", into)
        local g = into.TerrainData and into.TerrainData[id]
        check(g and g.cells == 64 and near(g.tile, 1600 / 3, 1e-3), "map " .. id .. ": a grid of 64 cells a tile")
        local count = 0
        for key, str in pairs(g.tiles) do
            check(key:match("^%d+_%d+$") and O.DecodeTile(str, 64), "map " .. id .. " tile " .. key .. " decodes")
            count = count + 1
        end
        check(count > 20, "map " .. id .. ": " .. count .. " tiles")
    end

    -- a route that passes within reach of its nodes: the places a stop is
    -- tried at don't each need a search of the land of their own (1.23.0
    -- did that, and a big zone took minutes, with no lines meanwhile)
    do
        local G = O.Terrain(open, xf)
        local searches = 0
        local field = O.TerrainMeta.Field
        O.TerrainMeta.Field = function(self, id, stop)
            if not stop and not self.fields[id] then searches = searches + 1 end
            return field(self, id, stop)
        end
        local nodes = {}
        for k = 0, 11 do
            local ang = k / 12 * 2 * math.pi
            nodes[#nodes + 1] = at(32 + math.floor(24 * math.cos(ang)), 32 + math.floor(24 * math.sin(ang)))
        end
        O.SetWalls(G)
        local stops = O.Shortcut(nodes, 60)
        O.SetWalls(nil)
        O.TerrainMeta.Field = field
        check(#stops >= 3, "a loop with its stops")
        check(searches <= #nodes + 2, "one search of the land a node, not one a place tried (" .. searches .. ")")
        local slid = 0
        for _, st in ipairs(stops) do if O.Euclid(st, st.node) > 1 then slid = slid + 1 end end
        check(slid > 0, "stops still slide towards the middle (" .. slid .. ")")
    end

    -- taboo areas still count on top of the grid
    local box = O.Walls({ { 15 * cell, 0, 25 * cell, 0, 25 * cell, 40 * cell, 15 * cell, 40 * cell } })
    local TB = O.Terrain(open, xf, box)
    check(TB:Inside(at(20, 20)) and not TB:Inside(at(5, 5)), "inside a taboo area is inside")
    check(TB:Dist(a, b) > d * 1.3, "a taboo area in the way: the walk goes round it (" .. TB:Dist(a, b) .. ")")
end

STEP("load with GatherMate2")
local E, W = 1429, 1436
local gm = FakeGatherMate({
    -- Peacebloom round a square in Elwynn
    { E, "Herb Gathering", 1, 0.40, 0.40 }, { E, "Herb Gathering", 1, 0.60, 0.40 },
    { E, "Herb Gathering", 1, 0.60, 0.60 }, { E, "Herb Gathering", 1, 0.40, 0.60 },
    { E, "Herb Gathering", 1, 0.50, 0.40 },
    { E, "Herb Gathering", 2, 0.45, 0.50 }, { E, "Herb Gathering", 2, 0.55, 0.50 },
    { E, "Mining", 10, 0.30, 0.30 }, { E, "Mining", 10, 0.70, 0.70 }, { E, "Mining", 10, 0.30, 0.70 },
    { W, "Mining", 11, 0.5, 0.5 },
})
local ns = LoadAddon(".")
local GP = ns.GP
FireEvent("ADDON_LOADED", "GatherPathForever")
FireEvent("PLAYER_LOGIN")
check(GP.db and GP.db.worldMap and GP.db.minimap, "defaults are in")
check(GP:HasGatherMate(), "GatherMate2 found")
check(not logHas("needs |cffffd100GatherMate2"), "no warning with GatherMate2 there")
check(GP.provider and #WorldMapFrame.__providers == 1, "the world map has our lines")
check(GP.mm and GP.minimapButton, "minimap lines and button")

STEP("what GatherMate2 knows")
local nodes = GP:ZoneNodes(E)
check(#nodes == 3, "Elwynn: Peacebloom, Silverleaf, Copper Vein")
check(nodes[1].name == "Peacebloom" and nodes[1].count == 5 and nodes[1].kind == "Herb Gathering", "herbs first, by name")
check(nodes[2].name == "Silverleaf" and nodes[2].count == 2)
check(nodes[3].name == "Copper Vein" and nodes[3].kind == "Mining" and nodes[3].count == 3)
local zones = GP:GatherZones()
check(#zones == 2 and zones[1] == E and zones[2] == W, "zones with nodes, by name")
check(GP:RouteName(E, { ["Herb Gathering"] = { Peacebloom = true } }) == "Peacebloom")
check(GP:RouteName(E, { ["Herb Gathering"] = { Peacebloom = true, Silverleaf = true } }) == "Peacebloom and Silverleaf")
check(GP:RouteName(E, { ["Herb Gathering"] = { Peacebloom = true, Silverleaf = true }, Mining = { ["Copper Vein"] = true } })
    == "Peacebloom, Silverleaf and 1 more")

---------------------------------------------------------------------------
STEP("make a route from the window")
local function RunJobs()
    for _ = 1, 10000 do
        if not GP:Busy() then return end
        Tick(0.016)
    end
    error("the job never finished")
end
GP:OpenConfig("new")
check(GP.config:IsShown() and GP.config.currentTab == "new")
local ui = GP.ui
check(ui.makeButton.disabled, "Make route waits for a pick")
local function SwitchFor(name)
    for _, sw in ipairs(ui.kindSwitches) do
        local e = rawget(sw, "entry")
        if e and e.name == name and sw:IsShown() then return sw end
    end
end
check(ui.newZone.getter() == nil and not SwitchFor("Peacebloom") and ui.newNote:GetText():find("Pick a zone", 1, true),
    "starts with no zone picked")
check(not ui.cancelButton:IsShown(), "no Cancel when making a new route")
Click(ui.myZone)
check(ui.newZone.getter() == E, "My zone picks the zone you're in")
check(SwitchFor("Peacebloom") and SwitchFor("Copper Vein") and SwitchFor("Silverleaf"), "a switch per kind of node")
check(SwitchFor("Peacebloom").label:GetText():find("(5)", 1, true), "with how many there are")
Click(SwitchFor("Peacebloom"))
Click(SwitchFor("Silverleaf"))
check(SwitchFor("Peacebloom"):IsOn() and not ui.makeButton.disabled)
check(ui.sightSlider:GetValue() == 185, "new routes pass within 185 yards unless you change it")
check(ui.sightSlider.valueText:GetText() == "185 yards", "185 stays 185 (not rounded to 190 by the slider's steps)")
ui.sightSlider:SetValue(200)
check(ui.sightSlider:GetValue() == 200 and ui.sightSlider.valueText:GetText() == "200 yards", "the slider goes up to 200 yards")
ui.sightSlider:SetValue(0)   -- this route goes right up to every node
check(ui.mergeSlider == nil, "no Combine nodes within slider (Route passes within groups nodes itself)")
ui.newName:SetText("Picked")

STEP("New route always opens blank")
GP:OpenConfig("routes")
GP.db.sight = 90   -- what 1.1.0 remembered from the last route
GP:OpenConfig("new")
check(ui.newZone.getter() == nil and ui.newName:GetText() == "" and not SwitchFor("Peacebloom"), "no zone, name or picks")
check(ui.sightSlider:GetValue() == 185, "slider back at its default")
GP.config:Hide()
GP:OpenConfig("new")
Click(ui.myZone)
check(not SwitchFor("Peacebloom"):IsOn(), "closing the window clears the picks too")
Click(SwitchFor("Peacebloom"))
GP.config:Hide()
GP.config:Show()
check(ui.newZone.getter() == nil, "and showing it again on New route")
GP:OpenConfig("routes")
check(ui.routesZone == nil, "no Zone dropdown on the Routes tab")
Click(ui.routesNew)
check(GP.config.currentTab == "new" and ui.newZone.getter() == E, "New route on Routes starts on your zone")
check(not SwitchFor("Peacebloom"):IsOn() and ui.newName:GetText() == "Elwynn Forest - " and ui.sightSlider:GetValue() == 185,
    "the rest blank, the name started with the zone")
GP.config.tabButtons.new:GetScript("OnClick")()
check(ui.newZone.getter() == nil, "the New route tab itself still starts with no zone")
check(ui.newName:GetText() == "" and ui.newHint:IsShown(), "no zone, no name yet")
Click(ui.myZone)
check(ui.newName:GetText() == "Elwynn Forest - ", "the name starts with the zone")
ui.newZone.Choose(W)
check(ui.newName:GetText() == "Westfall - ", "and follows a zone change")
ui.newName:SetText("Westfall - mine")
ui.newZone.Choose(E)
check(ui.newZone.getter() == E and ui.newName:GetText() == "Westfall - mine", "but not over a name you typed")
ui.newName:SetText("Elwynn Forest - ")

STEP("Select all")
local herbHead
for _, h in ipairs(ui.kindHeads) do if h:IsShown() and h:GetText() == "HERBS" then herbHead = h end end
check(herbHead and herbHead.all:IsShown() and herbHead.all:GetText() == "Select all", "a Select all by each kind")
Click(herbHead.all)
check(SwitchFor("Peacebloom"):IsOn() and SwitchFor("Silverleaf"):IsOn() and not SwitchFor("Copper Vein"):IsOn(),
    "switches on every node of that kind, no other")
check(herbHead.all:GetText() == "Clear all", "then reads Clear all")
for _, h in ipairs(ui.kindHeads) do
    local pt = h.all.__points[#h.all.__points]
    check(pt[3] <= 0 and pt[2] + 84 <= 540 - 30, "Select all sits inside the list (not cut off at its top)")
end
check(GP.config.__h == 556 + 120, "the window is taller than the other addons', for a longer list")
Click(herbHead.all)
check(not SwitchFor("Peacebloom"):IsOn() and not SwitchFor("Silverleaf"):IsOn(), "which switches them off")
check(herbHead.all:GetText() == "Select all")
check(ui.makeButton.disabled, "nothing picked again")

STEP("make a route from the window, named after its zone")
Click(SwitchFor("Peacebloom"))
Click(SwitchFor("Silverleaf"))
check(ui.newHint:IsShown() and ui.newHint:GetText() == "Peacebloom and Silverleaf", "the rest of the name greyed after the zone")
ui.sightSlider:SetValue(0)
Click(ui.makeButton)
check(GP:Busy(), "working it out over a few frames")
check(GP.config.currentTab == "routes", "then shows the routes")
RunJobs()
local route = GP.db.routes[1]
check(#GP.db.routes == 1 and route.name == "Elwynn Forest - Peacebloom and Silverleaf", "named from the zone and what was picked")
check(GP:NodeCount(route) == 7, "7 nodes")
check(logHas("made |cffffd100Elwynn Forest - Peacebloom and Silverleaf|r in Elwynn Forest: 7 nodes"), "says so in chat")
check(route.shown and route.color and route.mapID == E)
-- the length is the loop's, in yards
local pts, tour = {}, {}
for i = 1, 7 do pts[i] = { route.points[2 * i - 1] * 1600, route.points[2 * i] * 1066 }; tour[i] = i end
check(near(route.length, O.Length(pts, tour), 0.01), "length in yards")
local function RowOf(r)
    for _, x in ipairs(ui.routeRows) do if x:IsShown() and x.route == r then return x end end
end
check(ui.routeRows[1]:IsShown() and ui.routeRows[1].route == route, "listed")
check(ui.routeRows[1].info:GetText():find("7 nodes", 1, true))
check(ui.routeRows[1].name:GetText() == route.name)

STEP("with a route listed, the rest of the window still fills in")
-- 1.2.0: the routes list stopped on Rebuild (it had no SetDisabled), so New route
-- was left with an empty zone menu and sliders without their values
GP:OpenConfig("new")
check(#ui.newZone.keys > 0, "New route's zone menu has the zones")
check(ui.newZone:GetText() == "Pick a zone", "and reads Pick a zone")
check(ui.sightSlider.valueText:GetText() == "185 yards", "passes within shows its value")
check(ui.newNote:GetText():find("Pick a zone above", 1, true), "the list says what to do")
GP:NewRoute({ mapID = E, kinds = { Herb = { Peacebloom = true } }, name = "busy" })
GP:OpenConfig("routes")
check(ui.routeRows[1].rebuild.disabled, "Rebuild greys out while a loop is worked out")
Click(ui.routeRows[1].rebuild)
RunJobs()
for i = #GP.db.routes, 1, -1 do if GP.db.routes[i].name == "busy" then GP:DeleteRoute(GP.db.routes[i]) end end
GP:OpenConfig("routes")
check(not ui.routeRows[1].rebuild.disabled, "and comes back after")

STEP("a second route takes the next color")
GP:NewRoute({ mapID = E, kinds = { Mining = { ["Copper Vein"] = true } } })
RunJobs()
local ore = GP.db.routes[2]
check(ore.name == "Copper Vein" and GP:NodeCount(ore) == 3)
check(ore.color[1] ~= route.color[1] or ore.color[3] ~= route.color[3], "a different color")
check(not GP:NewRoute({ mapID = E, kinds = {} }) and logHas("pick at least one"), "nothing picked: no route")
GP:NewRoute({ mapID = E, kinds = { Mining = { ["Tin Vein"] = true } } })
RunJobs()
check(#GP.db.routes == 2 and logHas("no node of those kinds"), "no nodes there: no route")

STEP("one name per route in a zone")
check(GP:NewRoute({ mapID = E, kinds = { Mining = { ["Copper Vein"] = true } } }) == nil and #GP.db.routes == 2
    and logHas("already a route called |cffffd100Copper Vein|r in Elwynn Forest"), "the same made-up name: no copy")
check(GP:NewRoute({ mapID = E, kinds = { Mining = { ["Tin Vein"] = true } }, name = "  copper VEIN " }) == nil
    and #GP.db.routes == 2, "a typed name, any case: no copy")
GP:OpenConfig("new")
ui.newZone.setter(E)
Click(SwitchFor("Copper Vein"))
ui.newName:SetText("Copper Vein")
Click(ui.makeButton)
check(#GP.db.routes == 2 and not GP:Busy() and GP.config.currentTab == "new"
    and ui.newName:GetText() == "Copper Vein", "from the window: stays on New route with the name kept")
Click(SwitchFor("Copper Vein"))
ui.newName:SetText("")
local away = GP:NewRoute({ mapID = W, kinds = { Mining = { ["Copper Vein"] = true } } })
check(away and away.name == "Copper Vein", "the same name in another zone is fine")
RunJobs()

---------------------------------------------------------------------------
STEP("Routes tab lists every route, by name")
local westNodes = { { 0.3, 0.3 }, { 0.4, 0.35 }, { 0.35, 0.45 } }
for _, xy in ipairs(westNodes) do gm:Add(W, "Mining", 10, xy[1], xy[2]) end
local west = GP:NewRoute({ mapID = W, kinds = { Mining = { ["Copper Vein"] = true } }, name = "Aaa west" })
RunJobs()
GP:OpenConfig("routes")
local function ListedRoutes()
    local list = {}
    for _, r in ipairs(ui.routeRows) do if r:IsShown() then list[#list + 1] = r.route end end
    return list
end
local listed = ListedRoutes()
check(#listed == 3 and listed[1] == west, "every route is listed, not just one zone's, sorted by name")
for i = 2, #listed do
    check(listed[i - 1].name:lower() <= listed[i].name:lower(), "in name order")
end
check(ui.routeRows[1].info:GetText():find("^Westfall  %-  "), "the zone is on its info line")
local at = ui.routeRows[3].__points[#ui.routeRows[3].__points]
check(at[3] == -(2 * 96), "rows stack 96 apart")
GP:RenameRoute(west, "zzz west")
listed = ListedRoutes()
check(listed[3] == west, "renaming it moves it")
GP:RenameRoute(west, "Aaa west")
check(not ui.routesScroll.bar:IsShown(), "no scroll bar while they all fit")
local extra = {}
for i = 1, 6 do
    extra[i] = GP:NewRoute({ mapID = W, kinds = { Mining = { ["Copper Vein"] = true } }, name = "Extra " .. i })
    RunJobs()
end
GP:RefreshConfig()
check(#ListedRoutes() == 9 and ui.routesScroll.bar:IsShown(), "lots of routes: a scroll bar")
for _, r in ipairs(extra) do GP:DeleteRoute(r) end
GP:RefreshConfig()
check(#ListedRoutes() == 3 and not ui.routesScroll.bar:IsShown(), "and it goes when they fit again")
GP:DeleteRoute(west)
GP:RefreshConfig()
check(#ListedRoutes() == 2, "deleted")
for _, xy in ipairs(westNodes) do gm:Delete(W, "Mining", xy[1], xy[2]) end
GP:OpenConfig("routes")
check(GP:ZoneNodes(W) and #GP.db.routes == 2)

---------------------------------------------------------------------------
STEP("world map lines")
local pin = GP.provider.pin
WorldMapFrame:Show()
GP:DrawWorldMap()
local function Shown(pool)
    local list = {}
    for _, l in ipairs(pool.lines) do if l.__shown then list[#list + 1] = l end end
    return list
end
local lines = Shown(pin.pool)
check(#lines == 7 + 3, "one line per leg of each loop")
-- every line is between two of the route's nodes, on the 1000 x 667 canvas
local first = lines[1]
check(near(first.__from[1], route.points[1] * 1000, 0.01) and near(first.__from[2], -route.points[2] * 667, 0.01))
check(near(first.__to[1], route.points[3] * 1000, 0.01))
check(near(first.__color[4], 0.85) and first.__color[1] == route.color[1], "the route's color, at the opacity")
check(first.__thickness == 4)
GP:SetRouteShown(ore, false)
check(#Shown(pin.pool) == 7, "a hidden route isn't drawn")
WorldMapFrame:SetMapID(W)
check(#Shown(pin.pool) == 0, "not on another zone's map")
WorldMapFrame:SetMapID(1415)
lines = Shown(pin.pool)
check(#lines == 7, "on the continent's map")
check(near(lines[1].__from[1], (0.40 + route.points[1] * 0.08) * 1000, 0.01), "placed where Elwynn is on it")
check(lines[1].__thickness == 2, "thinner there")
GP:SetRouteShown(ore, true)
WorldMapFrame:SetMapID(E)
GP.db.worldMap = false
GP:Changed()
check(#Shown(pin.pool) == 0, "world map lines off")
GP.db.worldMap = true
GP:Changed()

---------------------------------------------------------------------------
STEP("minimap lines")
-- the minimap is 140 wide (70 round), showing 150 yards round you
PLAYER.x, PLAYER.y = 0.5, 0.5
GP.db.routes[2].shown = false
GP:DrawMinimap(true)
local mm = Shown(GP.mm.pool)
check(#mm > 0, "lines near you")
local function inside(x, y) return math.sqrt(x * x + y * y) <= 69.01 end
for _, l in ipairs(mm) do
    check(inside(l.__from[1], l.__from[2]) and inside(l.__to[1], l.__to[2]), "kept inside the round minimap")
end
check(mm[1].__thickness == 3)
-- straight east of you, 100 yards: 100 * 70/150 pixels to the right
route.points = { 0.5 + 100 / 1600, 0.5, 0.5 + 100 / 1600, 0.5 + 50 / 1066 }
route.length = GP:RouteLength(route)
GP:DrawMinimap(true)
mm = Shown(GP.mm.pool)
check(#mm == 1, "two nodes: one line")
check(near(mm[1].__from[1], 100 * 70 / 150, 0.01) and near(mm[1].__from[2], 0, 0.01), "east is right")
check(near(mm[1].__to[2], -50 * 70 / 150, 0.01), "south is down")
-- turning: the minimap turns with you, so facing west puts the east node below you
CVARS.rotateMinimap = "1"
FACING = math.pi / 2
GP:DrawMinimap(true)
mm = Shown(GP.mm.pool)
check(near(mm[1].__from[1], 0, 0.01) and near(mm[1].__from[2], -100 * 70 / 150, 0.01), "facing west: east is behind you")
FACING = math.pi
GP:DrawMinimap(true)
mm = Shown(GP.mm.pool)
check(near(mm[1].__from[1], -100 * 70 / 150, 0.01), "facing south: east is on your left")
CVARS.rotateMinimap, FACING = "0", 0
-- far away: nothing
route.points = { 0.9, 0.9, 0.95, 0.9 }
GP:DrawMinimap(true)
check(#Shown(GP.mm.pool) == 0, "a route out of sight draws nothing")
-- a line crossing the minimap is cut at the edge
check(GP.ClipCircle(-100, 0, 100, 0, 50) == -50, "cut at the circle")
local ax, ay, bx, by = GP.ClipSquare(-100, 10, 100, 10, 50)
check(ax == -50 and bx == 50 and ay == 10, "and at a square minimap's edge")
check(GP.ClipCircle(-100, 60, 100, 60, 50) == nil, "a line passing by isn't drawn")
-- you in another zone
PLAYER.map = W
GP:DrawMinimap(true)
check(#Shown(GP.mm.pool) == 0, "not while you're in another zone")
PLAYER.map = E
GP.db.routes[2].shown = true
GP:RebuildRoute(route)
RunJobs()
check(GP:NodeCount(route) == 7 and logHas("Elwynn Forest - Peacebloom and Silverleaf: 7 nodes"), "Rebuild reads the nodes again")

---------------------------------------------------------------------------
STEP("nodes GatherMate2 finds later")
gm:Add(E, "Herb Gathering", 1, 0.62, 0.50)
check(GP:NodeCount(route) == 8, "a new Peacebloom joins the route")
local found = false
for i = 1, 8 do
    if near(route.points[2 * i - 1], 0.62) and near(route.points[2 * i], 0.5) then found = true end
end
check(found)
check(near(route.length, GP:RouteLength(route)), "length kept up to date")
gm:Add(E, "Herb Gathering", 3, 0.62, 0.55)
check(GP:NodeCount(route) == 8, "Earthroot isn't in that route")
gm:Add(E, "Herb Gathering", 1, 0.6201, 0.5001)
check(GP:NodeCount(route) == 8, "one on top of a node already there isn't added twice")
gm:Add(W, "Herb Gathering", 1, 0.3, 0.3)
check(GP:NodeCount(route) == 8, "nor one in another zone")
gm:Delete(E, "Herb Gathering", 0.62, 0.50)
check(GP:NodeCount(route) == 7, "a node deleted in GatherMate2 leaves")
GP.db.autoAdd = false
gm:Add(E, "Herb Gathering", 1, 0.66, 0.66)
check(GP:NodeCount(route) == 7, "Add new nodes off")
GP.db.autoAdd = true

---------------------------------------------------------------------------
STEP("skip list")
GP:OpenConfig("new")
Click(ui.myZone)
check(not GP:IsSkipped("Silverleaf") and #GP:SkippedNames() == 0, "nothing skipped to start")
Click(SwitchFor("Silverleaf"))
check(SwitchFor("Silverleaf"):IsOn())
Click(SwitchFor("Silverleaf"), "RightButton")
check(GP:IsSkipped("Silverleaf") and GP.db.skip.Silverleaf == true, "right-click puts it on the skip list")
check(logHas("|cffffd100Silverleaf|r is skipped"), "says so in chat")
check(not SwitchFor("Silverleaf"):IsOn() and SwitchFor("Silverleaf").label:GetText():find("skipped", 1, true),
    "shown off and marked skipped")
check(ui.makeButton.disabled, "a skipped node alone can't make a route")
for _, e in ipairs(GP:ZoneNodes(E)) do
    if e.name == "Silverleaf" then check(e.skip, "ZoneNodes marks it") end
end
herbHead = nil
for _, h in ipairs(ui.kindHeads) do if h:IsShown() and h:GetText() == "HERBS" then herbHead = h end end
Click(herbHead.all)
check(SwitchFor("Peacebloom"):IsOn() and not SwitchFor("Silverleaf"):IsOn(), "Select all leaves it off")
check(herbHead.all:GetText() == "Clear all", "and every node that isn't skipped counts as all")
check(ui.newHint:GetText() == "Earthroot and Peacebloom", "the made-up name leaves it out")
Click(herbHead.all)
local herbsBoth = { ["Herb Gathering"] = { Peacebloom = true, Silverleaf = true } }
local peace = 0
for _, e in ipairs(GP:ZoneNodes(E)) do if e.name == "Peacebloom" then peace = e.count end end
check(peace > 0 and #GP:CollectNodes(E, herbsBoth) == peace, "no route reads its nodes")
check(GP:RouteName(E, herbsBoth) == "Peacebloom")
check(not GP:AnyPicked({ ["Herb Gathering"] = { Silverleaf = true } }), "picking only skipped nodes picks nothing")
check(GP:NewRoute({ mapID = E, kinds = { ["Herb Gathering"] = { Silverleaf = true } } }) == nil
    and logHas("pick at least one kind of node"), "so no route is made from them")
local before = GP:NodeCount(route)
local kept = { points = { unpack(route.points) }, nodes = route.nodes, length = route.length }
gm:Add(E, "Herb Gathering", 2, 0.66, 0.44)
check(GP:NodeCount(route) == before, "a new skipped node doesn't join a route that has its kind")
gm:Delete(E, "Herb Gathering", 0.66, 0.44)
check(GP:RebuildRoute(route))
RunJobs()
check(route.nodes == peace, "rebuilding a route drops the skipped nodes")
SlashCmdList.GATHERPATHFOREVER("skipped")
check(logHas("skipped (right-click one on the New route tab to stop skipping it): Silverleaf"), "/gpf skipped lists them")
GP:OpenConfig("new")
Click(ui.myZone)
Click(SwitchFor("Silverleaf"))
check(not GP:IsSkipped("Silverleaf") and SwitchFor("Silverleaf"):IsOn(), "clicking a skipped node unskips and picks it")
Click(SwitchFor("Silverleaf"), "RightButton")
Click(SwitchFor("Silverleaf"), "RightButton")
check(not GP:IsSkipped("Silverleaf") and logHas("is no longer skipped"), "right-click again stops skipping it")
check(GP:RebuildRoute(route))
RunJobs()
check(route.nodes == peace + 2, "and a rebuild brings it back")
GatherPathForeverDB.skip = { Silverleaf = true, [5] = true, Junk = "yes" }
GP:LoadSettings()
check(GP:IsSkipped("Silverleaf") and #GP:SkippedNames() == 1, "the saved list comes back, junk dropped")
GP.db.skip = {}
route.points, route.nodes, route.length = kept.points, kept.nodes, kept.length   -- as the later steps expect
GP:OpenConfig("routes")

STEP("a route that passes near its nodes")
GP:NewRoute({ mapID = E, kinds = { ["Herb Gathering"] = { Peacebloom = true } }, name = "Every" })
RunJobs()
local every = GP.db.routes[#GP.db.routes]
GP:NewRoute({ mapID = E, kinds = { ["Herb Gathering"] = { Peacebloom = true } }, name = "Near", sight = 50 })
RunJobs()
local nearRoute = GP.db.routes[#GP.db.routes]
check(nearRoute.sight == 50 and nearRoute.nodes == 7, "7 nodes")
check(nearRoute.length < every.length - 100, "shorter than going to every node")
check(logHas("made |cffffd100Near|r in Elwynn Forest: 7 nodes"), "counts nodes, not stops")
GP:DeleteRoute(every)
GP:OpenConfig("routes")
local nearRow
for _, r in ipairs(ui.routeRows) do if r.route == nearRoute then nearRow = r end end
check(nearRow and nearRow.info:GetText():find("7 nodes", 1, true)
    and nearRow.info:GetText():find("a lap on foot  -  passes within 50 yards", 1, true), "listed with its distance, on a second line")
local stopsBefore = GP:NodeCount(nearRoute)
gm:Add(E, "Herb Gathering", 1, 0.5, 0.43)
check(GP:NodeCount(nearRoute) == stopsBefore, "a new node the route already passes near isn't added")
gm:Add(E, "Herb Gathering", 1, 0.5, 0.9)
check(GP:NodeCount(nearRoute) == stopsBefore + 1 and nearRoute.nodes == 8, "a far one is")
local w, h = 1600, 1066
local added
for i = 1, GP:NodeCount(nearRoute) do
    local dx, dy = (nearRoute.points[2 * i - 1] - 0.5) * w, (nearRoute.points[2 * i] - 0.9) * h
    local d = math.sqrt(dx * dx + dy * dy)
    if d <= 50.5 and d > 1 then added = true end
end
check(added, "a stop within 50 yards of it, not on it")
gm:Delete(E, "Herb Gathering", 0.5, 0.9)
check(GP:NodeCount(nearRoute) == stopsBefore + 1, "deleting leaves it for Rebuild")
GP:DeleteRoute(nearRoute)
gm:Delete(E, "Herb Gathering", 0.5, 0.43)
check(GP:NodeCount(route) == 7, "the route to every node is back as it was")

---------------------------------------------------------------------------
STEP("rename, hide, delete")
GP:OpenConfig("routes")
local row = RowOf(route)
row.name:SetFocus()
row.name:SetText("  Elwynn herbs ")
row.name:ClearFocus()
check(route.name == "Elwynn herbs", "renamed (spaces trimmed)")
row = RowOf(route)
row.name:SetFocus()
row.name:SetText("   ")
row.name:ClearFocus()
check(route.name == "Elwynn herbs" and row.name:GetText() == "Elwynn herbs", "a blank name is ignored")
row.name:SetFocus()
row.name:SetText("copper vein")
row.name:ClearFocus()
check(route.name == "Elwynn herbs" and row.name:GetText() == "Elwynn herbs"
    and logHas("already a route called |cffffd100copper vein|r"), "not to another route's name")
check(GP:RenameRoute(route, "ELWYNN HERBS") and route.name == "ELWYNN HERBS", "its own name in new case is fine")
GP:RenameRoute(route, "Elwynn herbs")
row = RowOf(route)
Click(row.show)
check(route.shown == false and not row.show:IsOn(), "hidden")
Click(row.show)
check(route.shown)
local other
for _, r in ipairs(GP.db.routes) do if r ~= route then other = r end end
Click(RowOf(other).delete)
check(GP.confirmWindow:IsShown() and #GP.db.routes == 2, "asks first")
Click(GP.confirmWindow.yes)
check(#GP.db.routes == 1 and GP.db.routes[1] == route, "deleted")
check(RowOf(other) == nil and not ui.routeRows[2]:IsShown(), "and gone from the list")

STEP("edit a route")
GP:OpenConfig("routes")
local color, id = route.color, route.id
Click(RowOf(route).edit)
local newPage = GP.config.pages.new
check(GP.config.currentTab == "new" and newPage.title:GetText() == "Edit route", "Edit opens the route's options")
check(ui.newZone.getter() == E and ui.newName:GetText() == "Elwynn herbs", "its zone and name")
check(SwitchFor("Peacebloom"):IsOn() and SwitchFor("Silverleaf"):IsOn() and not SwitchFor("Copper Vein"):IsOn(), "its nodes")
check(ui.sightSlider:GetValue() == 0, "its pass within")
check(ui.makeButton:GetText() == "Save changes" and ui.cancelButton:IsShown())
Click(SwitchFor("Silverleaf"))
Click(ui.cancelButton)
check(GP.config.currentTab == "routes" and route.kinds["Herb Gathering"].Silverleaf and not GP:Busy(), "Cancel leaves it")
GP:OpenConfig("new")
check(newPage.title:GetText() == "New route" and ui.newZone.getter() == nil and ui.newName:GetText() == ""
    and ui.makeButton:GetText() == "Make route", "New route is blank again after an edit")

GP:NewRoute({ mapID = E, kinds = { Mining = { ["Copper Vein"] = true } } })
RunJobs()
local copper = GP.db.routes[2]
GP:OpenConfig("routes")
Click(RowOf(route).edit)
ui.newName:SetText("copper vein")
Click(ui.makeButton)
check(GP.config.currentTab == "new" and not GP:Busy() and route.name == "Elwynn herbs"
    and logHas("already a route called |cffffd100copper vein|r"), "not to another route's name")
check(SwitchFor("Peacebloom"):IsOn() and ui.newName:GetText() == "copper vein", "and keeps what was picked")

ui.newName:SetText("Just Peacebloom")
Click(SwitchFor("Silverleaf"))
ui.sightSlider:SetValue(50)
Click(ui.makeButton)
check(GP:Busy() and route.working and GP.config.currentTab == "routes", "Save changes works it out again")
check(RowOf(route).edit.disabled, "no Edit while it's being worked out")
RunJobs()
check(#GP.db.routes == 2 and route.name == "Just Peacebloom" and route.sight == 50 and route.nodes == 7
    and not route.kinds["Herb Gathering"].Silverleaf, "changed in place")
check(route.id == id and route.color == color and GP.db.routes[1] == route, "the same route, same color")
check(logHas("changed |cffffd100Just Peacebloom|r in Elwynn Forest: 7 nodes"), "says so in chat")
check(not RowOf(route).edit.disabled)

Click(RowOf(route).edit)
ui.newName:SetText("")
Click(SwitchFor("Silverleaf"))
ui.sightSlider:SetValue(0)
Click(ui.makeButton)
RunJobs()
check(route.name == "Elwynn Forest - Peacebloom and Silverleaf" and GP:NodeCount(route) == #GP:CollectNodes(E, route.kinds),
    "a blank name is made from the nodes")
check(GP:EditRoute(route, { kinds = route.kinds, name = "Elwynn herbs", sight = 0 }))
RunJobs()
check(route.name == "Elwynn herbs" and route.mapID == E, "its own zone when none is given")
check(GP:EditRoute(route, { kinds = route.kinds, name = " elwynn HERBS", sight = 0 }), "keeping its own name is fine")
RunJobs()
check(route.name == "elwynn HERBS")
GP:RenameRoute(route, "Elwynn herbs")

local before = route.points
check(GP:EditRoute(route, { mapID = E, kinds = { Mining = { ["Tin Vein"] = true } }, name = "Tin" }))
RunJobs()
check(route.points == before and route.name == "Elwynn herbs" and route.kinds["Herb Gathering"].Peacebloom
    and route.sight == 0 and logHas("was left as it was"), "no nodes there: left as it was")
check(not GP:EditRoute(route, { kinds = {} }) and logHas("pick at least one"), "nothing picked: no change")

GP:OpenConfig("routes")
Click(RowOf(copper).edit)
GP:DeleteRoute(copper)
check(ui.newZone.getter() == nil and newPage.title:GetText() == "New route", "the route deleted meanwhile: blank")
GP:OpenConfig("routes")

STEP("hide every line from the minimap button")
Click(GP.minimapButton, "RightButton")
check(not GP.db.worldMap and not GP.db.minimap, "all off")
Click(GP.minimapButton, "RightButton")
check(GP.db.worldMap and GP.db.minimap, "back on")
GP.db.minimap = false
SlashCmdList.GATHERPATHFOREVER("hide")
check(not GP.db.worldMap and not GP.db.minimap)
SlashCmdList.GATHERPATHFOREVER("show")
check(GP.db.worldMap and GP.db.minimap == false, "back as they were")
GP.db.minimap = true

STEP("display tab")
GP:OpenConfig("display")
Click(ui.minimapSwitch)
check(GP.db.minimap == false)
Click(ui.minimapSwitch)
check(GP.db.minimap == true)

STEP("restore defaults on the display tab")
local routesBefore, angleBefore = #GP.db.routes, GP.db.minimapAngle
GP.db.minimapAngle = 123
GP.db.sight = 40
Click(GP.minimapButton, "RightButton")   -- lines hidden from the minimap button
GP.db.worldWidth, GP.db.minimapAlpha, GP.db.rangeYards = 9, 20, 180
GP.db.worldRouteColor, GP.db.arrows, GP.db.arrowsReverse, GP.db.joinLine = false, false, true, false
GP.db.range, GP.db.autoAdd, GP.db.minimapButton = true, false, false
GP:SetLineColor("minimap", 0.1, 0.2, 0.3)
GP.db.rangeColor = { 0, 0, 0 }
GP:UpdateMinimapButton()
check(ui.restoreDefaults, "a Restore defaults button")
Click(ui.restoreDefaults)
check(GP.confirmWindow:IsShown() and GP.db.worldWidth == 9, "asks first")
Click(GP.confirmWindow.no)
check(GP.db.worldWidth == 9, "Cancel changes nothing")
Click(ui.restoreDefaults)
Click(GP.confirmWindow.yes)
for _, k in ipairs(GP.DISPLAY_KEYS) do
    local v, d = GP.db[k], GP.DEFAULTS[k]
    if type(d) == "table" then
        check(v ~= d and v[1] == d[1] and v[2] == d[2] and v[3] == d[3], k .. " back to its default (a copy)")
    else
        check(v == d, k .. " back to its default")
    end
end
local listed = {}
for _, k in ipairs(GP.DISPLAY_KEYS) do listed[k] = true end
local notOnTab = { minimapAngle = true, sight = true, nextColor = true, tabooShow = true, trailShow = true,
    terrain = true, onlyGather = true, shareAccept = true, whatsNewShow = true, routesMine = true }
for k in pairs(GP.DEFAULTS) do
    check(listed[k] or notOnTab[k], k .. ": every setting on the tab is restored")
end
check(GP.db.hiddenWas == nil and GP.db.worldMap and GP.db.minimap, "hidden lines shown again")
check(GP.minimapButton:IsShown(), "the minimap button back")
check(#GP.db.routes == routesBefore and GP.db.minimapAngle == 123 and GP.db.sight == 40,
    "routes, the button's place and New route's slider kept")
GP.db.minimapAngle, GP.db.sight = angleBefore, GP.DEFAULTS.sight
GP:SetLineColor("minimap", 0.5, 0.5, 0.5)
check(GP.DEFAULTS.minimapColor[1] == 1, "changing a color after doesn't touch the defaults")
GP:RestoreDefaults()

STEP("range circle on the minimap")
check(GP.db.range == false and #Shown(GP.mm.ring) == 0, "off to start")
check(GP.db.rangeYards == 100 and ui.rangeYards and ui.rangeAlpha, "100 yards, with sliders")
Click(ui.rangeSwitch)
check(GP.db.range == true)
local ring = Shown(GP.mm.ring)
check(#ring == 64, "a full circle: the minimap shows 150 yards, so 100 fits")
local r = 100 * 70 / 150
for _, l in ipairs(ring) do
    check(near(math.sqrt(l.__from[1] ^ 2 + l.__from[2] ^ 2), r, 0.01), "100 yards from you")
end
local rc = GP.db.rangeColor
check(ring[1].__color[1] == rc[1] and near(ring[1].__color[4], 0.6), "in its color and opacity")
check(ui.rangeColor.fill.__color[1] == rc[1], "the square shows the color")
GP.db.rangeColor, GP.db.rangeAlpha = { 1, 0, 0.5 }, 30
GP:Changed()
ring = Shown(GP.mm.ring)
check(ring[1].__color[1] == 1 and ring[1].__color[3] == 0.5 and near(ring[1].__color[4], 0.3), "a new color and opacity")
check(ui.rangeColor.fill.__color[3] == 0.5)
Click(ui.minimapSwitch)
check(#Shown(GP.mm.pool) == 0 and #Shown(GP.mm.ring) == 64, "stays with the route lines off")
Click(ui.minimapSwitch)
GP.db.rangeYards = 200
GP:Changed()
check(#Shown(GP.mm.ring) == 0, "beyond the minimap's edge: nothing drawn")
VIEW_RADIUS = 300
GP:DrawMinimap()
check(#Shown(GP.mm.ring) == 64, "zoomed out it's back without forcing a redraw")
VIEW_RADIUS = 150
GP.db.rangeYards = 100
Click(ui.rangeSwitch)
check(#Shown(GP.mm.ring) == 0, "and off again")
GP.db.rangeColor, GP.db.rangeAlpha = { 0.25, 0.80, 1.00 }, 60

STEP("line color and opacity, each map on its own")
WorldMapFrame:SetMapID(E)
PLAYER.x, PLAYER.y = 0.5, 0.5
local herbs = GP.db.routes[1]
local function firstLine(pool) return Shown(pool)[1] end
GP:Changed()
check(GP.db.worldRouteColor and GP.db.minimapRouteColor, "routes keep their own color to start")
check(ui.worldColor.disabled and ui.minimapColor.disabled, "so the one-color squares are greyed out")
check(firstLine(pin.pool).__color[1] == herbs.color[1], "world map: the route's color")
Click(ui.worldRouteColor)
check(GP.db.worldRouteColor == false and not ui.worldColor.disabled, "own color off: the square can be clicked")
GP:SetLineColor("world", 0.1, 0.2, 0.3)
local c = firstLine(pin.pool).__color
check(c[1] == 0.1 and c[2] == 0.2 and c[3] == 0.3, "world map lines take the picked color")
check(ui.worldColor.fill.__color[1] == 0.1, "and the square shows it")
local m = firstLine(GP.mm.pool)
check(m and m.__color[1] == herbs.color[1], "the minimap keeps the route's color")
GP.db.worldAlpha = 40
GP:Changed()
check(near(firstLine(pin.pool).__color[4], 0.4), "world map opacity")
check(near(firstLine(GP.mm.pool).__color[4], 0.85), "the minimap's opacity is its own")
Click(ui.minimapRouteColor)
GP:SetLineColor("minimap", 0.9, 0.8, 0.7)
GP.db.minimapAlpha = 60
GP:Changed()
c = firstLine(GP.mm.pool).__color
check(c[1] == 0.9 and c[3] == 0.7 and near(c[4], 0.6), "minimap lines take their own color and opacity")
check(firstLine(pin.pool).__color[1] == 0.1, "world map unchanged")
Click(ui.worldRouteColor)
check(firstLine(pin.pool).__color[1] == herbs.color[1], "own color back on")
Click(ui.minimapRouteColor)
GP.db.worldAlpha, GP.db.minimapAlpha = 85, 85
GP:Changed()

STEP("direction arrows")
-- spacing along the loop, pure: a 100 x 100 square, an arrow every 100 pixels
local marks = GP.ArrowMarks({ 0, 100, 100, 0 }, { 0, 0, 100, 100 }, 4, 100)
check(#marks == 4, "one arrow per 100 pixels of the way round")
check(marks[1][1] == 50 and marks[1][2] == 0 and marks[1][3] == 1 and marks[1][4] == 0, "half a spacing in, pointing along the leg")
check(marks[2][1] == 100 and marks[2][2] == 50 and marks[2][4] == 1, "then round the corner")
check(marks[4][1] == 0 and marks[4][2] == 50 and marks[4][4] == -1, "and back to the start")
marks = GP.ArrowMarks({ 0, 100, 100, 0 }, { 0, 0, 100, 100 }, 4, 100, true)
check(#marks == 4 and marks[1][1] == 0 and marks[1][2] == 50 and marks[1][4] == 1, "reversed: the other way round")
check(#GP.ArrowMarks({ 0, 100, 100, 0 }, { 0, 0, 100, 100 }, 4, 40) == 10, "closer together")
check(#GP.ArrowMarks({ 0, 100 }, { 0, 0 }, 2, 10) == 0, "there and back (two stops): no arrows")
check(#GP.ArrowMarks({ 0, 0, 0 }, { 0, 0, 0 }, 3, 10) == 0, "stops on top of each other: no arrows")

check(GP.db.arrows == true and GP.db.arrowsReverse == false, "on to start, not reversed")
check(ui.arrowsSwitch and ui.arrowsReverse, "two switches on Display")
local herbPoints = herbs.points
herbs.points = { 0.4, 0.4, 0.6, 0.4, 0.6, 0.7, 0.4, 0.7 }
local wasShown = {}
for i, r in ipairs(GP.db.routes) do wasShown[i] = r.shown; r.shown = (r == herbs) end
WorldMapFrame:SetMapID(E)
GP:Changed()
local wa = Shown(pin.arrows)
check(#wa == 20, "world map: an arrow (two lines) every 80 pixels of an 800-pixel loop")
check(#Shown(pin.pool) == 4, "and the route's own lines are unchanged")
-- the first arrow sits 40 pixels along the top edge, pointing east (right)
check(near(wa[1].__to[1], 440 + 6, 0.01) and near(wa[1].__to[2], -266.8, 0.01), "the tip, ahead of its middle")
check(near(wa[1].__from[1], 440 - 6, 0.01) and near(math.abs(wa[1].__from[2] + 266.8), 7.2, 0.01), "the wings behind it")
check(wa[1].__to[1] == wa[2].__to[1] and wa[1].__to[2] == wa[2].__to[2], "two lines meeting at the tip")
check(wa[1].__color[1] == herbs.color[1] and near(wa[1].__color[4], 0.85) and wa[1].__thickness == 4,
    "in the line's color, opacity and width")
Click(ui.arrowsReverse)
check(GP.db.arrowsReverse == true)
wa = Shown(pin.arrows)
-- reversed, the first leg runs from the first stop down the west edge
check(#wa == 20 and near(wa[1].__to[1], 400, 0.01) and wa[1].__to[2] < wa[1].__from[2], "reversed: pointing down (south)")
Click(ui.arrowsReverse)

-- minimap: a square 50 yards round you, 23.3 pixels each way
local a, b = 50 / 1600, 50 / 1066
herbs.points = { 0.5 - a, 0.5 - b, 0.5 + a, 0.5 - b, 0.5 + a, 0.5 + b, 0.5 - a, 0.5 + b }
PLAYER.x, PLAYER.y = 0.5, 0.5
GP:Changed()
local ma = Shown(GP.mm.arrows)
local edge = 50 * 70 / 150
check(#ma == 10, "minimap: an arrow every 40 pixels of a 187-pixel loop")
check(near(ma[1].__to[1], -edge + 20 + 4.5, 0.01) and near(ma[1].__to[2], edge, 0.01), "the first along the north edge, pointing east")
check(ma[1].__thickness == 3, "as wide as the minimap's lines")
for _, l in ipairs(ma) do check(inside(l.__from[1], l.__from[2]) and inside(l.__to[1], l.__to[2]), "inside the minimap") end
GP.db.arrowsReverse = true
GP:DrawMinimap()
ma = Shown(GP.mm.arrows)
check(near(ma[1].__to[1], -edge, 0.01) and ma[1].__to[2] < ma[1].__from[2], "reversed without forcing a redraw: pointing south")
GP.db.arrowsReverse = false
-- an arrow that would stick out past the edge isn't drawn
herbs.points = { 0.5 - 3 * a, 0.5 - b, 0.5 + 3 * a, 0.5 - b, 0.5, 0.5 + b }
GP:Changed()
for _, l in ipairs(Shown(GP.mm.arrows)) do
    check(inside(l.__from[1], l.__from[2]) and inside(l.__to[1], l.__to[2]), "only arrows wholly on the minimap")
end
check(#Shown(GP.mm.arrows) > 0, "the ones inside still are")
Click(ui.arrowsSwitch)
check(GP.db.arrows == false and #Shown(GP.mm.arrows) == 0 and #Shown(pin.arrows) == 0, "off: no arrows anywhere")
check(#Shown(GP.mm.pool) > 0 and #Shown(pin.pool) > 0, "the lines stay")
Click(ui.arrowsSwitch)
check(#Shown(GP.mm.arrows) > 0, "back on")
Click(ui.minimapSwitch)
check(#Shown(GP.mm.arrows) == 0, "minimap lines off: its arrows go too")
Click(ui.minimapSwitch)
herbs.points = herbPoints
for i, r in ipairs(GP.db.routes) do r.shown = wasShown[i] end
GP:Changed()

STEP("time for a lap")
local lapRoute = { mapID = E, points = {}, length = 700 }
GP.db.speed = nil
check(GP:Speed() == 7 and GP:LapTime(lapRoute) == "about 2 min", "on foot: 7 yards a second")
lapRoute.length = 300
check(GP:LapTime(lapRoute) == "under a minute")
lapRoute.length = 7 * 60 * 75
check(GP:LapTime(lapRoute) == "about 1 h 15 min", "hours and minutes")
UNIT_SPEED = 7
check(GP:SampleSpeed() == false and GP.db.speed == nil, "on foot: nothing remembered")
UNIT_SPEED = 14
check(GP:SampleSpeed() == true and GP.db.speed == 14, "mounted: its speed is remembered")
check(GP:SampleSpeed() == false, "the same speed again: no change")
lapRoute.length = 14 * 60 * 6
check(GP:LapTime(lapRoute) == "about 6 min", "laps at that speed")
UNIT_SPEED = 7
GP:SampleSpeed()
check(GP.db.speed == 14, "kept after you get off")
UNIT_SPEED = SECRET
check(GP:SampleSpeed() == false and GP.db.speed == 14, "a hidden speed is left alone")
UNIT_SPEED = 7
GP:OpenConfig("routes")
local lapRow = ui.routeRows[1]
check(lapRow.info:GetText():find("\nAbout %d+ min a lap") or lapRow.info:GetText():find("\nUnder a minute a lap"),
    "the Routes tab shows it on the second line")
check(not lapRow.info:GetText():find("on foot", 1, true), "mounted speed known: no 'on foot'")
GP.db.speed = nil
GP:RefreshConfig()
check(lapRow.info:GetText():find("a lap on foot", 1, true), "otherwise it says on foot")

STEP("line to the route on the minimap")
local nx, ny, nd = GP.NearestOnLoop({ 0, 100, 100 }, { 10, 10, 50 }, 3, 50, 0)
check(nx == 50 and ny == 10 and nd == 10, "the nearest point can be along a leg")
nx, ny, nd = GP.NearestOnLoop({ 0, 100 }, { 10, 10 }, 2, -30, 50)
check(nx == 0 and ny == 10 and nd == 50, "or a stop")
check(GP.db.joinLine == true and ui.joinSwitch, "on to start, with a switch")
local wasShown2 = {}
for i, r in ipairs(GP.db.routes) do wasShown2[i] = r.shown; r.shown = (r == herbs) end
local herbPoints2 = herbs.points
-- a loop 100 yards north of you: 46.7 pixels up
local yn = 100 / 1066
herbs.points = { 0.45, 0.5 - yn, 0.55, 0.5 - yn, 0.5, 0.5 - 3 * yn }
PLAYER.x, PLAYER.y = 0.5, 0.5
GP:Changed()
local jl = Shown(GP.mm.join)
check(#jl > 2, "dashes toward the route")
local up = 100 * 70 / 150
for _, l in ipairs(jl) do
    check(near(l.__from[1], 0, 0.01) and near(l.__to[1], 0, 0.01) and l.__to[2] > l.__from[2], "straight up (north)")
    check(l.__to[2] <= up + 0.01, "no further than the route")
end
check(near(jl[1].__from[2], 0, 0.01) and near(jl[1].__to[2], 6, 0.01) and near(jl[2].__from[2], 10, 0.01), "6 on, 4 off")
check(jl[1].__color[1] == herbs.color[1] and jl[1].__thickness == 2, "the route's color, a little thinner")
-- far away (500 yards north): dashes go to the minimap's edge
yn = 500 / 1066
herbs.points = { 0.45, 0.5 - yn, 0.55, 0.5 - yn, 0.5, 0.5 - 2 * yn }
GP:Changed()
jl = Shown(GP.mm.join)
check(#jl > 0 and jl[#jl].__to[2] > 69 - 10 and jl[#jl].__to[2] <= 69.01, "a route off the minimap: up to its edge")
-- on the route: no line
yn = 10 / 1066
herbs.points = { 0.45, 0.5 - yn, 0.55, 0.5 - yn, 0.5, 0.5 - 30 * yn }
GP:Changed()
check(#Shown(GP.mm.join) == 0, "within 20 yards of the route: no line")
herbs.points = { 0.45, 0.5 - 100 / 1066, 0.55, 0.5 - 100 / 1066, 0.5, 0.5 - 300 / 1066 }
GP:Changed()
check(#Shown(GP.mm.join) > 0)
Click(ui.joinSwitch)
check(GP.db.joinLine == false and #Shown(GP.mm.join) == 0, "switched off")
GP.db.joinLine = true
GP:DrawMinimap()
check(#Shown(GP.mm.join) > 0, "back on, without forcing a redraw")
Click(ui.minimapSwitch)
check(#Shown(GP.mm.join) == 0, "minimap lines off: it goes too")
Click(ui.minimapSwitch)
PLAYER.x = 0.5 + 0.0005
GP:DrawMinimap()
check(#Shown(GP.mm.join) > 0, "follows you as you move")
PLAYER.x = 0.5
herbs.points = herbPoints2
for i, r in ipairs(GP.db.routes) do r.shown = wasShown2[i] end
GP:Changed()

---------------------------------------------------------------------------
STEP("TomTom waypoint")
do
    check(GP.NextStop(4, 4) == 1 and GP.NextStop(4, 2) == 3, "next stop goes round the loop")
    check(GP.NextStop(4, 1, true) == 4 and GP.NextStop(4, 3, true) == 2, "and the other way reversed")
    local k, d = GP.NearestStop({ 0, 100, 100 }, { 0, 0, 50 }, 3, 90, 40)
    check(k == 3 and near(d, math.sqrt(200)), "the nearest stop")

    check(GP.db.tomtom == false and ui.tomtomSwitch, "off to start, with a switch")
    check(not GP:HasTomTom(), "no TomTom here yet")
    GP:ToggleTomTom()
    check(GP.db.tomtom == false and logHas("needs the |cffffd100TomTom|r addon"), "/gpf tomtom without TomTom says so")
    GP:OpenConfig("display")
    check(ui.tomtomSwitch:GetAlpha() < 1, "greyed out without TomTom")

    -- a fake TomTom that remembers its waypoints
    local points, nextUid, removed = {}, 0, 0
    TomTom = {
        AddWaypoint = function(self, m, x, y, opts)
            nextUid = nextUid + 1
            points[nextUid] = { m = m, x = x, y = y, opts = opts }
            return nextUid
        end,
        RemoveWaypoint = function(self, uid) if points[uid] then points[uid] = nil; removed = removed + 1 end end,
    }
    local function current()
        local uid, n = nil, 0
        for u in pairs(points) do uid = u; n = n + 1 end
        check(n <= 1, "never more than one waypoint")
        return uid and points[uid]
    end
    GP:RefreshConfig()
    check(ui.tomtomSwitch:GetAlpha() == 1, "not greyed out with TomTom")

    local wasShown3 = {}
    for i, r in ipairs(GP.db.routes) do wasShown3[i] = r.shown; r.shown = (r == herbs) end
    local kept = herbs.points
    -- a square 200 x 200 yards: stops at (400, 400), (600, 400), (600, 600), (400, 600) yards
    local function P(xy, yy) return xy / 1600, yy / 1066 end
    local x1, y1 = P(400, 400); local x2, y2 = P(600, 400); local x3, y3 = P(600, 600); local x4, y4 = P(400, 600)
    herbs.points = { x1, y1, x2, y2, x3, y3, x4, y4 }
    PLAYER.x, PLAYER.y = P(380, 610)   -- by stop 4
    GP:UpdateWaypoint()
    check(current() == nil, "nothing while it's off")
    Click(ui.tomtomSwitch)
    check(GP.db.tomtom == true, "switched on")
    local wp = current()
    check(wp and wp.m == E and wp.x == x4 and wp.y == y4, "points to the nearest stop")
    check(wp.opts.title == herbs.name .. " - stop 4 of 4" and wp.opts.crazy and wp.opts.persistent == false
        and wp.opts.cleardistance == 0, "titled, with the arrow, not saved, not cleared by TomTom")
    GP:UpdateWaypoint()
    check(current() == wp and removed == 0, "left alone while you ride to it")
    PLAYER.x, PLAYER.y = P(405, 590)   -- within 20 yards of stop 4
    GP:UpdateWaypoint()
    wp = current()
    check(wp.x == x1 and wp.y == y1 and removed == 1, "arrived: moves on to the next stop round the loop")
    PLAYER.x, PLAYER.y = P(500, 400)   -- half way along
    GP:UpdateWaypoint()
    check(current() == wp, "not moved on half way there, though stop 2 is as near")
    PLAYER.x, PLAYER.y = P(410, 405)
    GP:UpdateWaypoint()
    check(current().x == x2 and current().y == y2, "then stop 2")

    GP.db.arrowsReverse = true
    PLAYER.x, PLAYER.y = P(598, 402)
    GP:UpdateWaypoint()
    check(current().x == x1 and current().y == y1, "reversed arrows: back the other way")
    GP.db.arrowsReverse = false

    -- went far off: starts again at the nearest stop
    PLAYER.x, PLAYER.y = P(400, 400)
    GP:UpdateWaypoint()   -- arrived at 1: on to 2
    check(current().x == x2)
    PLAYER.x, PLAYER.y = P(400, 900)   -- 300 yards south of stop 4, 360 from stop 2
    GP:UpdateWaypoint()
    check(current().x == x2, "not yet: stop 4 isn't half as far")
    PLAYER.x, PLAYER.y = P(380, 700)   -- stop 4 is 102 yards away, stop 2 over 300
    GP:UpdateWaypoint()
    check(current().x == x4 and current().y == y4, "lost: back to the nearest stop")

    -- a rebuilt route (stops moved) starts again
    local x5, y5 = P(390, 690)
    herbs.points = { x1, y1, x2, y2, x3, y3, x5, y5 }
    GP:UpdateWaypoint()
    check(current().y ~= y4, "the old stop is gone")
    check(current().x == x1 and current().y == y1, "within 20 yards of the new stop 4: on to stop 1")
    herbs.points = { x1, y1, x2, y2, x3, y3, x4, y4 }

    -- another zone, a hidden route, off
    PLAYER.map = W
    GP:UpdateWaypoint()
    check(current() == nil, "another zone: no waypoint")
    PLAYER.map = E
    GP:UpdateWaypoint()
    check(current() ~= nil, "back")
    GP:SetRouteShown(herbs, false)
    check(current() == nil, "route hidden: gone")
    GP:SetRouteShown(herbs, true)
    check(current() ~= nil)
    GP:ToggleTomTom()
    check(GP.db.tomtom == false and current() == nil, "/gpf tomtom turns it off")
    SlashCmdList.GATHERPATHFOREVER("tomtom")
    check(GP.db.tomtom == true and current() ~= nil, "and on")
    GP:RestoreDefaults()
    check(GP.db.tomtom == false and current() == nil, "Restore defaults turns it off")
    -- TomTom errors don't break anything
    GP.db.tomtom = true
    TomTom.AddWaypoint = function() error("boom") end
    GP:UpdateWaypoint()
    check(GP.wp and GP.wp.uid == nil, "a TomTom error is caught")
    TomTom = nil
    GP:UpdateWaypoint()
    check(GP.wp == nil, "TomTom gone: cleared")
    GP.db.tomtom = false

    herbs.points = kept
    for i, r in ipairs(GP.db.routes) do r.shown = wasShown3[i] end
    PLAYER.x, PLAYER.y = 0.5, 0.5
    GP:Changed()
end

---------------------------------------------------------------------------
STEP("HUD in the middle of the screen")
do
    check(GP.db.hud == false and GP.db.hudRotate == true and GP.db.hudNodes == true, "off to start, turning, with nodes")
    check(GP.db.hudSize == 320 and GP.db.hudYards == 150 and GP.db.hudAlpha == 60 and GP.db.hudY == 0)
    check(GP.db.hudCombat == true and GP.db.hudPicked == true and GP.db.hudPickedHide == false
        and GP.db.hudRespawn == 10, "shown in combat, picked nodes marked for 10 minutes")
    GP:Changed()
    check(not (GP.hud and GP.hud:IsShown()), "nothing on screen while it's off")
    -- a route of its own, the others hidden
    local wasShown = {}
    for i, r in ipairs(GP.db.routes) do wasShown[i] = r.shown; r.shown = false end
    local hr = { id = 999, mapID = E, name = "HUD test", shown = true, color = { 0.2, 0.4, 0.6 },
        kinds = { Mining = { ["Copper Vein"] = true } },
        points = { 0.4 + 100 / 1600, 0.4, 0.4 + 100 / 1600, 0.4 + 50 / 1066 } }
    table.insert(GP.db.routes, hr)
    PLAYER.x, PLAYER.y = 0.4, 0.4
    SlashCmdList.GATHERPATHFOREVER("hud")
    check(GP.db.hud == true and logHas("HUD on"), "/gpf hud turns it on")
    SlashCmdList.GATHERPATHFOREVER("hud on")
    check(GP.db.hud == true, "/gpf hud on leaves it on")
    SlashCmdList.GATHERPATHFOREVER("HUD Off")
    check(GP.db.hud == false and logHas("HUD off."), "/gpf hud off turns it off")
    SlashCmdList.GATHERPATHFOREVER("hud off")
    check(GP.db.hud == false, "and leaves it off")
    SlashCmdList.GATHERPATHFOREVER("hud on")
    check(GP.db.hud == true, "/gpf hud on turns it on")
    local hud = GP.hud
    check(hud and hud:IsShown(), "shown with a route in your zone")
    check(hud.__parent == UIParent, "on UIParent, not a Blizzard frame")
    local pt = hud.__points[#hud.__points]
    check(pt[1] == "CENTER" and pt[2] == UIParent and pt[4] == 0 and pt[5] == 0, "in the middle of the screen")
    check(hud.__w == 320 and near(hud:GetAlpha(), 0.6), "320 wide at 60%")
    -- 100 yards east, 150 yards to the edge of a 160 radius
    local k = 160 / 150
    local lines = Shown(hud.pool)
    check(#lines == 1, "two stops: one line")
    check(near(lines[1].__from[1], 100 * k, 0.01) and near(lines[1].__from[2], 0, 0.01), "facing north: east is right")
    check(lines[1].__color[1] == 0.2 and lines[1].__thickness == GP.db.minimapWidth, "the minimap's look")
    check(#Shown(hud.ring) == 64, "a faint ring round the edge")
    local me = Shown(hud.me)
    check(#me == 2 and me[1].__to[2] > 0 and near(me[1].__to[1], 0, 0.01), "you: an arrow pointing up")
    -- turns with you even when the minimap doesn't
    CVARS.rotateMinimap = "0"
    FACING = math.pi / 2
    Tick(0.05)
    lines = Shown(hud.pool)
    check(near(lines[1].__from[1], 0, 0.01) and near(lines[1].__from[2], -100 * k, 0.01), "facing west: east is behind you")
    me = Shown(hud.me)
    check(me[1].__to[2] > 0 and near(me[1].__to[1], 0, 0.01), "your arrow still points up")
    -- north up
    Click((function() GP:OpenConfig("hud") return ui.hudRotate end)())
    check(GP.config.currentTab == "hud" and GP.db.hudRotate == false, "the HUD tab's Turn with me switch")
    lines = Shown(hud.pool)
    check(near(lines[1].__from[1], 100 * k, 0.01) and near(lines[1].__from[2], 0, 0.01), "north up: east is right")
    me = Shown(hud.me)
    check(me[1].__to[1] < 0 and near(me[1].__to[2], 0, 0.01), "your arrow points west")
    GP.db.hudRotate = true
    FACING = 0
    -- moving redraws it
    PLAYER.x = 0.4 + 50 / 1600
    Tick(0.05)
    lines = Shown(hud.pool)
    check(near(lines[1].__from[1], 50 * k, 0.01), "follows you as you move")
    PLAYER.x = 0.4
    -- nodes: Copper Vein at 0.3,0.3 and 0.3,0.7 are in reach at 400 yards, 0.7,0.7 isn't
    GP.db.hudYards = 400
    GP:Changed()
    local dots = Shown(hud.dots)
    check(#dots == 2, "the route's nodes in reach as dots")
    local d1 = dots[1]
    check(d1.__color[1] == GP.HUD_KIND_COLORS.Mining[1] and d1.__thickness == GP.HUD_DOT, "ore colored dots")
    for _, d in ipairs(dots) do
        local x, y = (d.__from[1] + d.__to[1]) / 2, d.__from[2]
        check(math.sqrt(x * x + y * y) <= 160, "inside the HUD")
    end
    GP:SetSkipped("Copper Vein", true)
    check(#Shown(hud.dots) == 0, "skipped nodes go")
    GP:SetSkipped("Copper Vein", false)
    check(#Shown(hud.dots) == 2, "and come back")
    gm:Add(E, "Mining", 10, 0.35, 0.40)
    check(#Shown(hud.dots) == 3, "a node GatherMate2 finds shows up")
    gm:Delete(E, "Mining", 0.35, 0.40)
    check(#Shown(hud.dots) == 2, "a deleted one goes")
    for i = #hr.points, 5, -1 do hr.points[i] = nil end   -- the found node joined the route: back to two stops
    -- picked nodes: GatherMate2 adding a node where you stand means you gathered it
    local function rings() local n = 0; for _, d in ipairs(Shown(hud.dots)) do if d.__thickness == 1.5 then n = n + 1 end end return n end
    check(rings() == 0 and #GP.db.picked == 0, "nothing picked yet")
    PLAYER.x, PLAYER.y = 0.3, 0.3
    local now = time()
    local two = { unpack(hr.points) }
    gm:Delete(E, "Mining", 0.3, 0.3)
    gm:Add(E, "Mining", 10, 0.3, 0.3)
    hr.points = { unpack(two) }   -- it may have joined the route: back to two stops
    PLAYER.x, PLAYER.y = 0.4, 0.4
    GP:Changed()
    check(#GP.db.picked == 1 and GP.db.picked[1][1] == E and GP.db.picked[1][4] == "Mining", "picking it is remembered")
    check(rings() == GP.HUD_PICKED_SIDES and #Shown(hud.dots) == 1 + GP.HUD_PICKED_SIDES,
        "the picked node is an empty ring, the other a dot")
    -- a node someone else shares from far away isn't one you picked
    gm:Add(E, "Mining", 10, 0.36, 0.40)
    check(#GP.db.picked == 1, "a node added away from you isn't picked")
    gm:Delete(E, "Mining", 0.36, 0.40)
    hr.points = { unpack(two) }
    -- hidden instead
    Click((function() GP:OpenConfig("hud") return ui.hudPickedHide end)())
    check(GP.db.hudPickedHide == true and rings() == 0 and #Shown(hud.dots) == 1, "Hide picked nodes")
    Click(ui.hudPickedHide)
    -- marks off
    Click(ui.hudPicked)
    check(GP.db.hudPicked == false and rings() == 0 and #Shown(hud.dots) == 2, "Mark picked nodes off: plain dots")
    Click(ui.hudPicked)
    check(rings() == GP.HUD_PICKED_SIDES)
    -- the mark runs out after the respawn time
    FAKE_CLOCK = now + 9 * 60
    Tick(0.05)
    check(rings() == GP.HUD_PICKED_SIDES, "still picked after 9 minutes")
    FAKE_CLOCK = now + 10 * 60 + 1
    Tick(0.05)
    check(rings() == 0 and #Shown(hud.dots) == 2 and #GP.db.picked == 0, "back to a dot after 10")
    -- kept over a reload, junk dropped
    GatherPathForeverDB.picked = { { E, 0.3, 0.3, "Mining", FAKE_CLOCK }, { "x" }, 5 }
    GP:LoadSettings()
    check(#GP.db.picked == 1, "saved marks load, broken ones are dropped")
    GP.db.picked = {}
    GP:Changed()
    -- the same vein saved twice in one place is one dot
    check(#Shown(hud.dots) == 2)
    gm:Add(E, "Mining", 10, 0.3 + 5 / 1600, 0.3)
    hr.points = { unpack(two) }
    GP:Changed()
    check(#Shown(hud.dots) == 2, "a duplicate 5 yards away: still one dot")
    gm:Add(E, "Mining", 11, 0.3 + 5 / 1600, 0.3 + 5 / 1066, true)   -- Tin there is another node
    hr.kinds.Mining["Tin Vein"] = true
    GP.nodeVersion = GP.nodeVersion + 1
    GP:Changed()
    check(#Shown(hud.dots) == 3, "a different kind in the same place keeps its own dot")
    hr.kinds.Mining["Tin Vein"] = nil
    gm.gmdbs.Mining[E][gm:EncodeLoc(0.3 + 5 / 1600, 0.3 + 5 / 1066)] = nil
    -- Combine duplicate nodes runs GatherMate2's own cleanup; its deletes don't take stops out of routes
    local cleaned, running = 0, false
    gm.IsCleanupRunning = function() return running end
    gm.CleanupDB = function(self)
        cleaned = cleaned + 1
        running = true
        local stops = #hr.points
        hr.sight = 0
        hr.points[#hr.points + 1] = 0.3 + 5 / 1600; hr.points[#hr.points + 1] = 0.3
        self:Delete(E, "Mining", 0.3 + 5 / 1600, 0.3)
        check(#hr.points == stops + 2, "a duplicate GatherMate2 removes keeps its route stop")
        running = false
        self:Send("GatherMate2Cleanup")
    end
    Click((function() GP:OpenConfig("display") return ui.combine end)())
    check(cleaned == 0, "asks first")
    Click(GP.confirmWindow.yes)
    check(cleaned == 1 and logHas("duplicate nodes combined") and not GP.combining, "Combine runs GatherMate2's cleanup")
    SlashCmdList.GATHERPATHFOREVER("combine")
    check(cleaned == 2, "/gpf combine")
    hr.sight = nil
    hr.points = { unpack(two) }
    gm.CleanupDB = function() error("boom") end
    check(GP:CombineDuplicates() == false and not GP.combining and logHas("couldn't combine"), "a GatherMate2 error is caught")
    gm.CleanupDB, gm.IsCleanupRunning = nil, nil
    check(GP:CombineDuplicates() == false, "an old GatherMate2 without it")
    GP:Changed()
    Click(ui.hudNodes)
    check(GP.db.hudNodes == false and #Shown(hud.dots) == 0, "Show nodes off")
    Click(ui.hudNodes)
    -- zoomed in, the line is cut at the edge
    GP.db.hudYards = 50
    GP:Changed()
    lines = Shown(hud.pool)
    check(#lines == 0 and #Shown(hud.dots) == 0, "100 yards away is off a 50 yard HUD")
    GP.db.hudYards = 150
    -- size, height and opacity
    GP.db.hudSize, GP.db.hudY, GP.db.hudAlpha = 400, -120, 30
    GP:Changed()
    pt = hud.__points[#hud.__points]
    check(hud.__w == 400 and pt[5] == -120 and near(hud:GetAlpha(), 0.3), "bigger, lower, fainter")
    lines = Shown(hud.pool)
    check(near(lines[1].__from[1], 100 * 200 / 150, 0.01), "same yards, more pixels")
    GP.db.hudSize, GP.db.hudY, GP.db.hudAlpha = 320, 0, 60
    -- arrows need 3 stops
    hr.points = { 0.4 + 60 / 1600, 0.4, 0.4 + 60 / 1600, 0.4 + 60 / 1066, 0.4 - 60 / 1600, 0.4 + 60 / 1066 }
    GP:Changed()
    check(#Shown(hud.arrows) > 0, "direction arrows on the HUD")
    GP.db.arrows = false
    GP:Changed()
    check(#Shown(hud.arrows) == 0, "not with arrows off")
    GP.db.arrows = true
    -- line to the route: far from it
    hr.points = { 0.4 + 100 / 1600, 0.4, 0.4 + 100 / 1600, 0.4 + 50 / 1066 }
    GP:Changed()
    check(#Shown(hud.join) > 0, "dashes toward the route")
    -- combat: stays up, unless Show in combat is off
    IN_COMBAT = true
    FireEvent("PLAYER_REGEN_DISABLED")
    check(hud:IsShown(), "shown in combat")
    Click(ui.hudCombat)
    check(GP.db.hudCombat == false and not hud:IsShown(), "Show in combat off: hidden in combat")
    IN_COMBAT = false
    FireEvent("PLAYER_REGEN_ENABLED")
    check(hud:IsShown(), "back after")
    Click(ui.hudCombat)
    check(GP.db.hudCombat == true)
    -- flights, other zones
    UnitOnTaxi = function() return true end
    GP:Changed()
    check(not hud:IsShown(), "hidden on a flight")
    UnitOnTaxi = nil
    PLAYER.map = W
    GP.db.hudFree = false
    GP:Changed()
    check(not hud:IsShown(), "hidden with no route in your zone (Without a route off)")
    PLAYER.map = E
    hr.shown = false
    GP:Changed()
    check(not hud:IsShown(), "hidden with the route hidden")
    -- Without a route: every herb and ore node in the zone, no lines
    check(GP.DEFAULTS.hudFree == true, "Without a route is on to start")
    Click(ui.hudFree)
    check(GP.db.hudFree == true, "the HUD tab's Without a route switch")
    local wasYards = GP.db.hudYards
    GP.db.hudYards = 400
    PLAYER.x, PLAYER.y = 0.5, 0.5
    GP:Changed()
    check(hud:IsShown(), "shown without a route")
    local dots = Shown(hud.dots)
    check(#dots > 0 and #Shown(hud.pool) == 0 and #Shown(hud.arrows) == 0, "node dots, but no line or arrows")
    local kinds = {}
    for _, nd in ipairs(GP:HudNodes(GP:FreeRoute(E))) do kinds[nd[3]] = (kinds[nd[3]] or 0) + 1 end
    local want = {}
    for _, e in ipairs(GP:ZoneNodes(E)) do want[e.kind] = (want[e.kind] or 0) + e.count end
    check(kinds["Herb Gathering"] == want["Herb Gathering"] and kinds.Mining == want.Mining and want.Mining > 0,
        "every herb and ore node in Elwynn")
    PLAYER.map = W
    GP:Changed()
    local wN = 0
    for _, e in ipairs(GP:ZoneNodes(W)) do wN = wN + e.count end
    check(hud:IsShown() and wN > 0 and #GP:HudNodes(GP:FreeRoute(W)) == wN, "Westfall's nodes")
    GP.db.hudNodes = false
    GP:Changed()
    check(not hud:IsShown(), "nothing to show with Show nodes off")
    GP.db.hudNodes = true
    local wName = GP:ZoneNodes(W)[1].name
    GP.db.skip[wName] = true
    GP.nodeVersion = GP.nodeVersion + 1
    check(#GP:HudNodes(GP:FreeRoute(W)) < wN, "skipped nodes left off")
    GP.db.skip[wName] = nil
    GP.nodeVersion = GP.nodeVersion + 1
    PLAYER.map = E
    GP.db.hudYards = wasYards
    GP.db.hudFree = false
    GP:Changed()
    check(not hud:IsShown())
    GP.db.hudFree = true
    hr.shown = true
    GP:Changed()
    check(hud:IsShown())
    -- Only my professions: a miner sees only ore without a route, both with both or neither
    do
        GP.db.hudYards = 400
        PLAYER.x, PLAYER.y = 0.5, 0.5
        hr.shown = false
        local function KindsShown()
            local k = {}
            for _, nd in ipairs(GP:HudNodes(GP:FreeRoute(E))) do k[nd[3]] = true end
            return k
        end
        check(GP.DEFAULTS.hudMine == true, "Only my professions is on to start")
        local k = KindsShown()
        check(k["Herb Gathering"] and k.Mining, "no gathering profession: both")
        local profs = { 186 }   -- skill lines: Mining
        GetProfessions = function() return profs[1] and 1 or nil, profs[2] and 2 or nil end
        GetProfessionInfo = function(i) return "P", 0, 1, 300, 1, 0, profs[i] end
        GP.gatherKinds = nil
        check(GP:GatherKinds().Mining and not GP:GatherKinds()["Herb Gathering"], "Mining read from its skill line")
        k = KindsShown()
        check(k.Mining and not k["Herb Gathering"], "Mining only: no herbs")
        local ore = GP:HudNodes(GP:FreeRoute(E))[1]
        PLAYER.x, PLAYER.y = ore[1], ore[2]   -- stand by a vein
        GP:Changed()
        local before = #Shown(hud.dots)
        check(hud:IsShown() and before > 0, "the HUD shows the ore")
        profs = { 182, 186 }
        FireEvent("SKILL_LINES_CHANGED")
        k = KindsShown()
        check(k.Mining and k["Herb Gathering"], "learned Herbalism too: both")
        check(#Shown(hud.dots) > before, "and the HUD redraws with the herbs straight away")
        profs = { 182, 393 }   -- Herbalism and Skinning
        FireEvent("SKILL_LINES_CHANGED")
        k = KindsShown()
        check(k["Herb Gathering"] and not k.Mining, "Herbalism only: no ore")
        Click(ui.hudMine)
        check(GP.db.hudMine == false, "the HUD tab's Only my professions switch")
        k = KindsShown()
        check(k["Herb Gathering"] and k.Mining, "switched off: both")
        Click(ui.hudMine)
        check(GP.db.hudMine == true)
        -- no profession API: the Find Minerals spell
        GetProfessions, GetProfessionInfo = nil, nil
        local wasKnown = IsSpellKnown
        IsSpellKnown = function(id) return id == 2580 end
        FireEvent("SPELLS_CHANGED")
        k = KindsShown()
        check(k.Mining and not k["Herb Gathering"], "Find Minerals known: ore only")
        -- an API that errors counts as nothing known
        IsSpellKnown = function() error("secret") end
        FireEvent("SPELLS_CHANGED")
        k = KindsShown()
        check(k.Mining and k["Herb Gathering"], "can't tell: both")
        -- at login the professions may not be loaded yet: nothing known is asked again after a while
        IsSpellKnown = wasKnown
        GP.gatherKinds = nil
        check(next(GP:GatherKinds()) == nil, "nothing known yet")
        profs = { 186 }
        GetProfessions = function() return profs[1] and 1 or nil, profs[2] and 2 or nil end
        GetProfessionInfo = function(i) return "P", 0, 1, 300, 1, 0, profs[i] end
        check(next(GP:GatherKinds()) == nil, "not asked again at once")
        FAKE_CLOCK = FAKE_CLOCK + GP.GATHER_RETRY
        k = KindsShown()
        check(k.Mining and not k["Herb Gathering"], "Mining found on a later look, with no event")
        FAKE_CLOCK = FAKE_CLOCK + GP.GATHER_RETRY
        profs = { 182 }
        check(GP:GatherKinds().Mining, "something known: kept until an event")
        GetProfessions, GetProfessionInfo = nil, nil
        GP.gatherKinds = nil
        GP.db.hudYards = wasYards
        hr.shown = true
        GP:Changed()
    end
    -- off from the tab, and /gpf hud
    Click(ui.hudSwitch)
    check(GP.db.hud == false and not hud:IsShown(), "Show the HUD off")
    SlashCmdList.GATHERPATHFOREVER("hud")
    check(GP.db.hud == true and hud:IsShown())
    -- the key binding
    check(BINDING_HEADER_GATHERPATHFOREVER == "GatherPath Forever" and BINDING_NAME_GATHERPATHFOREVER_HUD ~= nil,
        "names in the Key Bindings menu")
    local xml = assert(io.open("Bindings.xml")):read("*a")
    check(xml:find('name="GATHERPATHFOREVER_HUD"', 1, true) and xml:find("GatherPathForever_ToggleHud()", 1, true),
        "Bindings.xml calls the toggle")
    GatherPathForever_ToggleHud()
    check(GP.db.hud == false and not hud:IsShown() and logHas("HUD off"), "the key turns it off")
    GatherPathForever_ToggleHud()
    check(GP.db.hud == true and hud:IsShown(), "and on")
    GP.db.hudCombat, GP.db.hudPicked, GP.db.hudPickedHide, GP.db.hudRespawn = false, false, true, 25
    GP:RestoreDefaults()
    check(GP.db.hudCombat == true and GP.db.hudPicked == true and GP.db.hudPickedHide == false
        and GP.db.hudRespawn == 10, "Restore defaults puts the new HUD settings back")
    check(GP.db.hud == false and not hud:IsShown(), "Restore defaults turns it off")
    -- tidy up
    table.remove(GP.db.routes)
    for i, r in ipairs(GP.db.routes) do r.shown = wasShown[i] end
    PLAYER.x, PLAYER.y = 0.5, 0.5
    GP:Changed()
end

---------------------------------------------------------------------------
STEP("timed runs")
do
    local speedWas = GP.db.speed
    GP.db.speed = 1.5   -- 1.5 yards a second: 5 minutes is 450 yards
    -- the slider on New route
    GP:OpenConfig("new")
    Click(ui.myZone)
    check(ui.minutesSlider and ui.minutesSlider:GetValue() == 0, "Lap time starts on the whole zone")
    check(ui.minutesSlider.valueText:GetText() == "Whole zone")
    Click(SwitchFor("Peacebloom"))
    Click(SwitchFor("Silverleaf"))
    ui.sightSlider:SetValue(0)
    ui.minutesSlider:SetValue(5)
    check(ui.minutesSlider.valueText:GetText() == "5 min")
    ui.newName:SetText("Short run")
    Click(ui.makeButton)
    RunJobs()
    local run
    for _, r in ipairs(GP.db.routes) do if r.name == "Short run" then run = r end end
    check(run and run.minutes == 5, "made with its time")
    local total = #GP:CollectNodes(E, run.kinds)
    check(run.allNodes == total and run.nodes >= 3 and run.nodes < total, "some of the nodes, not all")
    check(run.length <= 450 + 1, "a lap fits 5 minutes")
    check(logHas("A 5 min run: the busiest " .. run.nodes .. " of " .. total .. " nodes."), "chat says so")
    GP:OpenConfig("routes")
    -- New route opens blank again, Edit fills it in
    GP:OpenConfig("new")
    check(ui.minutesSlider:GetValue() == 0, "blank again")
    GP:EditRouteInWindow(run)
    check(ui.minutesSlider:GetValue() == 5, "Edit shows its time")
    -- more time: more nodes
    ui.minutesSlider:SetValue(20)
    Click(ui.makeButton)
    RunJobs()
    check(run.minutes == 20 and run.nodes == total and run.allNodes == total, "20 minutes: every node fits")
    local whole = run.length
    -- back to the whole zone
    GP:EditRouteInWindow(run)
    ui.minutesSlider:SetValue(0)
    Click(ui.makeButton)
    RunJobs()
    check(run.minutes == nil and run.allNodes == nil and run.nodes == total, "Whole zone: no time")
    check(near(run.length, whole, 1), "the same loop as a long enough timed one")
    -- rebuild keeps the time
    GP:EditRoute(run, { kinds = run.kinds, name = run.name, sight = 0, minutes = 5 })
    RunJobs()
    local n5 = run.nodes
    GP:RebuildRoute(run)
    RunJobs()
    check(run.minutes == 5 and run.nodes == n5 and run.length <= 451, "Rebuild keeps it a 5 min run")
    -- new nodes don't stretch a timed run
    local before = #run.points
    gm:Add(E, "Herb Gathering", 1, 0.405, 0.30)
    check(#run.points == before, "a node found later waits for Rebuild")
    gm:Delete(E, "Herb Gathering", 0.405, 0.30)
    -- a failed edit puts the time back
    local kinds = run.kinds
    GP:EditRoute(run, { kinds = { Mining = { ["Tin Vein"] = true } }, name = run.name, sight = 0, minutes = 0 })
    RunJobs()
    check(run.minutes == 5 and run.kinds == kinds, "no loop: the route stays a 5 min run")
    -- the Routes row says so
    GP:OpenConfig("routes")
    local found = false
    for _, row in ipairs(ui.routeRows or {}) do
        local t = row.info and row.info:GetText() or ""
        if t:find("(5 min run)", 1, true) then found = true end
    end
    check(found, "the row shows (5 min run)")
    GP:DeleteRoute(run)
    GP.db.speed = speedWas
    GP:Changed()
end

---------------------------------------------------------------------------
STEP("taboo areas")
do
    local r1 = GP.db.routes[1]
    local kept = { points = { unpack(r1.points) }, nodes = r1.nodes, length = r1.length, kinds = r1.kinds, sight = r1.sight }
    -- a route to every Peacebloom and Silverleaf, straight through the middle
    r1.kinds, r1.sight = { ["Herb Gathering"] = { Peacebloom = true, Silverleaf = true } }, 0
    check(GP:RebuildRoute(r1))
    RunJobs()
    local before = r1.nodes
    local function legsThrough(route, mapID)
        local walls = GP.WallsFor(mapID)
        local w, h = GP:MapYards(mapID)
        local p, n, bad = route.points, GP:NodeCount(route), 0
        for i = 1, n do
            local j = i % n + 1
            if walls:Blocked({ p[2 * i - 1] * w, p[2 * i] * h }, { p[2 * j - 1] * w, p[2 * j] * h }) then bad = bad + 1 end
        end
        return bad
    end

    -- the window: a Taboo areas tab
    GP:OpenConfig("taboo")
    check(GP.config.currentTab == "taboo" and ui.tabooZone.getter() == E, "a Taboo areas tab, on your zone")
    check(ui.tabooEmpty:GetText():find("No taboo areas in Elwynn Forest", 1, true), "none yet")
    check(ui.tabooShow:IsOn(), "shown on the world map to start")

    -- draw one: a band down the middle, over the Peacebloom at 0.5, 0.4
    IN_COMBAT = true
    check(not GP:StartTaboo(E) and logHas("in combat"), "not in combat")
    IN_COMBAT = false
    Click(ui.tabooDraw)
    check(GP.drawing and GP.drawing.mapID == E, "drawing in Elwynn")
    check(WorldMapFrame:IsShown() and WorldMapFrame:GetMapID() == E, "on the world map, on that zone")
    check(not GP.config:IsShown(), "the window gets out of the way")
    check(GP.drawBar:IsShown() and GP.drawBar.finish.disabled, "a bar on the map; Finish waits for 3 corners")
    check(ClickMap("LeftButton", 0.47, 0.30) and ClickMap("LeftButton", 0.53, 0.30), "left-clicks are corners")
    check(GP.drawBar.title:GetText():find("2 corners", 1, true))
    check(ClickMap("LeftButton", 0.9, 0.9) and ClickMap("RightButton"), "right-click takes the last one back")
    check(#GP.drawing.pts == 4)
    ClickMap("LeftButton", 0.53, 0.58)
    ClickMap("LeftButton", 0.47, 0.58)
    check(not GP.drawBar.finish.disabled and GP.drawBar.title:GetText():find("4 corners", 1, true), "Finish with 3 or more")
    check(#Shown(GP.provider.pin.draft) >= 3, "the corners so far are drawn, on to the cursor")
    WorldMapFrame:SetMapID(W)
    check(not ClickMap("LeftButton", 0.2, 0.2), "on another map clicks work as usual")
    check(GP.drawBar.help:GetText():find("Go back to Elwynn Forest", 1, true), "and the bar says where to go")
    WorldMapFrame:SetMapID(E)
    Click(GP.drawBar.finish)
    check(not GP.drawing and not GP.drawBar:IsShown() and #(WorldMapFrame.__clickHandlers or {}) == 0,
        "Finish keeps it and stops taking clicks")
    check(#GP:Taboos(E) == 1 and #GP:Taboos(E)[1] == 8, "saved with its 4 corners")
    check(GP.config:IsShown() and GP.config.currentTab == "taboo", "back on the Taboo areas tab")
    check(ui.tabooRows[1]:IsShown() and ui.tabooRows[1].text:GetText():find("Area 1", 1, true)
        and ui.tabooRows[1].text:GetText():find("4 corners, about 96 x 298 yards", 1, true), "listed with its size")
    check(GP:Busy() or #(GP.queue or {}) > 0, "the zone's routes are worked out again")
    RunJobs()
    check(r1.nodes == before - 1 and r1.taboo == 1, "the node inside is left out")
    check(logHas("1 node in taboo areas left out"), "and chat says so")
    check(legsThrough(r1, E) == 0, "no leg goes through the area")
    check(GP:NodeCount(r1) > r1.nodes, "it bends round its corners instead")
    check(GP:InTaboo(E, 0.5, 0.45) and not GP:InTaboo(E, 0.4, 0.45) and not GP:InTaboo(W, 0.5, 0.45))
    check(near(r1.length, GP:RouteLength(r1)), "the length is the way round")

    -- on the world map: outline and hatching
    GP:DrawWorldMap()
    local hatch = #Shown(GP.provider.pin.taboo)
    check(hatch > 4, "drawn red and hatched on the world map (" .. hatch .. " lines)")
    Click(ui.tabooShow)
    check(not GP.db.tabooShow and #Shown(GP.provider.pin.taboo) == 0, "or not")
    Click(ui.tabooShow)
    local spans = GP.HatchSpans({ 0, 100, 100, 0 }, { 0, 0, -100, -100 }, 4, 10)
    check(#spans >= 18, "hatch lines across a square")
    for _, sp in ipairs(spans) do
        check(sp[1] >= -0.01 and sp[3] <= 100.01 and near(sp[1] + sp[2], sp[3] + sp[4]), "inside it, on the diagonal")
    end

    -- nodes found later
    local stops = GP:NodeCount(r1)
    gm:Add(E, "Herb Gathering", 1, 0.50, 0.50)
    check(GP:NodeCount(r1) == stops, "a node found inside an area doesn't join")
    gm:Add(E, "Herb Gathering", 1, 0.56, 0.35)
    check(GP:NodeCount(r1) > stops and legsThrough(r1, E) == 0, "one outside does, going round")
    gm:Delete(E, "Herb Gathering", 0.56, 0.35)
    check(legsThrough(r1, E) == 0, "and when it's deleted the line still goes round")
    gm:Delete(E, "Herb Gathering", 0.50, 0.50)

    -- a node deleted between two stops on either side: they meet round the area
    local hand = { id = 900, mapID = E, name = "By hand", kinds = { ["Herb Gathering"] = { Peacebloom = true } }, sight = 0,
        color = { 1, 1, 1 }, shown = true, points = { 0.30, 0.45, 0.50, 0.75, 0.70, 0.45, 0.50, 0.15 } }
    table.insert(GP.db.routes, hand)
    check(legsThrough(hand, E) == 0, "(clear to start)")
    gm:Add(E, "Herb Gathering", 1, 0.50, 0.75, true)
    gm:Delete(E, "Herb Gathering", 0.50, 0.75)
    check(GP:NodeCount(hand) > 3 and legsThrough(hand, E) == 0, "a deleted node's neighbours meet round the area")
    -- a new node whose cheapest place is across the area: its leg bends round too
    hand.points = { 0.30, 0.45, 0.50, 0.15 }
    gm:Add(E, "Herb Gathering", 1, 0.70, 0.50)
    check(GP:NodeCount(hand) > 3 and legsThrough(hand, E) == 0, "a new node's legs go round the area")
    gm:Delete(E, "Herb Gathering", 0.70, 0.50)
    GP:DeleteRoute(hand)

    -- one whose edges cross is turned down; Cancel keeps nothing
    check(not GP:AddTaboo(E, { 0.1, 0.1, 0.2, 0.2, 0.2, 0.1, 0.1, 0.2 }) and logHas("edges cross"), "a bow tie isn't an area")
    check(not GP:AddTaboo(E, { 0.1, 0.1, 0.2, 0.2 }), "nor 2 corners")
    GP:StartTaboo(E)
    ClickMap("LeftButton", 0.1, 0.1); ClickMap("LeftButton", 0.2, 0.1); ClickMap("LeftButton", 0.2, 0.2)
    Click(GP.drawBar.cancel)
    check(not GP.drawing and #GP:Taboos(E) == 1 and #(WorldMapFrame.__clickHandlers or {}) == 0, "Cancel keeps nothing")
    check(not ClickMap("RightButton"), "right-click on the map zooms out again")

    -- saved, and junk dropped
    GatherPathForeverDB.taboos[99] = { { 0.1, 0.1 }, "junk", { 0.1, 0.1, 0.2, "x", 0.3, 0.3 } }
    GatherPathForeverDB.taboos.junk = { { 0.1, 0.1, 0.2, 0.1, 0.2, 0.2 } }
    GP:LoadSettings()
    check(#GP:Taboos(E) == 1 and GP.db.taboos[99] == nil and GP.db.taboos.junk == nil, "the area comes back, junk doesn't")

    -- delete it from the tab
    GP:OpenConfig("taboo")
    Click(ui.tabooRows[1].del)
    check(GP.confirmWindow:IsShown())
    Click(GP.confirmWindow.yes)
    check(#GP:Taboos(E) == 0 and GP.db.taboos[E] == nil, "deleted")
    RunJobs()
    check(r1.nodes == before and (r1.taboo or 0) == 0, "and the route takes the node in again")
    check(not ui.tabooRows[1]:IsShown() and ui.tabooEmpty:GetText():find("No taboo areas", 1, true))

    r1.points, r1.nodes, r1.length, r1.kinds, r1.sight, r1.taboo = kept.points, kept.nodes, kept.length, kept.kinds, kept.sight, nil
    GP:OpenConfig("routes")
end

---------------------------------------------------------------------------
STEP("recorded trails")
do
    local r1 = GP.db.routes[1]
    local kept = { points = { unpack(r1.points) }, nodes = r1.nodes, length = r1.length, kinds = r1.kinds, sight = r1.sight }
    -- a route round the three Copper Veins: 0.3,0.3 - 0.7,0.7 - 0.3,0.7
    r1.kinds, r1.sight = { Mining = { ["Copper Vein"] = true } }, 0
    check(GP:RebuildRoute(r1))
    RunJobs()
    check(GP:NodeCount(r1) == 3, "three stops, straight lines")
    local straight = r1.length
    local function hasPoint(route, x, y)
        local p = route.points
        for i = 1, GP:NodeCount(route) do
            if near(p[2 * i - 1], x, 0.002) and near(p[2 * i], y, 0.002) then return true end
        end
        return false
    end
    check(not hasPoint(r1, 0.7, 0.3), "nothing at the top right")

    -- the Trails tab
    GP:OpenConfig("trails")
    check(GP.config.currentTab == "trails" and ui.trailZone.getter() == E, "a Trails tab, on your zone")
    check(ui.trailEmpty:GetText():find("No trails in Elwynn Forest", 1, true), "none yet")
    check(ui.trailShow:IsOn() and ui.trailRecord:GetText() == "Record a trail")

    -- record one: east along the top, then down the right (round a hill in the middle)
    PLAYER.map, PLAYER.x, PLAYER.y = E, 0.3, 0.3
    OpenWorldMap(E)
    Click(ui.trailRecord)
    check(GP:IsRecording() and logHas("recording a trail in Elwynn Forest"), "recording")
    check(ui.trailRecord:GetText() == "Stop recording", "the button stops it")
    local function Walk(x, y)
        PLAYER.x, PLAYER.y = x, y
        Tick(GP.TRAIL_TICK)
    end
    for k = 1, 40 do Walk(0.3 + k * 0.01, 0.3) end   -- 16 yards a step
    check(#GP.recording.pts == 82, "a point each step")
    Walk(0.7 + 2 / 1600, 0.3)
    check(#GP.recording.pts == 82, "not when you've moved less than " .. GP.TRAIL_STEP .. " yards")
    for k = 1, 40 do Walk(0.7, 0.3 + k * 0.01) end
    check(#Shown(GP.provider.pin.trail) > 50, "drawn on the world map as you go")
    SlashCmdList.GATHERPATHFOREVER("trail")
    check(not GP:IsRecording(), "/gpf trail stops it")
    local list = GP:Trails(E)
    check(#list == 1 and #list[1] == 6, "saved with only the points it needs: start, corner, end")
    check(near(list[1][3], 0.7) and near(list[1][4], 0.3), "the corner is kept")
    check(logHas("trail saved in Elwynn Forest, about 1,066 yards") and logHas("worked out again to follow it"), "chat says so")
    check(GP:Busy() or #(GP.queue or {}) > 0, "the zone's routes are worked out again")
    RunJobs()
    check(hasPoint(r1, 0.7, 0.3), "the route now goes round by the trail")
    check(GP:NodeCount(r1) > 3 and GP:RouteNodes(r1) == 3 and r1.length > straight, "with a bend, still three nodes, longer")
    check(ui.trailRows[1]:IsShown() and ui.trailRows[1].text:GetText():find("Trail 1", 1, true)
        and ui.trailRows[1].text:GetText():find("about 1,066 yards", 1, true), "listed with its length")
    check(#Shown(GP.provider.pin.trail) == 2, "drawn on the world map")
    Click(ui.trailShow)
    check(not GP.db.trailShow and #Shown(GP.provider.pin.trail) == 0, "or not")
    Click(ui.trailShow)

    -- a portal, a flight, another zone: new pieces; too short: not kept
    GP:StartTrail()
    for k = 1, 10 do Walk(0.5 + k * 0.005, 0.5) end
    Walk(0.1, 0.9)                                     -- a portal
    for k = 1, 10 do Walk(0.1 + k * 0.005, 0.9) end
    UnitOnTaxi = function() return true end
    Walk(0.2, 0.9)
    UnitOnTaxi = nil
    Walk(0.21, 0.9)                                    -- too short to keep
    GP:StopTrail()
    check(#GP:Trails(E) == 3 and logHas("2 trails saved in Elwynn Forest"), "a portal splits it in two")
    RunJobs()
    GP:StartTrail()
    Walk(0.5, 0.5)
    SlashCmdList.GATHERPATHFOREVER("trail stop")
    check(#GP:Trails(E) == 3 and logHas("trail not kept"), "standing still keeps nothing")
    SlashCmdList.GATHERPATHFOREVER("trail stop")
    check(logHas("not recording a trail"), "nothing to stop")
    SlashCmdList.GATHERPATHFOREVER("trail start")
    for k = 1, 10 do Walk(0.5, 0.5 + k * 0.01) end
    PLAYER.map, PLAYER.x, PLAYER.y = W, 0.5, 0.5
    Tick(GP.TRAIL_TICK)
    for k = 1, 10 do Walk(0.5, 0.5 + k * 0.01) end
    check(GP.recording.mapID == W, "following you into the next zone")
    PLAYER.map = nil
    Tick(GP.TRAIL_TICK)
    check(GP:IsRecording(), "nowhere on a map (an instance): it waits")
    PLAYER.map = W
    FireEvent("PLAYER_LOGOUT")
    check(not GP:IsRecording() and #GP:Trails(E) == 4 and #GP:Trails(W) == 1, "logging out keeps what you walked, per zone")
    RunJobs()
    PLAYER.map, PLAYER.x, PLAYER.y = nil, 0.5, 0.5
    check(not GP:StartTrail() and logHas("can't tell where you are"), "not where there's no map")
    PLAYER.map = E
    check(type(GatherPathForever_ToggleTrail) == "function" and BINDING_NAME_GATHERPATHFOREVER_TRAIL, "a key binding")
    GatherPathForever_ToggleTrail()
    check(GP:IsRecording())
    GatherPathForever_ToggleTrail()
    check(not GP:IsRecording())

    -- saved data
    GatherPathForeverDB.trails[99] = { { 0.1 }, "junk", { 0.1, 0.1, "x", 0.3 } }
    GatherPathForeverDB.trails.junk = { { 0.1, 0.1, 0.2, 0.1 } }
    GP:LoadSettings()
    check(#GP:Trails(E) == 4 and GP.db.trails[99] == nil and GP.db.trails.junk == nil, "trails come back, junk doesn't")

    -- Delete
    GP.db.trails[W] = nil
    while #GP:Trails(E) > 1 do GP:DeleteTrail(E, 2); RunJobs() end
    GP:OpenConfig("trails")
    Click(ui.trailRows[1].del)
    check(GP.confirmWindow:IsShown())
    Click(GP.confirmWindow.yes)
    check(#GP:Trails(E) == 0 and GP.db.trails[E] == nil, "deleted")
    RunJobs()
    check(GP:NodeCount(r1) == 3 and not hasPoint(r1, 0.7, 0.3), "and the route goes straight again")
    check(not ui.trailRows[1]:IsShown() and ui.trailEmpty:GetText():find("No trails", 1, true))
    r1.points, r1.nodes, r1.length, r1.kinds, r1.sight = kept.points, kept.nodes, kept.length, kept.kinds, kept.sight
    PLAYER.map, PLAYER.x, PLAYER.y = E, 0.5, 0.5
    GP:OpenConfig("routes")
end

STEP("routes go round the land")
do
    local r1 = GP.db.routes[1]
    local kept = { points = { unpack(r1.points) }, nodes = r1.nodes, length = r1.length, kinds = r1.kinds, sight = r1.sight }
    r1.kinds, r1.sight = { Mining = { ["Copper Vein"] = true } }, 0
    check(GP:RebuildRoute(r1))
    RunJobs()
    check(GP:NodeCount(r1) == 3, "three stops, straight lines: no grid for this map yet")
    local straight = r1.length

    -- a walking grid for Elwynn's continent: all open, but a cliff at 800 yards east,
    -- from 600 to 900 yards south, right across the leg 0.7,0.7 - 0.3,0.7
    local B = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    local cell = 1600 / 3 / 64
    local function walk(x, y) return not (x == 96 and y >= 72 and y <= 108) end
    local tiles = {}
    for ty = 0, 2 do
        for tx = 0, 3 do
            local out = {}
            for y = ty * 64, ty * 64 + 63 do
                for x = tx * 64, tx * 64 + 63 do
                    local c = 0
                    if walk(x, y) then
                        if walk(x + 1, y) then c = c + 1 end
                        if walk(x, y + 1) then c = c + 2 end
                        if walk(x + 1, y + 1) and walk(x + 1, y) and walk(x, y + 1) then c = c + 4 end
                        if walk(x - 1, y + 1) and walk(x - 1, y) and walk(x, y + 1) then c = c + 8 end
                    end
                    out[#out + 1] = B:sub(c + 1, c + 1)
                end
            end
            tiles[tx .. "_" .. ty] = table.concat(out)
        end
    end
    ns.TerrainData = { [0] = { cells = 64, tile = 1600 / 3, tiles = tiles } }
    local origin = 32 * 1600 / 3
    CreateVector2D = CreateVector2D or function(x, y)
        return { x = x, y = y, GetXY = function(v) return v.x, v.y end }
    end
    C_Map.GetWorldPosFromMapPos = function(id, v)
        if id ~= E then return nil end
        -- the world's x runs north, y west: map x 0..1 is world y origin .. origin - 1600
        return 0, CreateVector2D(origin - v.y * 1066, origin - v.x * 1600)
    end
    local g = GP:TerrainFor(E)
    check(g and g.continent == 0, "Elwynn's grid is the continent's")
    check(near(g.xf[1], 0) and near(g.xf[3], 1 / cell), "map yards line up with the cells")
    check(GP:TerrainFor(W) == nil, "no grid where the game can't place the map")

    -- the setting is on by default: Rebuild goes round the cliff
    check(GP.db.terrain, "on by default")
    GP.trailVersion = GP.trailVersion + 1   -- (the cached network had no grid)
    check(GP:RebuildRoute(r1))
    RunJobs()
    check(GP:RouteNodes(r1) == 3 and GP:NodeCount(r1) > 3, "still three nodes, with bends round the cliff")
    check(r1.length > straight + 20, "longer than straight (" .. r1.length .. " vs " .. straight .. ")")
    local p, below, above = r1.points, false, false
    for i = 1, GP:NodeCount(r1) do
        local x, y = p[2 * i - 1] * 1600, p[2 * i] * 1066
        if x > 700 and x < 900 and (y > 890 or y < 610) then below = true end
    end
    check(below, "a bend at the end of the cliff")

    -- the switch on the Trails tab
    GP:OpenConfig("trails")
    check(ui.terrain and ui.terrain:IsOn(), "a switch on the Trails tab, on")
    Click(ui.terrain)
    check(not GP.db.terrain, "off")
    check(GP:Busy() or #(GP.queue or {}) > 0, "the zone's routes are worked out again")
    RunJobs()
    check(GP:NodeCount(r1) == 3, "and go straight again")
    Click(ui.terrain)
    RunJobs()
    check(GP.db.terrain and GP:NodeCount(r1) > 3, "on again: round the cliff again")

    PLAYER.map, PLAYER.x, PLAYER.y = E, 0.2, 0.2
    SlashCmdList.GATHERPATHFOREVER("terrain")
    check(logHas("Elwynn Forest has a map of the land (continent 0): you're on walkable ground"), "/gpf terrain says so")
    PLAYER.x, PLAYER.y = 800.5 / 1600, 0.7
    SlashCmdList.GATHERPATHFOREVER("terrain")
    check(logHas("the nearest walkable ground is"), "on the cliff: how far to the ground")
    SlashCmdList.GATHERPATHFOREVER("terrain off")
    check(not GP.db.terrain and logHas("going round mountains is |cffff5050off|r"), "/gpf terrain off")
    RunJobs()
    SlashCmdList.GATHERPATHFOREVER("terrain on")
    check(GP.db.terrain, "/gpf terrain on")
    RunJobs()
    PLAYER.map, PLAYER.x, PLAYER.y = W, 0.5, 0.5
    SlashCmdList.GATHERPATHFOREVER("terrain")
    check(logHas("no map of the land for Westfall"), "no grid: says so")
    PLAYER.map = E
    C_Map.GetWorldPosFromMapPos, ns.TerrainData = nil, nil
    GP.db.terrain = true
    r1.points, r1.nodes, r1.length, r1.kinds, r1.sight = kept.points, kept.nodes, kept.length, kept.kinds, kept.sight
    GP:OpenConfig("routes")
end

---------------------------------------------------------------------------
STEP("HUD: nodes seen up, shared picks")
do
    check(GP.db.hudShare == true and GP.db.hudSoft == false, "sharing on, soft targeting off to start")
    local wasShown = {}
    for i, r in ipairs(GP.db.routes) do wasShown[i] = r.shown; r.shown = false end
    local hr = { id = 998, mapID = E, name = "Up test", shown = true, color = { 0.2, 0.4, 0.6 },
        kinds = { Mining = { ["Copper Vein"] = true } },
        points = { 0.4 + 100 / 1600, 0.4, 0.4 + 100 / 1600, 0.4 + 50 / 1066 } }
    table.insert(GP.db.routes, hr)
    PLAYER.x, PLAYER.y = 0.3 + 20 / 1600, 0.3   -- 20 yards from the Copper Vein at 0.3, 0.3
    GP.db.hud, GP.db.hudYards = true, 400
    GP.db.picked, GP.up = {}, {}
    GP:Changed()
    local hud = GP.hud
    local function count(w) local n = 0; for _, d in ipairs(Shown(hud.dots)) do if d.__thickness == w then n = n + 1 end end return n end
    check(count(GP.HUD_DOT) == 1 and count(GP.HUD_UP_WIDTH) == 0, "a plain dot")
    -- the soft target is a Copper Vein: the nearest one is up
    local soft
    UnitExists = function(u) return u == "softinteract" and soft ~= nil end
    UnitIsGameObject = function(u) return u == "softinteract" and soft ~= nil end
    UnitName = function(u) if u == "player" then return "Me" end if u == "softinteract" then return soft end end
    soft = "Copper Vein"
    FireEvent("PLAYER_SOFT_INTERACT_CHANGED", "a", "b")
    GP:Changed()
    check(#GP.up == 1 and near(GP.up[1][2], 0.3) and near(GP.up[1][3], 0.3), "the nearest Copper Vein is seen up")
    check(count(GP.HUD_UP_WIDTH) == GP.HUD_PICKED_SIDES and count(GP.HUD_DOT) == 1, "a white ring round its dot")
    -- something else, or a node too far away, isn't
    soft = "Mailbox"
    check(GP:CheckSoftTarget() == nil, "not a node of the route")
    soft = "Tin Vein"
    check(GP:CheckSoftTarget() == nil, "a kind the route doesn't have")
    PLAYER.x, PLAYER.y = 0.5, 0.5
    soft = "Copper Vein"
    check(GP:CheckSoftTarget() == nil, "no Copper Vein near you")
    PLAYER.x, PLAYER.y = 0.3 + 20 / 1600, 0.3
    soft = nil
    check(GP:CheckSoftTarget() == nil, "no soft target")
    UnitIsGameObject = function() return false end
    soft = "Copper Vein"
    check(GP:CheckSoftTarget() == nil, "a soft target that's no game object")
    UnitIsGameObject = function(u) return u == "softinteract" and soft ~= nil end
    -- it goes after UP_KEEP
    FAKE_CLOCK = FAKE_CLOCK + GP.UP_KEEP + 1
    soft = nil
    GP:Changed()
    check(#GP.up == 0 and count(GP.HUD_UP_WIDTH) == 0, "the up ring goes after a while")
    -- seen up clears a picked mark (it grew back), picking clears up
    GP:AddPicked(E, "Mining", 0.3, 0.3)
    check(#GP.db.picked == 1)
    soft = "Copper Vein"
    GP:CheckSoftTarget()
    check(#GP.db.picked == 0 and #GP.up == 1, "seen up: no longer picked")
    GP:AddPicked(E, "Mining", 0.3, 0.3)
    check(#GP.up == 0, "picked: no longer up")
    soft = nil
    GP.db.picked = {}
    -- shared picks: yours go out to party and guild
    local sent = {}
    C_ChatInfo = { SendAddonMessage = function(prefix, msg, chan) sent[#sent + 1] = { prefix, msg, chan } end }
    IsInGroup = function() return true end
    IsInRaid = function() return false end
    IsInGuild = function() return true end
    PLAYER.x, PLAYER.y = 0.3, 0.3
    gm:Delete(E, "Mining", 0.3, 0.3)
    gm:Add(E, "Mining", 10, 0.3, 0.3)
    hr.points = { 0.4 + 100 / 1600, 0.4, 0.4 + 100 / 1600, 0.4 + 50 / 1066 }
    check(#sent == 2 and sent[1][1] == "GPForever" and sent[1][3] == "PARTY" and sent[2][3] == "GUILD",
        "your pick goes to party and guild")
    check(sent[1][2] == ("P1:%d:0.3000:0.3000:2"):format(E), "as map, x, y and kind")
    GP.db.picked = {}
    -- theirs come in
    FireEvent("CHAT_MSG_ADDON", "GPForever", ("P1:%d:0.3000:0.3000:2"):format(E), "GUILD", "Friend-Realm")
    check(#GP.db.picked == 1 and GP.db.picked[1][4] == "Mining", "a guild member's pick is marked")
    GP.db.picked = {}
    FireEvent("CHAT_MSG_ADDON", "GPForever", ("P1:%d:0.3000:0.3000:2"):format(E), "GUILD", "Me-Realm")
    check(#GP.db.picked == 0, "your own echo is ignored")
    for _, bad in ipairs({ "P1:x:0.3:0.3:2", "P1:1429:1.5:0.3:2", "P1:1429:0.3:0.3:99", "hello" }) do
        FireEvent("CHAT_MSG_ADDON", "GPForever", bad, "GUILD", "Friend")
    end
    FireEvent("CHAT_MSG_ADDON", "Other", ("P1:%d:0.3000:0.3000:2"):format(E), "GUILD", "Friend")
    check(#GP.db.picked == 0, "junk and other addons' messages are ignored")
    -- Share picks off: nothing out or in
    Click((function() GP:OpenConfig("hud") return ui.hudShare end)())
    check(GP.db.hudShare == false)
    sent = {}
    check(GP:SharePick(E, "Mining", 0.3, 0.3) == nil and #sent == 0, "nothing sent")
    FireEvent("CHAT_MSG_ADDON", "GPForever", ("P1:%d:0.3000:0.3000:2"):format(E), "GUILD", "Friend")
    check(#GP.db.picked == 0, "nothing taken in")
    Click(ui.hudShare)
    -- Spot nodes near me sets soft targeting, and puts it back
    local cv = {}
    SetCVar = function(k, v) cv[k] = v; CVARS[k] = v end
    CVARS.SoftTargetInteract, CVARS.SoftTargetInteractRange, CVARS.SoftTargetInteractArc = "0", "10", "0"
    Click(ui.hudSoft)
    check(GP.db.hudSoft == true and CVARS.SoftTargetInteract == "3" and CVARS.SoftTargetInteractRange == "30"
        and CVARS.SoftTargetInteractArc == "2", "on: soft targeting for objects at 30 yards")
    Click(ui.hudSoft)
    check(GP.db.hudSoft == false and CVARS.SoftTargetInteract == "0" and CVARS.SoftTargetInteractRange == "10"
        and CVARS.SoftTargetInteractArc == "0" and GP.db.softWas == nil, "off: your settings back")
    Click(ui.hudSoft)
    GP:RestoreDefaults()
    check(GP.db.hudSoft == false and CVARS.SoftTargetInteract == "0", "Restore defaults puts them back too")
    -- tidy up
    UnitExists, UnitIsGameObject, UnitName, C_ChatInfo, IsInGroup, IsInRaid, IsInGuild, SetCVar = nil
    GP.db.picked, GP.up = {}, {}
    table.remove(GP.db.routes)
    for i, r in ipairs(GP.db.routes) do r.shown = wasShown[i] end
    GP.db.hud, GP.db.hudYards = false, 150
    PLAYER.x, PLAYER.y = 0.5, 0.5
    GP:Changed()
end

---------------------------------------------------------------------------
STEP("minimap test (/gpf scantest)")
do
    local names = GP.TooltipNames("|TInterface\\Minimap\\Up:0|t |cffffffffSilverleaf|r\n Copper Vein \n\n")
    check(#names == 2 and names[1] == "Silverleaf" and names[2] == "Copper Vein", "icons, colors and spaces stripped")
    check(#GP.TooltipNames(nil) == 0)
    -- a fake minimap: 140 wide at (500, 400), 200 yards to its edge; Copper Vein 20 px east, someone 30 px north
    local saved = {}
    for _, k in ipairs({ "UpdateMouseoverAtPoint", "SetUsingSoftCursor", "GetCenter", "GetEffectiveScale", "IsMouseOver" }) do
        saved[k] = rawget(Minimap, k)
    end
    local hover, soft, calls = nil, nil, 0
    Minimap.GetCenter = function() return 500, 400 end
    Minimap.GetEffectiveScale = function() return 1 end
    Minimap.IsMouseOver = function() return false end
    Minimap.SetUsingSoftCursor = function(_, on) soft = on end
    Minimap.UpdateMouseoverAtPoint = function(_, x, y) hover = { x, y }; calls = calls + 1 end
    local oldRadius = C_Minimap.GetViewRadius
    C_Minimap.GetViewRadius = function() return 200 end
    local wasShown = Minimap.__shown
    Minimap:Show()
    C_TooltipInfo = { GetMinimapMouseover = function()
        local dx, dy = hover[1] - 500, hover[2] - 400
        if math.abs(dx - 20) <= 4 and math.abs(dy) <= 4 then
            return { type = 1, lines = { { leftText = "|cffffffffCopper Vein|r" } } }
        elseif math.abs(dx) <= 2 and math.abs(dy - 30) <= 2 then
            return { lines = { { leftText = "Someone" } } }
        end
    end }
    PLAYER.map = E
    check(GP:ScanTest() == "works", "finds a node GatherMate2 knows")
    check(logHas("Copper Vein (57 yd)") and logHas("it works"), "named, with how far")
    check(soft == false and hover[1] == -10000, "soft cursor and the hover point put back")
    check(calls > 900, "a grid over the whole minimap")
    -- only other things
    local real = C_TooltipInfo.GetMinimapMouseover
    C_TooltipInfo.GetMinimapMouseover = function()
        local d = real()
        if d and d.type then return nil end
        return d
    end
    check(GP:ScanTest() == "answers" and logHas("none of those are herb or ore"), "answers, but no nodes")
    C_TooltipInfo.GetMinimapMouseover = function() return nil end
    check(GP:ScanTest() == "nothing" and logHas("isn't letting addons read it"), "nothing answers")
    C_TooltipInfo.GetMinimapMouseover = function() error("blocked") end
    check(GP:ScanTest() == "nothing" and logHas("errors"), "errors are caught")
    Minimap.UpdateMouseoverAtPoint = function() error("blocked") end
    check(GP:ScanTest() == "nothing" and soft == false, "a blocked probe is caught")
    Minimap.UpdateMouseoverAtPoint = function(_, x, y) hover = { x, y } end
    Minimap.IsMouseOver = function() return true end
    check(GP:ScanTest() == "mouse", "not with the mouse on the minimap")
    Minimap.IsMouseOver = function() return false end
    IN_COMBAT = true
    check(GP:ScanTest() == "combat", "not in combat")
    IN_COMBAT = false
    C_TooltipInfo = nil
    SlashCmdList.GATHERPATHFOREVER("scantest")
    check(logHas("no way for addons to read the minimap"), "/gpf scantest on a client without it")
    for k, v in pairs(saved) do Minimap[k] = v end
    for _, k in ipairs({ "UpdateMouseoverAtPoint", "SetUsingSoftCursor", "GetCenter", "GetEffectiveScale", "IsMouseOver" }) do
        if saved[k] == nil then rawset(Minimap, k, nil) end
    end
    C_Minimap.GetViewRadius = oldRadius
    if not wasShown then Minimap:Hide() end
end

---------------------------------------------------------------------------
STEP("run stats: nodes an hour, session totals, best run")
do
    local wasShown = {}
    for i, r in ipairs(GP.db.routes) do wasShown[i] = r.shown; r.shown = false end
    local sr = { id = 997, mapID = E, name = "Stats test", shown = true, color = { 1, 1, 1 },
        kinds = { ["Herb Gathering"] = { Peacebloom = true } },
        points = { 0.40, 0.40, 0.60, 0.40, 0.60, 0.60, 0.40, 0.60 } }
    table.insert(GP.db.routes, sr)
    GP.session = {}
    local t0 = FAKE_CLOCK
    local function gather(x, y, name, at)
        FAKE_CLOCK = at
        PLAYER.map, PLAYER.x, PLAYER.y = E, x, y
        return GP:MarkPicked(E, "Herb Gathering", x, y, name or "Peacebloom")
    end
    -- 6 nodes 2 minutes apart: 5 gaps in 10 minutes = 30 an hour
    for i = 0, 5 do check(gather(0.40 + i * 0.03, 0.40, nil, t0 + i * 120), "gathered") end
    local s = GP.session[sr.id]
    check(s and s.nodes == 6 and s.run.nodes == 6, "six nodes in this run")
    check(sr.stats.total == 6, "six picked in all")
    check(near(GP.RunRate(s.run.nodes, s.run.last - s.run.start), 30), "30 an hour")
    check(GP:StatsText(sr):find("This session 6 nodes in 10 min, 30 an hour now", 1, true), GP:StatsText(sr))
    check(not sr.stats.best, "no best run while it's still going")
    -- a node not on the route, or far from its line, doesn't count
    check(GP:StatsRoute(E, "Herb Gathering", 0.5, 0.5, "Silverleaf") == nil, "not a node of the route")
    check(GP:StatsRoute(E, "Mining", 0.5, 0.4, "Copper Vein") == nil, "not a kind of the route")
    check(GP:StatsRoute(E, "Herb Gathering", 0.5, 0.95, "Peacebloom") == nil, "too far from the line")
    check(GP:StatsRoute(E, "Herb Gathering", 0.5, 0.41, "Peacebloom") == sr, "near the line")
    sr.shown = false
    check(GP:StatsRoute(E, "Herb Gathering", 0.5, 0.41, "Peacebloom") == nil, "a hidden route doesn't count")
    sr.shown = true
    -- someone else's pick far from you isn't yours
    PLAYER.x, PLAYER.y = 0.9, 0.9
    check(not GP:MarkPicked(E, "Herb Gathering", 0.5, 0.4, "Peacebloom") and sr.stats.total == 6, "not gathered by you")
    -- quiet for over 10 minutes: the run ends and is the best run
    FAKE_CLOCK = t0 + 600 + GP.RUN_IDLE + 1
    GP:EndIdleRuns()
    check(s.run == nil and s.secs == 600, "run over, its 10 minutes in the session")
    check(sr.stats.best and near(sr.stats.best.rate, 30) and sr.stats.best.nodes == 6 and sr.stats.best.secs == 600,
        "the best run")
    check(logHas("new best run on |cffffd100Stats test|r: 6 nodes in 10 min, 30 an hour."))
    check(GP:StatsText(sr):find("best run 30 an hour (6 in 10 min)", 1, true), GP:StatsText(sr))
    -- a slower run doesn't beat it; a quicker one does
    local t1 = FAKE_CLOCK
    for i = 0, 5 do gather(0.40, 0.40 + i * 0.03, nil, t1 + i * 180) end
    check(GP:EndRun(sr) == nil and near(sr.stats.best.rate, 30), "slower: best stays")
    local t2 = t1 + 3600
    for i = 0, 6 do gather(0.60, 0.40 + i * 0.03, nil, t2 + i * 60) end
    check(GP:EndRun(sr) == true and near(sr.stats.best.rate, 60) and sr.stats.best.nodes == 7, "quicker: new best")
    -- too short to be a best run
    local t3 = t2 + 3600
    for i = 0, 5 do gather(0.60, 0.40 + i * 0.03, nil, t3 + i * 10) end
    check(GP:EndRun(sr) == nil and near(sr.stats.best.rate, 60), "under 5 minutes: not a best run")
    check(GP.session[sr.id].nodes == 25 and sr.stats.total == 25, "session and total add up")
    -- a gap over 10 minutes starts a new run
    local t4 = t3 + 3600
    gather(0.4, 0.4, nil, t4)
    gather(0.4, 0.43, nil, t4 + GP.RUN_IDLE + 5)
    check(GP.session[sr.id].run.nodes == 1 and GP.session[sr.id].run.start == t4 + GP.RUN_IDLE + 5, "new run after a long gap")
    -- leaving the zone ends it
    PLAYER.map = W
    FireEvent("ZONE_CHANGED_NEW_AREA")
    check(GP.session[sr.id].run == nil, "left the zone: run over")
    PLAYER.map = E
    -- the Routes tab shows it
    GP:OpenConfig("routes")
    local row
    for _, r in ipairs(ui.routeRows) do if r.route == sr then row = r end end
    check(row and row.info:GetText():find("best run 60 an hour", 1, true), "on the Routes tab")
    -- saved, junk dropped
    sr.stats.best.when = "x"
    GP:LoadSettings()
    check(sr.stats.total == 27 and near(sr.stats.best.rate, 60) and sr.stats.best.when == nil, "saved stats come back")
    sr.stats = { total = "x", best = { rate = -1 } }
    GP:LoadSettings()
    check(sr.stats == nil, "broken stats dropped")
    sr.stats = { total = 3 }
    GP:ResetStats(sr)
    check(sr.stats == nil and GP.session[sr.id] == nil and GP:StatsText(sr) == "", "reset")
    -- /gpf stats
    gather(0.4, 0.4, nil, t4 + 9000)
    SlashCmdList.GATHERPATHFOREVER("stats")
    check(logHas("|cffffd100Stats test|r: This session 1 node"), "/gpf stats lists it")
    -- logging out ends the run (so it can be the best one)
    for i = 1, 6 do gather(0.4 + i * 0.02, 0.4, nil, t4 + 9000 + i * 100) end
    FireEvent("PLAYER_LOGOUT")
    check(GP.session[sr.id].run == nil and sr.stats.best and sr.stats.best.nodes == 7, "logout: the run counts")

    for i, r in ipairs(GP.db.routes) do if r == sr then table.remove(GP.db.routes, i) break end end
    for i, r in ipairs(GP.db.routes) do if wasShown[i] ~= nil then r.shown = wasShown[i] end end
    PLAYER.map, PLAYER.x, PLAYER.y = E, 0.5, 0.5
    GP:Changed()
end

---------------------------------------------------------------------------
STEP("favourite route per zone, Reverse")
do
    local keep = GP.db.routes
    local a = { id = 901, mapID = E, name = "Fav A", shown = true, color = { 1, 1, 1 },
        kinds = { ["Herb Gathering"] = { Peacebloom = true } },
        points = { 0.40, 0.40, 0.60, 0.40, 0.60, 0.60, 0.40, 0.60 } }
    local b = { id = 902, mapID = E, name = "Fav B", shown = true, color = { 1, 1, 1 },
        kinds = { Mining = { ["Copper Vein"] = true } }, points = { 0.3, 0.3, 0.7, 0.7, 0.3, 0.7 } }
    local c = { id = 903, mapID = W, name = "West", shown = true, color = { 1, 1, 1 },
        kinds = { Mining = { ["Copper Vein"] = true } }, points = { 0.5, 0.5, 0.6, 0.6 } }
    GP.db.routes = { a, b, c }
    GP.pickedZone = nil
    PLAYER.map = W
    GP:SetFavourite(b, true)
    check(b.favourite and not a.favourite, "B is Elwynn's favourite")
    check(a.shown and b.shown and c.shown, "not in Elwynn: nothing changes yet")
    PLAYER.map = E
    FireEvent("ZONE_CHANGED_NEW_AREA")
    check(b.shown and not a.shown and c.shown, "into Elwynn: B on, A off, Westfall left alone")
    check(logHas("showing |cffffd100Fav B|r, your favourite route in Elwynn Forest."))
    GP:SetRouteShown(a, true)
    FireEvent("ZONE_CHANGED_NEW_AREA")
    check(a.shown, "still in Elwynn: your own switches stay")
    MAPS[9001] = { name = "Fargodeep Mine", w = 300, h = 200, parent = E }
    PLAYER.map = 9001
    FireEvent("ZONE_CHANGED_NEW_AREA")
    PLAYER.map = E
    FireEvent("ZONE_CHANGED_NEW_AREA")
    MAPS[9001] = nil
    check(a.shown, "into a mine in the zone and out again: still left alone")
    PLAYER.map = W
    FireEvent("ZONE_CHANGED_NEW_AREA")
    PLAYER.map = E
    FireEvent("ZONE_CHANGED_NEW_AREA")
    check(not a.shown and b.shown, "back from another zone: picked again")
    -- only one per zone, and marking one here picks it now
    GP:SetFavourite(a, true)
    check(a.favourite and not b.favourite and c.favourite == nil, "one favourite per zone")
    check(a.shown and not b.shown, "marking one in your zone shows it now")
    GP:SetFavourite(a, false)
    check(not a.favourite and GP:FavouriteOn(E) == nil, "no favourite: nothing happens")
    GP:SetRouteShown(b, true)
    PLAYER.map = W
    FireEvent("ZONE_CHANGED_NEW_AREA")
    PLAYER.map = E
    FireEvent("ZONE_CHANGED_NEW_AREA")
    check(a.shown and b.shown, "without a favourite both stay on")
    -- the switch on the Routes tab
    GP:OpenConfig("routes")
    local rowA, rowB
    for _, r in ipairs(ui.routeRows) do
        if r.route == a then rowA = r elseif r.route == b then rowB = r end
    end
    check(rowA and rowB and not rowA.fav:IsOn(), "a Favourite switch on each row")
    Click(rowB.fav)
    check(b.favourite and rowB.fav:IsOn() and not rowA.fav:IsOn(), "switched on from the row")
    Click(rowB.fav)
    check(not b.favourite, "and off")
    -- saved: only true kept
    a.favourite, b.reversed = "yes", 1
    GP:LoadSettings()
    check(a.favourite == nil and b.reversed == nil, "junk dropped")

    -- Reverse
    local before = { unpack(a.points) }
    check(GP.Clockwise(a.points), "this square goes clockwise on the map")
    check(rowA and not rowA.reverse.disabled, "Reverse is there")
    Click(rowA.reverse)
    check(a.reversed == true and not GP.Clockwise(a.points), "turned round")
    check(a.points[1] == before[1] and a.points[2] == before[2], "starting from the same stop")
    check(a.points[3] == before[7] and a.points[4] == before[8] and a.points[7] == before[3], "1, 4, 3, 2")
    Click(rowA.reverse)
    for i = 1, #before do check(a.points[i] == before[i], "twice: back as it was") end
    check(a.reversed == nil)
    c.points = { 0.5, 0.5, 0.6, 0.6 }
    check(GP:ReverseRoute(c) == false, "two stops: nothing to turn round")
    -- Rebuild keeps the way round
    GP.db.routes = { a }
    a.kinds = { ["Herb Gathering"] = { Peacebloom = true } }
    a.sight = 0
    GP:RebuildRoute(a)
    RunJobs()
    check(GP:NodeCount(a) >= 3 and GP.Clockwise(a.points), "a rebuilt loop goes clockwise")
    Click(rowA.reverse)
    check(not GP.Clockwise(a.points))
    GP:RebuildRoute(a)
    RunJobs()
    check(a.reversed and not GP.Clockwise(a.points), "turned round, Rebuild keeps it anticlockwise")

    GP.db.routes = keep
    GP.pickedZone = nil
    GP:Changed()
end

---------------------------------------------------------------------------
STEP("smart start: first stop and way round")
do
    local keep = GP.db.routes
    local SQ = { 0.40, 0.40, 0.60, 0.40, 0.60, 0.60, 0.40, 0.60 }
    local r = { id = 801, mapID = E, name = "Start test", shown = true, color = { 1, 1, 1 },
        kinds = { ["Herb Gathering"] = { Peacebloom = true } }, points = { unpack(SQ) } }
    GP.db.routes = { r }
    local function same(want, msg)
        for i = 1, #want do check(r.points[i] == want[i], (msg or "points") .. " at " .. i .. ": " .. table.concat(r.points, ",")) end
    end
    local function startAt(x, y, facing)
        r.points = { unpack(SQ) }
        r.reversed = nil
        PLAYER.map, PLAYER.x, PLAYER.y = E, x, y
        FACING = facing
        return GP:SmartStart(r)
    end
    GP.db.arrowsReverse = false
    -- on the top leg (stop 1 -> 2 runs east), facing west: start at stop 1, ride 1, 4, 3, 2
    local d, turned = startAt(0.45, 0.41, math.pi / 2)
    same({ 0.40, 0.40, 0.40, 0.60, 0.60, 0.60, 0.60, 0.40 }, "facing west")
    check(r.reversed == true and turned and near(d, 0.05 * 1600, 12), "turned round, about 80 yards to go")
    -- facing east: start at stop 2, ride 2, 3, 4, 1
    d, turned = startAt(0.45, 0.41, -math.pi / 2)
    same({ 0.60, 0.40, 0.60, 0.60, 0.40, 0.60, 0.40, 0.40 }, "facing east")
    check(r.reversed == nil and not turned, "clockwise as before")
    -- facing across the line (north): toward the closer end
    startAt(0.45, 0.41, 0)
    check(r.points[1] == 0.40 and r.points[2] == 0.40, "closer to stop 1")
    startAt(0.57, 0.41, 0)
    check(r.points[1] == 0.60 and r.points[2] == 0.40 and r.points[3] == 0.60 and r.points[4] == 0.60, "closer to stop 2")
    -- facing unknown (secret or missing): closer end too
    local gpf = GetPlayerFacing
    GetPlayerFacing = function() return SECRET end
    startAt(0.57, 0.41, 0)
    check(r.points[1] == 0.60 and r.points[2] == 0.40, "secret facing")
    GetPlayerFacing = gpf
    -- arrows turned round: the stored order is the other way, so the arrows still go east
    GP.db.arrowsReverse = true
    startAt(0.45, 0.41, -math.pi / 2)
    same({ 0.60, 0.40, 0.40, 0.40, 0.40, 0.60, 0.60, 0.60 }, "arrows reversed")
    check(GP.NextStop(4, 1, true) == 4 and r.points[7] == 0.60 and r.points[8] == 0.60, "next stop by the arrows is stop 3")
    GP.db.arrowsReverse = false
    -- Rebuild keeps the way round it was given
    startAt(0.45, 0.41, math.pi / 2)
    check(r.reversed and not GP.Clockwise(r.points), "anticlockwise saved")
    -- not on its map, or too few stops
    PLAYER.map = W
    check(GP:SmartStart(r) == nil, "not on its map")
    PLAYER.map = E
    local tri = { id = 802, mapID = E, name = "Two", shown = true, color = { 1, 1, 1 }, kinds = {}, points = { 0.4, 0.4, 0.6, 0.6 } }
    check(GP:SmartStart(tri) == nil, "two stops")

    -- by itself: once you come near, once a zone visit
    GP.db.smartStart = true
    GP.started = {}
    r.points = { unpack(SQ) }
    PLAYER.x, PLAYER.y, FACING = 0.5, 0.95, -math.pi / 2
    GP:AutoStart()
    check(not GP.started[r.id] and r.points[1] == 0.40 and r.points[3] == 0.60, "far from it: nothing yet")
    PLAYER.x, PLAYER.y = 0.45, 0.42
    GP:AutoStart()
    check(GP.started[r.id] and r.points[1] == 0.60 and r.points[2] == 0.40, "near it: starts at stop 2 heading east")
    FACING = math.pi / 2
    GP:AutoStart()
    check(r.points[1] == 0.60 and r.points[2] == 0.40, "only once")
    GP:SetRouteShown(r, false)
    GP:SetRouteShown(r, true)
    check(not GP.started[r.id], "showing it again starts it again")
    GP:AutoStart()
    check(r.points[1] == 0.40 and r.points[2] == 0.40, "facing west now: stop 1")
    -- a mine inside the zone doesn't count as leaving it; another zone does
    GP.startZone = nil
    FireEvent("ZONE_CHANGED_NEW_AREA")
    check(GP.startZone == E)
    GP.started[r.id] = true
    MAPS[9002] = { name = "Jasperlode Mine", w = 300, h = 200, parent = E }
    PLAYER.map = 9002
    FireEvent("ZONE_CHANGED_NEW_AREA")
    check(GP.started[r.id], "into a mine: still started")
    PLAYER.map = W
    FireEvent("ZONE_CHANGED_NEW_AREA")
    check(not GP.started[r.id], "another zone: starts again next time")
    MAPS[9002] = nil
    PLAYER.map, PLAYER.x, PLAYER.y = E, 0.45, 0.42
    -- off: nothing by itself
    GP.db.smartStart = false
    GP.started = {}
    GP:AutoStart()
    check(not GP.started[r.id], "Smart start off")
    -- the switch on the Display tab
    GP:OpenConfig("display")
    check(ui.smartStart and not ui.smartStart:IsOn(), "a switch on the Display tab")
    Click(ui.smartStart)
    check(GP.db.smartStart == true, "switched on")
    check(GP.DEFAULTS.smartStart == true, "on to start")
    -- /gpf start
    FACING = -math.pi / 2
    SlashCmdList.GATHERPATHFOREVER("start")
    check(r.points[1] == 0.60 and r.points[2] == 0.40 and logHas("|cffffd100Start test|r starts at the stop"), "/gpf start")
    GP.db.routes = {}
    SlashCmdList.GATHERPATHFOREVER("start")
    check(logHas("no route with 3 or more stops is showing where you are."), "/gpf start with no route")

    GP.db.routes = keep
    GP.started = {}
    FACING = 0
    PLAYER.map, PLAYER.x, PLAYER.y = E, 0.5, 0.5
    GP:Changed()
end

---------------------------------------------------------------------------
STEP("gold an hour from a price addon")
do
    -- reading loot lines
    local LINK = "|cffffffff|Hitem:765::::::::|h[Silverleaf]|h|r"
    local id, n = GP.ParseLoot("You receive loot: " .. LINK .. "x3.")
    check(id == 765 and n == 3, "three Silverleaf")
    id, n = GP.ParseLoot("You receive loot: " .. LINK .. ".")
    check(id == 765 and n == 1, "one Silverleaf")
    check(GP.ParseLoot("Friend receives loot: " .. LINK .. ".") == nil, "someone else's loot")
    check(GP.ParseLoot(SECRET) == nil and GP.ParseLoot(nil) == nil, "secret or missing")
    -- money in words
    check(GP.FormatGold(8) == "8c" and GP.FormatGold(4550) == "46s" and GP.FormatGold(15000) == "1g 50s"
        and GP.FormatGold(10000) == "1g" and GP.FormatGold(123456) == "12g" and GP.FormatGold(12345678) == "1,235g"
        and GP.FormatGold(99999) == "10g", "FormatGold")

    local keep = GP.db.routes
    local r = { id = 811, mapID = E, name = "Gold test", shown = true, color = { 1, 1, 1 },
        kinds = { ["Herb Gathering"] = { Silverleaf = true } },
        points = { 0.40, 0.40, 0.60, 0.40, 0.60, 0.60, 0.40, 0.60 } }
    GP.db.routes = { r }
    GP.session, GP.lastGather, GP.recentLoot = {}, nil, {}
    local t0 = FAKE_CLOCK + 100000
    local function gather(i, at)
        FAKE_CLOCK = at
        PLAYER.map, PLAYER.x, PLAYER.y = E, 0.40 + i * 0.03, 0.40
        return GP:MarkPicked(E, "Herb Gathering", PLAYER.x, PLAYER.y, "Silverleaf")
    end
    local function loot(count, at, item)
        FAKE_CLOCK = at
        FireEvent("CHAT_MSG_LOOT", "You receive loot: |cffffffff|Hitem:" .. (item or 765) .. "::::::::|h[X]|h|r"
            .. (count > 1 and ("x" .. count) or "") .. ".", "Me")
    end
    -- no price addon: no gold
    check(GP:PriceSource() == nil, "none installed")
    gather(0, t0); loot(2, t0 + 1)
    check(GP.session[r.id] and not GP.session[r.id].copper, "no copper without prices")
    check(not GP:StatsText(r):find("%dg"), GP:StatsText(r))
    SlashCmdList.GATHERPATHFOREVER("stats")
    check(logHas("install a price addon"), "/gpf stats says how to get gold")
    GP.session = {}

    -- auxForever
    AuxForeverAPI = {
        IsReady = function() return true end,
        GetUsualPrice = function(item) if item == 765 then return 2500, 1 end end,
        GetLatestPrice = function(item) if item == 2447 then return 900, 0 end end,
    }
    check(GP:PriceSource().name == "auxForever", "found auxForever")
    local p, src = GP:ItemPrice(765)
    check(p == 2500 and src == "auxForever", "usual price")
    check(GP:ItemPrice(2447) == 900, "latest price when there's no usual one")
    -- loot right after the node, and just before it
    for i = 0, 5 do
        local at = t0 + 1000 + i * 120
        if i % 2 == 0 then gather(i, at); loot(1, at + 2) else loot(1, at - 2); gather(i, at) end
    end
    local s = GP.session[r.id]
    check(s.nodes == 6 and s.copper == 15000 and s.run.copper == 15000, "six Silverleaf at 25s: " .. tostring(s.copper))
    -- loot long after the last node doesn't count
    loot(4, FAKE_CLOCK + 30)
    check(s.copper == 15000, "loot 30 seconds later isn't from the node")
    -- and neither do things that aren't herbs, ore or gems
    GetItemInfoInstant = function(item) return item, "Weapon", "Sword", "", 0, item == 999 and 2 or 7, 0 end
    AuxForeverAPI.GetUsualPrice = function(item) return 2500 end
    gather(0, t0 + 1000 + 720); loot(1, FAKE_CLOCK + 1, 999)
    check(s.copper == 15000, "a sword isn't gathered")
    loot(1, FAKE_CLOCK, 765)
    check(s.copper == 17500, "a herb is")
    GetItemInfoInstant = nil
    -- not ready yet: no price
    AuxForeverAPI.IsReady = function() return false end
    check(GP:ItemPrice(765) == nil, "aux not ready")
    AuxForeverAPI.IsReady = function() return true end

    -- the stats line: 7 nodes over 12 minutes is 30 an hour; 2,500 copper a node is 75,000 an hour
    local text = GP:StatsText(r)
    check(text:find("This session 7 nodes (1g 75s) in 12 min, 30 an hour now, 7g 50s an hour", 1, true), text)
    -- the best run keeps its gold
    FAKE_CLOCK = FAKE_CLOCK + GP.RUN_IDLE + 1
    GP:EndIdleRuns()
    check(r.stats.best and r.stats.best.copper == 17500, "best run's copper")
    check(GP:StatsText(r):find("best run 30 an hour (7 in 12 min, 7g 50s an hour)", 1, true), GP:StatsText(r))
    GP:LoadSettings()
    check(r.stats.best.copper == 17500, "saved")
    r.stats.best.copper = "lots"
    GP:LoadSettings()
    check(r.stats.best and r.stats.best.copper == nil, "junk copper dropped, best kept")
    SlashCmdList.GATHERPATHFOREVER("stats")
    check(logHas("Gold is what you looted, at |cffffd100auxForever|r prices."), "/gpf stats names the price addon")

    -- other price addons, in turn
    AuxForeverAPI.GetUsualPrice = function() return nil end
    AuxForeverAPI.GetLatestPrice = function() return nil end
    Auctionator = { API = { v1 = { GetAuctionPriceByItemID = function(caller, item)
        check(caller == "GatherPath Forever"); return item == 765 and 3100 or nil end } } }
    p, src = GP:ItemPrice(765)
    check(p == 3100 and src == "Auctionator", "aux doesn't know it: Auctionator does")
    TSM_API = { GetCustomPriceValue = function(str, item) if str == "DBMarket" and item == "i:2770" then return 777 end end }
    p, src = GP:ItemPrice(2770)
    check(p == 777 and src == "TradeSkillMaster", "TSM")
    -- one that errors or gives secrets is passed over
    Auctionator.API.v1.GetAuctionPriceByItemID = function() error("broken") end
    TSM_API.GetCustomPriceValue = function() return SECRET end
    check(GP:ItemPrice(765) == nil, "errors and secrets: no price")
    AuxForeverAPI, Auctionator, TSM_API = nil, nil, nil
    check(GP:PriceSource() == nil)

    GP.db.routes = keep
    GP.session, GP.lastGather, GP.recentLoot = {}, nil, {}
    PLAYER.map, PLAYER.x, PLAYER.y = E, 0.5, 0.5
    GP:Changed()
end

---------------------------------------------------------------------------
STEP("dropdowns with the controller interface")
-- 1.23.2: with the controller interface on, the game's own controller code
-- takes over its menus; a menu opened by an addon got that code blocked
-- ("blocked from an action only available to the Blizzard UI") until /reload.
-- So with it on, dropdowns open our own list instead of the game's menu.
do
    local T = ns.Theme
    local menus = 0
    MenuUtil = { CreateContextMenu = function() menus = menus + 1 end }
    GP:OpenConfig("new")
    local dd = ui.newZone
    check(not T.GamepadUI(), "no controller interface in this game: mouse and keyboard")
    -- (never set on this one: nil in the game, but this fake hands back a function)
    rawset(dd, "disabled", false); rawset(dd, "menuTitle", false); rawset(dd, "menuLabels", false)
    Click(dd)
    check(menus == 1, "with mouse and keyboard the game's menu opens")
    local list = _G.GatherPathForeverChoiceList
    check(not (list and list:IsShown()), "and not our list")

    Enum = Enum or {}
    Enum.InputDeviceInterfaceType = { Mkb = 0, Gamepad = 1 }
    local style = 0
    C_InputInterfaceStyle = { GetCurrentStyle = function() return style end }
    check(not T.GamepadUI(), "mouse and keyboard interface")
    style = 1
    check(T.GamepadUI(), "controller interface")
    C_InputInterfaceStyle.GetCurrentStyle = function() error("no style") end
    check(not T.GamepadUI(), "an error reading it counts as mouse and keyboard")
    C_InputInterfaceStyle.GetCurrentStyle = function() return style end

    -- a long list of choices, so it scrolls (zone menu: 300 high = 15 rows)
    local keepKeys = dd.keys
    local keys = {}
    for i = 1, 40 do keys[i] = 9000 + i end
    dd.keys = keys
    local chosen
    local keepSetter = dd.setter
    dd.setter = function(k) chosen = k end
    Click(dd)
    list = _G.GatherPathForeverChoiceList
    check(menus == 1, "the controller interface: the game's menu is left alone")
    check(list and list:IsShown() and list.owner == dd, "our own list opens under the dropdown")
    local found = false
    for _, n in ipairs(UISpecialFrames) do if n == "GatherPathForeverChoiceList" then found = true end end
    check(found, "Escape closes it")
    check(list.visible == 15 and list.bar:IsShown(), "15 rows show, with a scroll bar")
    check(list.rows[1]:IsShown() and list.rows[1].key == 9001, "starting at the top")
    check(list.rows[16] == nil or not list.rows[16]:IsShown(), "no more rows than fit")
    list:GetScript("OnMouseWheel")(list, -1)
    check(list.offset == 3 and list.rows[1].key == 9004, "the mouse wheel scrolls it")
    list.bar:SetValue(999)
    check(list.offset == 25 and list.rows[15].key == 9040, "the bar stops at the last choice")
    list.bar:SetValue(-5)
    check(list.offset == 0, "and at the first")
    list.bar:SetValue(10)
    Click(list.rows[2])
    check(chosen == 9012, "a click on a row picks that choice")
    check(not list:IsShown() and not list.catcher:IsShown(), "and closes the list")

    -- it opens on the current choice, ticked
    dd.getter = function() return 9030 end
    Click(dd)
    check(list.offset == 22, "it opens with the current choice in sight")
    local ticked = 0
    for i = 1, list.visible do
        if list.rows[i].check:IsShown() then
            ticked = ticked + 1
            check(list.rows[i].key == 9030, "the current choice is ticked")
        end
    end
    check(ticked == 1, "only that one")
    check(list.catcher:IsShown(), "a click anywhere else...")
    Click(list.catcher)
    check(not list:IsShown(), "...closes it")
    Click(dd)
    check(list:IsShown())
    Click(dd)
    check(not list:IsShown(), "a second click on the dropdown closes it")

    -- a short list: no scroll bar, titles, own labels
    dd.keys = { 1, 2 }
    dd.menuTitle = "Pick one"
    dd.menuLabels = { [1] = "One", [2] = "Two" }
    Click(dd)
    check(list.visible == 2 and not list.bar:IsShown(), "two choices: two rows, no bar")
    check(list.title:IsShown() and list.title:GetText() == "Pick one", "the menu's title")
    check(list.rows[1]:GetText() == "One" and list.rows[2]:GetText() == "Two", "its labels")
    GP.config:Hide()
    Tick()
    check(not list:IsShown(), "closing the window closes the list")
    dd.menuTitle, dd.menuLabels = false, false

    -- disabled: nothing opens
    dd.disabled = true
    Click(dd)
    check(not list:IsShown(), "a greyed out dropdown does nothing")
    dd.disabled = false

    dd.keys, dd.setter, dd.getter = keepKeys, keepSetter, function() return nil end
    C_InputInterfaceStyle, MenuUtil = nil, nil
    Enum.InputDeviceInterfaceType = nil
end

---------------------------------------------------------------------------
STEP("1.24.0: dashed and dotted lines, half-step widths")
do
    local P = GP.DashPieces
    local solid = P("solid", 2, 0, 100)
    check(#solid == 1 and solid[1][1] == 0 and solid[1][2] == 100, "solid: the whole leg")
    local dashed = P("dashed", 2, 0, 100)   -- dashes 6 long, 4 apart
    check(#dashed == 10 and dashed[1][1] == 0 and dashed[1][2] == 6 and dashed[2][1] == 10, "dashed: 6 on, 4 off")
    local dotted = P("dotted", 2, 0, 100)   -- dots 2 long, 4 apart
    check(#dotted == 17 and dotted[1][2] == 2 and dotted[2][1] == 6, "dotted: 2 on, 4 off")
    local on = P("dashed", 2, 3, 100)       -- 3 pixels into the pattern from the last leg
    check(on[1][1] == 0 and on[1][2] == 3 and on[2][1] == 7, "the pattern runs on round a corner")
    check(#P("dashed", 4, 0, 0) == 0, "an empty leg")

    local wasShown = {}
    for i, r in ipairs(GP.db.routes) do wasShown[i] = r.shown; r.shown = false end
    local lr = { id = 990, mapID = E, name = "Style test", shown = true, color = { 1, 1, 1 },
        kinds = { ["Herb Gathering"] = { Peacebloom = true } },
        points = { 0.40, 0.40, 0.60, 0.40, 0.60, 0.60, 0.40, 0.60 } }
    table.insert(GP.db.routes, lr)
    GP.db.arrows = false
    WorldMapFrame:Show()
    GP:Changed()
    check(#Shown(pin.pool) == 4, "solid: a line a leg on the world map")
    GP.db.worldStyle = "dashed"
    GP:Changed()
    local n = #Shown(pin.pool)
    check(n > 20, "dashed: many short lines")
    local seg = Shown(pin.pool)[1]
    local len = math.sqrt((seg.__to[1] - seg.__from[1]) ^ 2 + (seg.__to[2] - seg.__from[2]) ^ 2)
    check(near(len, math.max(6, GP.db.worldWidth * 3), 0.01), "each dash 3 widths long")
    GP.db.worldStyle = "dotted"
    GP:Changed()
    local dots = #Shown(pin.pool)
    check(dots > n, "dotted: more, shorter pieces")
    local wasMax = GP.MAX_DASHES
    GP.MAX_DASHES = 5
    GP:Changed()
    check(#Shown(pin.pool) == #P("dotted", GP.db.worldWidth, 0, 200) + 3, "too many dots: the legs after are drawn solid")
    GP.MAX_DASHES = wasMax
    -- the minimap has its own style, clipped to its edge
    PLAYER.map, PLAYER.x, PLAYER.y = E, 0.5, 0.4
    GP.db.minimapStyle = "solid"
    GP:DrawMinimap(true)
    local solidLines = #Shown(GP.mm.pool)
    GP.db.minimapStyle = "dashed"
    GP:DrawMinimap(true)
    local mm = Shown(GP.mm.pool)
    check(#mm > solidLines, "dashed on the minimap")
    for _, l in ipairs(mm) do
        for _, p in ipairs({ l.__from, l.__to }) do
            check(p[1] * p[1] + p[2] * p[2] <= 70 * 70 + 0.01, "every dash inside the minimap's circle")
        end
    end
    check(GP.db.worldStyle == "dotted", "each map keeps its own style")
    -- half steps
    GP.db.minimapWidth = 2.5
    GP:DrawMinimap(true)
    check(Shown(GP.mm.pool)[1].__thickness == 2.5, "2.5 wide")
    GP.db.minimapWidth = 3
    GP:DrawMinimap()
    check(Shown(GP.mm.pool)[1].__thickness == 3, "a half step redraws the minimap")
    -- saved settings: put on a half step and in range, a style the addon doesn't know goes back to solid
    GatherPathForeverDB.worldWidth, GatherPathForeverDB.minimapStyle = 2.3, "wavy"
    GP:LoadSettings()
    check(GP.db.worldWidth == 2.5 and GP.db.minimapStyle == "solid", "widths on half steps, unknown styles solid")
    GP.db.worldStyle, GP.db.worldWidth = "solid", GP.DEFAULTS.worldWidth
    GP.db.minimapWidth, GP.db.arrows = GP.DEFAULTS.minimapWidth, true
    for i = #GP.db.routes, 1, -1 do if GP.db.routes[i] == lr then table.remove(GP.db.routes, i) end end
    for i, r in ipairs(GP.db.routes) do r.shown = wasShown[i] end
    GP:Changed()
end

STEP("1.24.0: guidance without TomTom, next stop distance, laps, picked stops")
do
    local wasShown = {}
    for i, r in ipairs(GP.db.routes) do wasShown[i] = r.shown; r.shown = false end
    local function P(xy, yy) return xy / 1600, yy / 1066 end
    local x1, y1 = P(400, 400); local x2, y2 = P(600, 400); local x3, y3 = P(600, 600); local x4, y4 = P(400, 600)
    local gr = { id = 991, mapID = E, name = "Laps", shown = true, color = { 1, 1, 1 },
        kinds = { ["Herb Gathering"] = { Peacebloom = true } }, points = { x1, y1, x2, y2, x3, y3, x4, y4 } }
    table.insert(GP.db.routes, gr)
    GP.session, GP.follow, GP.db.picked = {}, nil, {}
    TomTom = nil
    check(GP.db.arriveYards == 20 and GP.db.lapChat and GP.db.skipPicked, "20 yards, lap times and skipping on to start")
    PLAYER.map = E
    local t = FAKE_CLOCK
    local function at(x, y, dt)
        t = t + (dt or 30)
        FAKE_CLOCK = t
        PLAYER.x, PLAYER.y = P(x, y)
        return GP:UpdateWaypoint() or GP.follow
    end
    at(370, 600)
    check(GP.follow and GP.follow.route == gr and GP.follow.i == 4, "follows without TomTom: the nearest stop")
    at(400, 570)   -- 30 yards from stop 4
    check(GP.follow.i == 4, "30 yards: not there yet at 20")
    GP.db.arriveYards = 40
    at(400, 570, 1)
    check(GP.follow.i == 1, "Next stop at 40 yards: on to stop 1")
    GP.db.arriveYards = 20
    -- a lap: stop 1 round to stop 1
    at(400, 400, 60)
    check(GP.follow.i == 2 and GP.follow.lapAt == t, "stop 1 starts the lap clock")
    at(600, 400, 120); at(600, 600, 120); at(400, 600, 120)
    check(GP.follow.i == 1)
    at(400, 400, 120)
    check(GP.session[gr.id].laps == 1 and gr.stats.bestLap == 480, "a lap in 8 minutes")
    check(logHas("lap 1 on |cffffd100Laps|r: 8:00."), "its time in chat")
    check(GP:StatsText(gr):find("best lap 8:00", 1, true) and GP:StatsText(gr):find("1 lap", 1, true), GP:StatsText(gr))
    at(600, 400, 100); at(600, 600, 100); at(400, 600, 100); at(400, 400, 100)
    check(GP.session[gr.id].laps == 2 and gr.stats.bestLap == 400 and logHas("new best lap (was 8:00)."), "a quicker lap")
    at(600, 400, 150); at(600, 600, 150); at(400, 600, 150); at(400, 400, 150)
    check(gr.stats.bestLap == 400 and logHas("(best 6:40)."), "a slower one says the best")
    at(600, 400, 5); at(600, 600, 5); at(400, 600, 5); at(400, 400, 5)
    check(GP.session[gr.id].laps == 3 and gr.stats.bestLap == 400, "round in 20 seconds isn't a lap")
    -- going off somewhere else on the route starts the lap again
    at(600, 400, 60)
    check(GP.follow.i == 3)
    at(300, 700, 60)   -- over 250 yards from stop 3, stop 4 under half that: lost, back to the nearest stop
    check(GP.follow.i == 4 and GP.follow.lapAt == nil, "lost: no lap under way")
    at(400, 600, 30); at(400, 400, 30)
    check(GP.session[gr.id].laps == 3 - 0 and GP.follow.lapAt == t, "stop 1 starts a new one, the half lap didn't count")
    GP.db.lapChat = false
    local logged = #LOG
    at(600, 400, 100); at(600, 600, 100); at(400, 600, 100); at(400, 400, 100)
    check(GP.session[gr.id].laps == 4 and #LOG == logged, "lap times in chat off: counted, nothing said")
    GP.db.lapChat = true

    -- picked stops are passed over: Peacebloom at (600, 400) and (600, 600) were just picked
    gm:Add(E, "Herb Gathering", 1, x2, y2, true)
    gm:Add(E, "Herb Gathering", 1, x3, y3, true)
    GP.nodeVersion = GP.nodeVersion + 1
    local owned = GP:StopNodes(gr)
    check(owned[2] and owned[3] and not owned[1], "each node belongs to the stop nearest it")
    GP:AddPicked(E, "Herb Gathering", x2, y2)
    at(400, 400, 30)
    check(GP.follow.i == 3, "stop 2 picked: straight on to stop 3")
    GP:AddPicked(E, "Herb Gathering", x3, y3)
    at(410, 405, 1)
    check(GP.follow.i == 4, "stop 3 picked too: on to stop 4")
    GP.db.skipPicked = false
    GP.follow = nil
    at(400, 400, 1)
    check(GP.follow.i == 2, "skipping off: every stop")
    GP.db.skipPicked = true
    -- a stop with no node of its own (a bend round a hill) is never passed over
    GP.follow = nil
    at(600, 590, 1)   -- arrive at stop 3 (picked), heading for 4
    check(GP.follow.i == 4, "on to stop 4, which has no nodes")
    GP.db.picked = {}
    gm:Delete(E, "Herb Gathering", x2, y2); gm:Delete(E, "Herb Gathering", x3, y3)
    -- TomTom follows the same stop
    local points = {}
    TomTom = { AddWaypoint = function(_, m, x, y, opts) points[#points + 1] = { x = x, y = y, opts = opts } return #points end,
        RemoveWaypoint = function() end }
    GP.db.tomtom, GP.db.arriveYards = true, 35
    at(390, 590, 1)
    check(points[#points].x == x1 and points[#points].opts.arrivaldistance == 35, "TomTom: the same stop, our distance")
    GP.db.tomtom, GP.db.arriveYards, TomTom = false, 20, nil
    GP:UpdateWaypoint()
    for i = #GP.db.routes, 1, -1 do if GP.db.routes[i] == gr then table.remove(GP.db.routes, i) end end
    for i, r in ipairs(GP.db.routes) do r.shown = wasShown[i] end
    GP.follow, GP.session = nil, {}
    PLAYER.x, PLAYER.y = 0.5, 0.5
    GP:Changed()
end

STEP("1.24.0: bags nearly full")
do
    local free = { [0] = 5, 3, 0, 0, 0 }
    C_Container = { GetContainerNumFreeSlots = function(bag) return free[bag] or 0, 0 end }
    local wasShown = {}
    for i, r in ipairs(GP.db.routes) do wasShown[i] = r.shown; r.shown = false end
    local br = { id = 992, mapID = E, name = "Bags", shown = true, color = { 1, 1, 1 },
        kinds = { ["Herb Gathering"] = { Peacebloom = true } }, points = { 0.4, 0.4, 0.6, 0.4, 0.6, 0.6 } }
    table.insert(GP.db.routes, br)
    PLAYER.map, PLAYER.x, PLAYER.y = E, 0.5, 0.45
    local sounds = 0
    PlaySound = function() sounds = sounds + 1 end
    check(GP.DEFAULTS.bagSound == false, "no sound to start")
    GP.db.bagSound = true
    check(GP:FreeSlots() == 8, "free slots in every bag")
    check(GP:CheckBags() == nil and GP.bagsLow == nil, "8 free: nothing")
    free[1] = 0   -- 5 free
    free[0] = 2   -- 2 free
    FireEvent("BAG_UPDATE_DELAYED")
    check(GP.bagsLow == 2 and logHas("bags nearly full:|r 2 free slots left.") and sounds == 1, "2 free: warned, with a sound")
    check(GP:CheckBags() == nil and sounds == 1, "once")
    GP.db.hud = true
    GP:DrawHud(true)
    check(GP.hud.bags:IsShown() and GP.hud.bags:GetText() == "2 free bag slots", "on the HUD")
    free[0] = 0
    check(GP:CheckBags() == "full" and logHas("your bags are full.") and sounds == 2, "full: warned again")
    check(GP.hud.bags:GetText() == "Bags full")
    free[0] = 6
    check(GP:CheckBags() == nil and GP.bagsLow == nil and not GP.hud.bags:IsShown(), "room again: gone")
    free[0] = 1
    GP.db.bagSound = false
    check(GP:CheckBags() == "low" and sounds == 2, "warned again after making room, without the sound when it's off")
    GP.db.bagSound = true
    free[0] = 6; GP:CheckBags()
    br.shown = false
    free[0] = 1
    check(GP:CheckBags() == nil and GP.bagsLow == 1, "no route showing: not said, but kept for when one is")
    br.shown = true
    check(GP:CheckBags() == "low", "then said")
    free[0] = 6; GP:CheckBags()
    GP.db.bagWarn = false
    free[0] = 0
    check(GP:CheckBags() == nil and GP.bagsLow == nil, "warning off")
    GP.db.bagWarn, GP.db.hud, GP.db.bagSound = true, false, false
    free[0] = 6; GP:CheckBags()
    C_Container, PlaySound = nil, nil
    check(GP:FreeSlots() == nil and GP:CheckBags() == nil, "no bag API: nothing")
    for i = #GP.db.routes, 1, -1 do if GP.db.routes[i] == br then table.remove(GP.db.routes, i) end end
    for i, r in ipairs(GP.db.routes) do r.shown = wasShown[i] end
    GP:Changed()
end

STEP("1.24.0: Find Herbs / Find Minerals switch")
do
    local list = {
        { name = "Find Fish", spellID = 43308, active = false },
        { name = "Find Herbs", spellID = 2383, active = true },
        { name = "Find Minerals", spellID = 2580, active = false },
    }
    local wasMini = C_Minimap
    C_Minimap = setmetatable({
        GetNumTrackingTypes = function() return #list end,
        GetTrackingInfo = function(i) return list[i] end,
        SetTracking = function(i, on) list[i].active = on end,
    }, { __index = wasMini })
    Click(GP.minimapButton, "MiddleButton")
    check(list[3].active and not list[2].active, "herbs to minerals, from the minimap button")
    check(logHas("Find Minerals on."))
    check(GP:SwitchTracking() == "Find Herbs" and list[2].active and not list[3].active, "and back")
    list[2].active = false
    check(GP:SwitchTracking() == "Find Herbs", "neither on: herbs")
    list[2].active, list[3].active = true, true
    check(GP:SwitchTracking() == "Find Herbs" and not list[3].active, "both on: herbs only")
    table.remove(list, 3)
    check(GP:SwitchTracking() == "Find Herbs" and list[2].active, "only Herbalism: Find Herbs")
    SlashCmdList.GATHERPATHFOREVER("track")
    GatherPathForever_SwitchTracking()
    list = { { name = "Find Fish", active = false } }
    check(GP:SwitchTracking() == nil and logHas("knows neither Find Herbs nor Find Minerals"), "neither known")
    C_Minimap = wasMini
    check(BINDING_NAME_GATHERPATHFOREVER_TRACKING ~= nil, "a key binding")
end

STEP("1.24.0: best here")
do
    local wasRoutes = GP.db.routes
    local a = { id = 993, mapID = W, name = "A", shown = true, color = { 1, 1, 1 }, kinds = {}, points = { 0.1, 0.1, 0.2, 0.2 } }
    local b = { id = 994, mapID = W, name = "B", shown = true, color = { 1, 1, 1 }, kinds = {}, points = { 0.1, 0.1, 0.2, 0.2 } }
    GP.db.routes = { a }
    a.stats = { total = 5, best = { rate = 40, nodes = 5, secs = 600 } }
    check(GP:BestHere(W) == nil, "one route in the zone: no flag")
    GP.db.routes = { a, b }
    check(GP:BestHere(W) == a and GP:StatsText(a):find("Best here", 1, true) and not GP:StatsText(b):find("Best here"),
        "the route with the best run")
    b.stats = { total = 9, best = { rate = 60, nodes = 9, secs = 600 } }
    check(GP:BestHere(W) == b, "a better run elsewhere takes it")
    GP.db.routes = wasRoutes
end

STEP("1.24.0: sharing routes as text")
do
    local src = { id = 995, mapID = E, name = "Herbs; and | more = 100%", shown = true, color = { 0.25, 0.8, 1 },
        kinds = { ["Herb Gathering"] = { Peacebloom = true, ["Khadgar's Whisker"] = true }, Mining = { ["Copper Vein"] = true } },
        sight = 120, minutes = 15, allNodes = 40, nodes = 12, reversed = true,
        points = { 0.4012, 0.4, 0.6, 0.4001, 0.6, 0.6, 0.4, 0.6, 0.0001, 0.9999 } }
    local text = GP:ExportRoute(src)
    check(text:sub(1, 5) == "GPR1;" and not text:find("|", 1, true) and not text:find("\n"), "one line, no | in it")
    local d = assert(GP:ReadRouteText("  " .. text .. "  \n"))
    check(d.name == src.name and d.mapID == E and d.sight == 120 and d.minutes == 15 and d.allNodes == 40
        and d.nodes == 12 and d.reversed, "every setting comes back")
    check(near(d.color[1], 0.25, 0.003) and near(d.color[2], 0.8, 0.003) and near(d.color[3], 1, 0.003), "its color")
    check(d.kinds["Herb Gathering"]["Khadgar's Whisker"] and d.kinds["Herb Gathering"].Peacebloom
        and d.kinds.Mining["Copper Vein"], "its nodes")
    check(#d.points == #src.points, "every point")
    for i = 1, #src.points do check(near(d.points[i], src.points[i], 1e-9), "point " .. i .. " the same, in order") end
    -- a long terrain route stays short: about 2 characters a point
    local long = { id = 996, mapID = E, name = "Long", color = { 1, 1, 1 }, kinds = {}, points = {} }
    local x, y = 0.3, 0.3
    for i = 1, 1000 do x, y = x + 0.0007 * math.cos(i / 30), y + 0.0007 * math.sin(i / 30); long.points[#long.points + 1] = x; long.points[#long.points + 1] = y end
    for i = 1, #long.points do long.points[i] = math.floor(long.points[i] * 10000 + 0.5) / 10000 end
    local lt = GP:ExportRoute(long)
    check(#lt < 4 * 1000 + 100, "1000 points in under 4100 characters: " .. #lt)
    local ld = assert(GP:ReadRouteText(lt))
    for i = 1, #long.points do check(near(ld.points[i], long.points[i], 1e-9)) end
    -- damaged text is turned down
    check(GP:ReadRouteText("hello") == nil, "not a route")
    check(GP:ReadRouteText(text:sub(1, #text - 20)) == nil, "cut short")
    local changed = text:gsub("GPR1;Herbs", "GPR1;Herbz")
    check(GP:ReadRouteText(changed) == nil, "changed")
    check(GP.DecodePoints("g") == nil and GP.DecodePoints("!") == nil, "broken points")
    -- Import adds it, with a free name
    local before = #GP.db.routes
    local wasNames = {}
    GP:OpenConfig("routes")
    Click(ui.routesImport)
    check(ui.import:IsShown(), "Import opens a box to paste into")
    ui.import.box.edit:SetText("nonsense")
    Click(ui.import.ok)
    check(#GP.db.routes == before and ui.import:IsShown() and logHas("that isn't a GatherPath route"), "nonsense turned down")
    ui.import.box.edit:SetText(text)
    Click(ui.import.ok)
    local added = GP.db.routes[#GP.db.routes]
    check(#GP.db.routes == before + 1 and not ui.import:IsShown(), "imported")
    check(added.name == src.name and added.id ~= src.id and added.shown and #added.points == #src.points
        and added.reversed and added.length > 0, "as it was, shown, with its length")
    check(logHas("added |cffffd100" .. src.name), "said in chat")
    GP:ImportRoute(text)
    check(GP.db.routes[#GP.db.routes].name == src.name .. " (2)", "a name already taken gets (2)")
    GP:ImportRoute(text)
    check(GP.db.routes[#GP.db.routes].name == src.name .. " (3)", "then (3)")
    -- Share on a route's row
    local row = RowOf(added)
    check(row and not row.share.disabled, "a Share button on each route")
    Click(row.share)
    check(ui.share:IsShown() and ui.share.box.edit:GetText() == GP:ExportRoute(added), "its text, ready to copy")
    ui.share:Hide()
    for _ = 1, 3 do table.remove(GP.db.routes) end
    GP:Changed()
    -- the Sharing tab does the same without a window
    GP:OpenConfig("share")
    GP:ImportRoute(text)
    before = before + 1
    local other = GP.db.routes[#GP.db.routes]
    check(other and #ui.shareRoute.keys == #GP.db.routes, "every route can be picked")
    ui.shareRoute.Choose(other.id)
    check(ui.shareText.edit:GetText() == GP:ExportRoute(other), "the picked route's text")
    local first = GP.db.routes[1]
    ui.shareRoute.Choose(first.id)
    check(ui.shareText.edit:GetText() == GP:ExportRoute(first), "another one's")
    ui.sharePaste.edit:SetText("nonsense")
    Click(ui.shareImport)
    check(#GP.db.routes == before and ui.sharePaste.edit:GetText() == "nonsense", "nonsense stays to be fixed")
    ui.sharePaste.edit:SetText(text)
    Click(ui.shareImport)
    check(#GP.db.routes == before + 1 and ui.sharePaste.edit:GetText() == "", "imported, and the box is empty again")
    check(#ui.shareRoute.keys == #GP.db.routes, "and it can be picked")
    local send, sentWhat = GP.SendRoute, nil
    GP.SendRoute = function(_, r, chan, target) sentWhat = { r, chan, target } return true end
    Click(ui.shareParty)
    check(sentWhat[1] == first and sentWhat[2] == "PARTY", "Send to party sends the picked one")
    ui.sharePlayer:SetText("Friend")
    Click(ui.shareToPlayer)
    check(sentWhat[1] == first and sentWhat[2] == "WHISPER" and sentWhat[3] == "Friend", "Send to player too")
    GP.SendRoute = send
    local wasRoutes = GP.db.routes
    GP.db.routes = {}
    GP:RefreshConfig()
    check(ui.shareText.edit:GetText() == "" and ui.shareRoute:GetText() == "No routes yet", "no routes: nothing to copy")
    GP.db.routes = wasRoutes
    table.remove(GP.db.routes)
    table.remove(GP.db.routes)
    GP:Changed()
end

STEP("1.24.0: sending a route to your party or a player")
do
    local sent, results = {}, {}
    C_ChatInfo = { SendAddonMessage = function(prefix, msg, chan, target)
        local r = table.remove(results, 1) or 0
        if r == 0 then sent[#sent + 1] = { prefix = prefix, msg = msg, chan = chan, target = target } end
        return r
    end }
    UnitName = function(u) if u == "player" then return "Me" end end
    IsInGroup = function() return false end
    local route = GP.db.routes[1]
    check(GP:SendRoute(route, "PARTY") == false and logHas("not in a party"), "no party: nothing sent")
    check(GP:SendRoute(route, "WHISPER", "  ") == false and logHas("type the name of the player"), "no name: nothing sent")
    IsInGroup = function() return true end
    local wasChunk = GP.SHARE_CHUNK
    GP.SHARE_CHUNK = 40   -- small pieces, so it takes several
    results = { 0, 3 }    -- the second piece is too fast for the game the first time
    check(GP:SendRoute(route, "PARTY"), "sending")
    for _ = 1, 400 do Tick(0.1) end
    local text = GP:ExportRoute(route)
    local pieces = math.ceil(#text / 40)
    check(#sent == pieces and sent[1].prefix == "GPForever" and sent[1].chan == "PARTY", "every piece, to the party")
    check(logHas("sent |cffffd100" .. route.name .. "|r to your party."), "said when it's all gone")
    -- they arrive (in any order, twice over) at a friend's: asked, then added
    local before = #GP.db.routes
    GP.offers = {}
    for i = #sent, 1, -1 do FireEvent("CHAT_MSG_ADDON", "GPForever", sent[i].msg, "PARTY", "Friend-Realm") end
    check(#GP.db.routes == before and ui.offer and ui.offer:IsShown(), "asked first")
    check(ui.offer.text:GetText():find("Friend%-Realm") and ui.offer.text:GetText():find(route.name, 1, true), "who and what")
    Click(ui.offer.yes)
    check(#GP.db.routes == before + 1 and not ui.offer:IsShown(), "Add route adds it")
    check(GP.db.routes[#GP.db.routes].name == route.name .. " (2)" and logHas("from Friend-Realm"), "named so it doesn't clash")
    table.remove(GP.db.routes)
    -- No thanks, and Escape, add nothing
    for i = 1, #sent do GP:OnShareMessage("GPForever", sent[i].msg, "PARTY", "Friend") end
    Click(ui.offer.no)
    for i = 1, #sent do GP:OnShareMessage("GPForever", sent[i].msg, "PARTY", "Friend") end
    ui.offer:Hide()
    check(#GP.db.routes == before and #GP.offers == 0, "No thanks and Escape add nothing")
    -- your own, half a route, junk, and offers turned off
    for i = 1, #sent do GP:OnShareMessage("GPForever", sent[i].msg, "PARTY", "Me") end
    check(#GP.offers == 0, "your own messages are ignored")
    for i = 2, #sent do GP:OnShareMessage("GPForever", sent[i].msg, "PARTY", "Other") end
    check(#GP.offers == 0, "half a route waits")
    FAKE_CLOCK = FAKE_CLOCK + GP.SHARE_STALE + 1
    GP:OnShareMessage("GPForever", sent[1].msg, "PARTY", "Other")
    check(#GP.offers == 0, "and goes stale")
    GP:OnShareMessage("GPForever", "R1:zz:1:2:x", "PARTY", "Other")
    GP:OnShareMessage("GPForever", "R1:ab:1:999999:x", "PARTY", "Other")
    GP:OnShareMessage("GPForever", "R1:ab:1:1:GPR1;nonsense", "PARTY", "Other")
    check(#GP.offers == 0 and logHas("arrived damaged"), "junk is ignored")
    GP.db.shareAccept = false
    for i = 1, #sent do GP:OnShareMessage("GPForever", sent[i].msg, "PARTY", "Friend") end
    check(#GP.offers == 0 and not ui.offer:IsShown(), "offers off: turned down quietly")
    GP.db.shareAccept = true
    GP.db.hudShare = false
    for i = 1, #sent do GP:OnShareMessage("GPForever", sent[i].msg, "PARTY", "Friend") end
    check(#GP.offers == 1, "routes come whether picks are shared or not")
    GP:AnswerOffer(false)
    GP.db.hudShare = true
    -- whispered: only from your party, guild and friends
    GetNormalizedRealmName = function() return "Home" end
    GP.inbox = {}
    GP:OnShareMessage("GPForever", sent[1].msg, "WHISPER", "Stranger-Home")
    check(not next(GP.inbox), "nothing of a stranger's route is kept")
    local function whispered(from)
        for i = 1, #sent do GP:OnShareMessage("GPForever", sent[i].msg, "WHISPER", from) end
        local n = #GP.offers
        while #GP.offers > 0 do GP:AnswerOffer(false) end
        return n == 1
    end
    check(not whispered("Stranger-Home") and #GP.offers == 0, "a stranger's is turned down, nothing kept")
    UnitInParty = function(u) return u == "Pal" end
    check(whispered("Pal-Home") and not whispered("Pal-Away"), "party, and not their namesake on another realm")
    UnitInParty, IsInGuild = nil, function() return true end
    C_GuildInfo = { MemberExistsByName = function(n) return n == "Mate" end }
    check(whispered("Mate-Home") and not whispered("Stranger-Home"), "guild")
    IsInGuild, C_GuildInfo = nil, nil
    C_FriendList = { GetFriendInfo = function(n) if n == "Bud" then return { name = n } end end }
    check(whispered("Bud") and not whispered("Stranger"), "friends")
    C_FriendList = nil
    BNGetNumFriends = function() return 1 end
    C_BattleNet = { GetFriendNumGameAccounts = function() return 2 end,
        GetFriendGameAccountInfo = function(_, k) if k == 2 then return { characterName = "Bnet", realmName = "Far Away" } end end }
    check(whispered("Bnet-FarAway") and not whispered("Bnet-Home") and not whispered("Stranger-FarAway"), "Battle.net friends")
    BNGetNumFriends, C_BattleNet, GetNormalizedRealmName = nil, nil, nil
    -- to a player, and a player who's offline
    sent = {}
    check(GP:SendRoute(route, "WHISPER", " Friend "), "to a player")
    for _ = 1, 400 do Tick(0.1) end
    check(#sent == pieces and sent[1].chan == "WHISPER" and sent[1].target == "Friend", "whispered to them")
    sent, results = {}, { 12 }
    GP:SendRoute(route, "WHISPER", "Gone")
    for _ = 1, 50 do Tick(0.1) end
    check(#sent == 0 and #GP.outbox == 0 and logHas("(that player is offline)"), "offline: the rest isn't sent")
    GP.SHARE_CHUNK = wasChunk
    C_ChatInfo, UnitName, IsInGroup = nil, nil, nil
end

STEP("1.24.0: skill colours on New route, Only what I can gather")
do
    local profs = { { 182, 30 } }   -- Herbalism at 30
    GetProfessions = function() return profs[1] and 1 or nil, profs[2] and 2 or nil end
    GetProfessionInfo = function(i) return "P", 0, profs[i][2], 300, 1, 0, profs[i][1] end
    GP.gatherKinds = nil
    check(GP:GatherSkill("Herb Gathering") == 30 and GP:GatherSkill("Mining") == nil, "skill read")
    check(GP.SkillColor(60, 70) == "red" and GP.SkillColor(60, 50) == "orange" and GP.SkillColor(60, 15) == "yellow"
        and GP.SkillColor(60, 1) == "green" and GP.SkillColor(100, 1) == "green" and GP.SkillColor(101, 1) == "grey", "colours")
    check(GP:NodeSkill("Poor Copper Vein") == 1 and GP:NodeSkill("Wilted Peacebloom") == 1 and GP:NodeSkill("Bloom") == nil,
        "poor and wilted count as the plain kind")
    GP:OpenConfig("new")
    Click(ui.myZone)
    local function label(name) return SwitchFor(name) and SwitchFor(name).label:GetText() end
    check(label("Peacebloom"):find("|cff" .. GP.SKILL_COLORS.yellow .. "Peacebloom", 1, true), "Peacebloom yellow at 30")
    check(label("Silverleaf"):find(GP.SKILL_COLORS.yellow, 1, true), "Silverleaf too")
    check(label("Copper Vein"):find(GP.SKILL_COLORS.red, 1, true), "no Mining: Copper Vein red")
    Click(SwitchFor("Copper Vein"))
    check(GP.db.onlyGather == false and not ui.onlyGather:IsOn(), "Only what I can gather off to start")
    Click(ui.onlyGather)
    check(GP.db.onlyGather and SwitchFor("Peacebloom") and not SwitchFor("Copper Vein"), "on: Copper Vein gone")
    Click(SwitchFor("Peacebloom"))
    Click(ui.makeButton)
    RunJobs()
    local made = GP.db.routes[#GP.db.routes]
    check(made.kinds["Herb Gathering"].Peacebloom and not made.kinds.Mining, "a hidden node isn't in the route")
    GP:DeleteRoute(made)
    profs = { { 186, 20 } }   -- a miner at 20, no herbalism
    GP.gatherKinds = nil
    GP:OpenConfig("new")
    Click(ui.myZone)
    check(SwitchFor("Copper Vein") and not SwitchFor("Peacebloom"), "a miner sees ore")
    check(label("Copper Vein"):find(GP.SKILL_COLORS.orange, 1, true), "Copper Vein orange at 20")
    Click(ui.onlyGather)
    check(SwitchFor("Peacebloom"), "off: everything again")
    GetProfessions, GetProfessionInfo, GP.gatherKinds = nil, nil, nil
    GP:RefreshConfig()
    check(label("Peacebloom"):find("^Peacebloom |cff8a8070%(%d+%)|r$"), "no profession API: no colours")
    GP.config:Hide()
end

STEP("1.24.0: What's New once after updating")
do
    local timers = {}
    C_Timer = { After = function(s, fn) timers[#timers + 1] = fn end }
    -- an update from an older version: shown once, a few seconds after logging in
    GatherPathForeverDB.whatsNew = "1.23.2"
    GP:LoadSettings()
    check(not GP.firstRun and GP:WhatsNewDue(), "due after updating")
    FireEvent("PLAYER_LOGIN")
    check(#timers == 1 and not (ui.whatsNew and ui.whatsNew:IsShown()), "not straight away")
    IN_COMBAT = true
    timers[1]()
    check(not (ui.whatsNew and ui.whatsNew:IsShown()) and GP:WhatsNewDue(), "not in combat")
    IN_COMBAT = false
    FireEvent("PLAYER_REGEN_ENABLED")
    check(ui.whatsNew:IsShown() and GatherPathForeverDB.whatsNew == GP.WHATS_NEW.version, "after combat, then remembered")
    ui.whatsNew:Hide()
    timers = {}
    FireEvent("PLAYER_LOGIN")
    check(#timers == 0, "not again")
    SlashCmdList.GATHERPATHFOREVER("whatsnew")
    check(ui.whatsNew:IsShown(), "/gpf whatsnew shows it again")
    -- Don't show these again
    Click(ui.whatsNew.stop)
    check(GP.db.whatsNewShow == false and ui.whatsNew.stop:IsOn(), "ticked")
    ui.whatsNew:Hide()
    GP.db.whatsNew, timers = "1.23.2", {}
    FireEvent("PLAYER_LOGIN")
    check(#timers == 0 and not ui.whatsNew:IsShown() and not GP:WhatsNewDue(), "stopped, and this one isn't kept for later")
    SlashCmdList.GATHERPATHFOREVER("whatsnew")
    check(ui.whatsNew:IsShown(), "/gpf whatsnew still works")
    Click(ui.whatsNew.stop)
    check(GP.db.whatsNewShow, "and unticking brings them back")
    ui.whatsNew:Hide()
    -- a first install doesn't show it
    local was = GatherPathForeverDB
    GatherPathForeverDB = nil
    GP:LoadSettings()
    check(GP.firstRun and not GP:WhatsNewDue(), "new players aren't told what's new")
    GatherPathForeverDB = was
    GP:LoadSettings()
    C_Timer = nil
end

STEP("1.25.0: Only my professions hides other professions' routes")
do
    local keep, wasMap, wasRadius = GP.db.routes, WorldMapFrame:GetMapID(), VIEW_RADIUS
    local px, py, pm = PLAYER.x, PLAYER.y, PLAYER.map
    local function R(id, name, kinds, points)
        return { id = id, mapID = E, name = name, shown = true, color = { 1, 1, 1 }, kinds = kinds, points = points }
    end
    local herb = R(951, "Herbs", { ["Herb Gathering"] = { Peacebloom = true } },
        { 0.40, 0.40, 0.60, 0.40, 0.60, 0.60, 0.40, 0.60 })
    local ore = R(952, "Ore", { Mining = { ["Copper Vein"] = true } }, { 0.3, 0.3, 0.7, 0.7, 0.3, 0.7 })
    local both = R(953, "Both", { ["Herb Gathering"] = { Peacebloom = true }, Mining = { ["Copper Vein"] = true } },
        { 0.45, 0.45, 0.55, 0.45, 0.55, 0.55 })
    local fish = R(954, "Fish", { Fishing = { ["Floating Wreckage"] = true } }, { 0.2, 0.2, 0.25, 0.25, 0.2, 0.3 })
    GP.db.routes = { herb, ore, both, fish }
    PLAYER.map, PLAYER.x, PLAYER.y = E, 0.5, 0.5
    VIEW_RADIUS = 5000
    WorldMapFrame:Show()
    WorldMapFrame:SetMapID(E)
    GP.gatherKinds = nil
    GP:Changed()
    local function Lines() return #Shown(GP.provider.pin.pool), #Shown(GP.mm.pool) end
    check(GP.DEFAULTS.routesMine == true, "on to start")
    local w0, m0 = Lines()
    check(w0 > 0 and m0 > 0, "lines drawn")
    check(GP:Showing(herb) and GP:Showing(ore) and GP:Showing(both), "no gathering profession: every route")
    local profs = { 186 }   -- Mining
    GetProfessions = function() return profs[1] and 1 or nil, profs[2] and 2 or nil end
    GetProfessionInfo = function(i) return "P", 0, 1, 300, 1, 0, profs[i] end
    FireEvent("SKILL_LINES_CHANGED")
    check(not GP:Showing(herb) and herb.shown == true, "a miner: the herb route hides, its own switch left on")
    check(GP:Showing(ore) and GP:Showing(both) and GP:Showing(fish), "ore, herbs and ore, and fishing stay")
    local w1, m1 = Lines()
    check(w1 == w0 - 4 and m1 < m0, "its lines leave the world map and minimap at once")
    check(GP:StatsRoute(E, "Herb Gathering", 0.40, 0.40, "Peacebloom") == both, "its herbs count for the route showing")
    -- the Routes tab: the switch, and the row says why
    GP:OpenConfig("routes")
    check(ui.routesMine and ui.routesMine:IsOn(), "a switch on the Routes tab")
    local rowH, rowO
    for _, r in ipairs(ui.routeRows) do
        if r.route == herb then rowH = r elseif r.route == ore then rowO = r end
    end
    check(rowH.info:GetText():find("not this character's profession", 1, true) and rowH.show:IsOn()
        and rowH.show:GetAlpha() < 1, "the row says it's hidden here, Show still on but faded")
    check(not rowO.info:GetText():find("profession", 1, true) and rowO.show:GetAlpha() == 1, "the ore row as it was")
    -- favourites: another profession's favourite changes nothing; yours leaves the herb route's switch alone
    herb.favourite = true
    GP.pickedZone = nil
    FireEvent("ZONE_CHANGED_NEW_AREA")
    check(ore.shown and both.shown and fish.shown and herb.shown, "the herb favourite does nothing on a miner")
    GP:SetFavourite(ore, true)
    check(ore.shown and not both.shown and not fish.shown and herb.shown,
        "the ore favourite: the zone's other routes off, but not the herb route the miner can't see")
    both.shown, fish.shown, ore.favourite = true, true, nil
    -- switched off: every route again
    Click(ui.routesMine)
    check(GP.db.routesMine == false and GP:Showing(herb), "switched off: the herb route shows")
    check(Lines() == w0, "with its lines")
    Click(ui.routesMine)
    check(GP.db.routesMine == true and not GP:Showing(herb))
    -- both professions: everything; Herbalism only: the ore route hides
    profs = { 182, 186 }
    FireEvent("SKILL_LINES_CHANGED")
    check(GP:Showing(herb) and GP:Showing(ore) and Lines() == w0, "both professions: every route")
    profs = { 182, 393 }
    FireEvent("SKILL_LINES_CHANGED")
    check(GP:Showing(herb) and not GP:Showing(ore) and GP:Showing(both), "Herbalism only: the ore route hides")
    -- professions not loaded at login yet: everything shows, then it hides once they are, without an event
    GP.gatherKinds = nil
    local wasP, wasI = GetProfessions, GetProfessionInfo
    GetProfessions, GetProfessionInfo = nil, nil
    check(GP:Showing(ore), "can't tell yet: shows")
    GP:Changed()
    check(#Shown(GP.mm.pool) == m0, "every route on the minimap")
    GetProfessions, GetProfessionInfo = wasP, wasI
    FAKE_CLOCK = FAKE_CLOCK + GP.GATHER_RETRY
    GP:DrawMinimap()
    check(not GP:Showing(ore) and #Shown(GP.mm.pool) < m0, "found later: hidden, and the minimap redraws on its own")
    GetProfessions, GetProfessionInfo = nil, nil
    GP.gatherKinds = nil
    GP.db.routes, VIEW_RADIUS = keep, wasRadius
    PLAYER.x, PLAYER.y, PLAYER.map = px, py, pm
    if wasMap then WorldMapFrame:SetMapID(wasMap) end
    GP:Changed()
end

STEP("saved routes come back, and junk is dropped")
local saved = GatherPathForeverDB
saved.routes[#saved.routes + 1] = "junk"
saved.routes[#saved.routes + 1] = { mapID = E }
saved.worldWidth = 99
GP:LoadSettings()
check(#GP.db.routes == 1 and GP.db.routes[1].name == "Elwynn herbs", "the real route stays")
check(GP.db.worldWidth == 10, "out-of-range settings are kept in range")
saved.rangeYards, saved.rangeColor = 999, "junk"
GP:LoadSettings()
check(GP.db.rangeYards == 200 and GP.db.rangeColor[2] == 0.80, "the range circle's settings too")
saved.sight, saved.sight100 = 50, nil
GP:LoadSettings()
check(GP.db.sight == GP.DEFAULTS.sight, "1.1.0's 50 yards becomes the default")
GP.db.sight = 50
GP:LoadSettings()
check(GP.db.sight == 50, "but 50 picked later stays")
local points = #GP.db.routes[1].points
GP.db.routes[1].merge, GP.db.merge = 20, 20   -- from before 1.3.0
GP:LoadSettings()
check(GP.db.routes[1].merge == nil and GP.db.merge == nil, "the old merge setting is gone")
check(#GP.db.routes[1].points == points, "and the route's loop is left as it was")
saved.alpha, saved.worldAlpha, saved.minimapAlpha = 50, nil, nil   -- one Opacity before 1.5.0
saved.worldColor, saved.minimapColor = "junk", { 2, -1, 0.5 }
GP:LoadSettings()
check(GP.db.worldAlpha == 50 and GP.db.minimapAlpha == 50 and GP.db.alpha == nil, "the old opacity carries over to both")
check(GP.db.worldColor[1] == 1 and GP.db.worldColor[2] == 0.82, "a broken color goes back to gold")
local mc = GP.db.minimapColor
check(mc[1] == 1 and mc[2] == 0 and mc[3] == 0.5, "a color is kept between 0 and 1")
saved.alpha = 30
GP:LoadSettings()
check(GP.db.worldAlpha == 50, "but only once")
GP.db.routes[1].minutes, GP.db.routes[1].allNodes = 10, 40
GP:LoadSettings()
check(GP.db.routes[1].minutes == 10 and GP.db.routes[1].allNodes == 40, "a timed run keeps its time")
GP.db.routes[1].minutes = "junk"
GP:LoadSettings()
check(GP.db.routes[1].minutes == nil and GP.db.routes[1].allNodes == nil, "a broken time: the whole zone")

STEP("without GatherMate2")
GatherMate2 = nil
check(not GP:HasGatherMate())
check(GP:NewRoute({ mapID = E, kinds = { Mining = { ["Copper Vein"] = true } } }) == nil and logHas("needs GatherMate2"))
GP:OpenConfig("new")
check(#GP:ZoneNodes(E) == 0)
GP:OpenConfig("routes")
check(GP:NodeCount(GP.db.routes[1]) == 9, "routes already made still work")

LOG[#LOG + 1] = "PASSED"
