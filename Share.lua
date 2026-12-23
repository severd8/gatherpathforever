-- GatherPath Forever: sharing routes (since 1.24.0).
--
-- A route becomes one line of text ("GPR1;..."): its name, zone, color, kinds
-- of node, settings and its loop's points in the order you ride them (so a
-- route someone turned round, or started somewhere, comes out the same).
-- Copy it from the Share window and paste it into Import, or send it straight
-- to your party or a player: the text goes in pieces as addon messages
-- (prefix GPForever, "R1:<transfer>:<piece>:<pieces>:<text>"), and they're
-- asked whether to add it.

local ADDON, ns = ...
local GP = ns.GP
local Print = GP.Print
local floor, max, min = math.floor, math.max, math.min

GP.SHARE_HEAD = "GPR1"
GP.SHARE_CHUNK = 200       -- characters of route text in one addon message
GP.SHARE_GAP = 0.2         -- seconds between messages
GP.SHARE_RETRY = 1.5       -- seconds to wait when the game says we're sending too fast
GP.SHARE_MAX_PIECES = 400  -- a route longer than this (80,000 characters) isn't sent or taken
GP.SHARE_STALE = 120       -- seconds: a route half received this long is dropped

local function Readable(v)
    return v ~= nil and not (issecretvalue and issecretvalue(v))
end

local function Now()
    if time then return time() end
    return GetTime()
end

---------------------------------------------------------------------------
-- Text
---------------------------------------------------------------------------
-- Names can hold anything; the characters the text uses to split itself
-- (and | which the game's text boxes treat specially) become %XX
local function Escape(text)
    return (tostring(text):gsub("[%%;,~=:|\n\r]", function(c) return ("%%%02X"):format(c:byte()) end))
end
local function Unescape(text)
    return (text:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end))
end
GP.ShareEscape, GP.ShareUnescape = Escape, Unescape

-- Points: map positions to 4 places as whole numbers 0-10000, each the
-- difference from the one before, zigzagged (0, -1, 1, -2... -> 0, 1, 2, 3...)
-- and written 5 bits a character, low first; characters from the second half
-- of the alphabet mean "more follows"
local ALPHA = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local VALUE = {}
for i = 1, #ALPHA do VALUE[ALPHA:sub(i, i)] = i - 1 end

local function EncodePoints(points)
    local out, last = {}, 0
    for i = 1, #points do
        local v = floor(points[i] * 10000 + 0.5)
        local d = v - last
        last = v
        local z = d >= 0 and d * 2 or -d * 2 - 1
        repeat
            local digit = z % 32
            z = floor(z / 32)
            local c = z > 0 and digit + 32 or digit
            out[#out + 1] = ALPHA:sub(c + 1, c + 1)
        until z == 0
    end
    return table.concat(out)
end

local function DecodePoints(text)
    local out, last, z, shift = {}, 0, 0, 1
    for i = 1, #text do
        local c = VALUE[text:sub(i, i)]
        if not c then return nil end
        if c >= 32 then
            z = z + (c - 32) * shift
            shift = shift * 32
            if shift > 2 ^ 40 then return nil end
        else
            z = z + c * shift
            local d = (z % 2 == 0) and z / 2 or -(z + 1) / 2
            last = last + d
            out[#out + 1] = last / 10000
            z, shift = 0, 1
        end
    end
    if shift ~= 1 then return nil end   -- cut off half way through a number
    return out
end
GP.EncodePoints, GP.DecodePoints = EncodePoints, DecodePoints

local function Checksum(text)
    local sum = 0
    for i = 1, #text do sum = (sum * 31 + text:byte(i)) % 65521 end
    return ("%04x"):format(sum)
end

local function KindIndex(kind)
    for i, k in ipairs(GP.KINDS) do if k == kind then return i end end
end

-- A route as one line of text
function GP:ExportRoute(route)
    local c = route.color or { 1, 0.82, 0 }
    local kinds = {}
    local list = {}
    for kind in pairs(route.kinds) do list[#list + 1] = kind end
    table.sort(list)
    for _, kind in ipairs(list) do
        local names = {}
        for name, on in pairs(route.kinds[kind]) do if on then names[#names + 1] = Escape(name) end end
        table.sort(names)
        if #names > 0 then kinds[#kinds + 1] = (KindIndex(kind) or Escape(kind)) .. "=" .. table.concat(names, ",") end
    end
    local fields = {
        self.SHARE_HEAD,
        Escape(route.name),
        tostring(route.mapID),
        ("%02x%02x%02x"):format(floor(c[1] * 255 + 0.5), floor(c[2] * 255 + 0.5), floor(c[3] * 255 + 0.5)),
        tostring(floor(route.sight or 0)),
        route.minutes and tostring(floor(route.minutes)) or "",
        route.reversed and "r" or "",
        tostring(floor(route.nodes or self:RouteNodes(route))),
        route.allNodes and tostring(floor(route.allNodes)) or "",
        table.concat(kinds, "~"),
        EncodePoints(route.points),
    }
    local body = table.concat(fields, ";")
    return body .. ";" .. Checksum(body)
end

-- Reads route text: a table to hand to AddSharedRoute, or nil and why not
function GP:ReadRouteText(text)
    if type(text) ~= "string" then return nil, "that isn't a GatherPath route." end
    text = text:gsub("%s+$", ""):gsub("^%s+", "")
    local f = {}
    for part in (text .. ";"):gmatch("([^;]*);") do f[#f + 1] = part end
    if f[1] ~= self.SHARE_HEAD then return nil, "that isn't a GatherPath route (it should start with GPR1)." end
    if #f ~= 12 then return nil, "that route text is cut short or has extra bits. Copy the whole line again." end
    local body = text:sub(1, #text - 5)
    if Checksum(body) ~= f[12] then return nil, "that route text has been changed or cut short. Copy the whole line again." end
    local name = Unescape(f[2]):match("^%s*(.-)%s*$")
    local mapID = tonumber(f[3])
    local r, g, b = f[4]:match("^(%x%x)(%x%x)(%x%x)$")
    local sight, minutes = tonumber(f[5]), tonumber(f[6])
    local nodes, allNodes = tonumber(f[8]), tonumber(f[9])
    if name == "" or not mapID or not r or not sight or not nodes then
        return nil, "that route text is damaged. Copy the whole line again."
    end
    local kinds = {}
    for entry in f[10]:gmatch("[^~]+") do
        local k, names = entry:match("^([^=]+)=(.+)$")
        if not k then return nil, "that route text is damaged. Copy the whole line again." end
        local kind = tonumber(k) and GP.KINDS[tonumber(k)] or Unescape(k)
        kinds[kind] = kinds[kind] or {}
        for n in names:gmatch("[^,]+") do kinds[kind][Unescape(n)] = true end
    end
    local points = DecodePoints(f[11])
    if not points or #points < 4 or #points % 2 ~= 0 then
        return nil, "that route text is damaged. Copy the whole line again."
    end
    for _, v in ipairs(points) do
        if v < 0 or v > 1 then return nil, "that route text is damaged. Copy the whole line again." end
    end
    return {
        name = name, mapID = mapID,
        color = { tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255 },
        sight = max(0, min(GP.RANGES.sight[2], sight)),
        minutes = (minutes and minutes > 0) and minutes or nil,
        reversed = f[7] == "r" or nil,
        nodes = nodes, allNodes = (minutes and minutes > 0) and allNodes or nil,
        kinds = kinds, points = points,
    }
end

-- A name not yet taken in that zone: "Name", then "Name (2)", "Name (3)"...
function GP:FreeRouteName(mapID, name)
    if not self:RouteNamed(mapID, name) then return name end
    local base = name:gsub("%s*%(%d+%)$", "")
    local i = 2
    while self:RouteNamed(mapID, ("%s (%d)"):format(base, i)) do i = i + 1 end
    return ("%s (%d)"):format(base, i)
end

-- Adds a route read by ReadRouteText. from: who sent it (for chat), or nil
function GP:AddSharedRoute(data, from)
    local route = {
        id = self.db.nextID,
        mapID = data.mapID,
        name = self:FreeRouteName(data.mapID, data.name),
        kinds = data.kinds,
        sight = data.sight,
        minutes = data.minutes,
        allNodes = data.allNodes,
        reversed = data.reversed,
        color = { unpack(data.color) },
        shown = true,
        points = data.points,
        nodes = data.nodes,
    }
    self.db.nextID = self.db.nextID + 1
    route.length = self:RouteLength(route)
    table.insert(self.db.routes, route)
    Print(("added |cffffd100%s|r in %s%s: %d nodes, %s round. Rebuild it to fit your own GatherMate2 nodes.")
        :format(route.name, self:MapName(route.mapID), from and (" from " .. from) or "", route.nodes,
            self.FormatYards(route.length)))
    self:Changed()
    return route
end

-- Import: route text pasted in. Returns the new route, or nil (and says why in chat)
function GP:ImportRoute(text)
    local data, why = self:ReadRouteText(text)
    if not data then
        Print(why)
        return nil
    end
    return self:AddSharedRoute(data)
end

---------------------------------------------------------------------------
-- Sending to your party or a player
---------------------------------------------------------------------------
GP.outbox = {}   -- { { msg, chan, target, done = text for chat when it's the last } }

local function SendNext(self)
    local item = self.outbox[1]
    if not item then return true end
    local ok, result = pcall(C_ChatInfo.SendAddonMessage, self.SHARE_PREFIX, item.msg, item.chan, item.target)
    -- too fast for the game: try the same piece again in a moment
    if ok and (result == 3 or result == 8) then return false, self.SHARE_RETRY end
    table.remove(self.outbox, 1)
    if not ok or (type(result) == "number" and result ~= 0) then
        -- couldn't send (left the group, player offline...): drop the rest of this route
        local id = item.id
        for i = #self.outbox, 1, -1 do if self.outbox[i].id == id then table.remove(self.outbox, i) end end
        Print(("couldn't send |cffffd100%s|r%s."):format(item.name,
            result == 12 and " (that player is offline)" or result == 5 and " (you're not in a group)" or ""))
        return #self.outbox == 0
    end
    if item.done then Print(item.done) end
    return #self.outbox == 0
end

local function Pump(self)
    local f = self.shareFrame
    if not f then
        f = CreateFrame("Frame")
        f.wait = 0
        f:SetScript("OnUpdate", function(frame, elapsed)
            frame.wait = frame.wait - (elapsed or 0)
            if frame.wait > 0 then return end
            local empty, wait = SendNext(self)
            frame.wait = wait or self.SHARE_GAP
            if empty and not wait then frame:Hide() end
        end)
        self.shareFrame = f
    end
    f:Show()
end
GP.PumpShare = Pump

-- chan: "PARTY" (your party or raid) or "WHISPER" with a player's name
function GP:SendRoute(route, chan, target)
    if not (C_ChatInfo and C_ChatInfo.SendAddonMessage) then
        Print("this game client can't send routes.")
        return false
    end
    if chan == "WHISPER" then
        target = type(target) == "string" and target:match("^%s*(.-)%s*$") or ""
        if target == "" then
            Print("type the name of the player to send it to.")
            return false
        end
    else
        if not (IsInGroup and IsInGroup()) then
            Print("you're not in a party, so there's nobody to send it to.")
            return false
        end
        chan = (IsInRaid and IsInRaid()) and "RAID" or "PARTY"
        target = nil
    end
    local text = self:ExportRoute(route)
    local total = math.ceil(#text / self.SHARE_CHUNK)
    if total > self.SHARE_MAX_PIECES then
        Print(("|cffffd100%s|r is too long to send. Copy its text from the Share window instead."):format(route.name))
        return false
    end
    self.shareCount = (self.shareCount or 0) + 1
    local id = ("%x%x"):format(floor(Now()) % 4096, self.shareCount % 4096)
    local to = chan == "WHISPER" and target or (chan == "RAID" and "your raid" or "your party")
    for i = 1, total do
        self.outbox[#self.outbox + 1] = {
            id = id, name = route.name, chan = chan, target = target,
            msg = ("R1:%s:%d:%d:%s"):format(id, i, total, text:sub((i - 1) * self.SHARE_CHUNK + 1, i * self.SHARE_CHUNK)),
            done = i == total and ("sent |cffffd100%s|r to %s."):format(route.name, to) or nil,
        }
    end
    if total > 10 then
        Print(("sending |cffffd100%s|r to %s (%d pieces, about %d seconds)..."):format(route.name, to, total,
            math.ceil(total * self.SHARE_GAP)))
    end
    Pump(self)
    return true
end

---------------------------------------------------------------------------
-- Receiving
---------------------------------------------------------------------------
GP.inbox = {}    -- { [sender:id] = { parts, got, total, last } }
GP.offers = {}   -- routes waiting for a yes or no: { { data, from } }

-- Whether you know the sender: in your party or raid, your guild, or your
-- friends (in game or Battle.net). Routes from anyone else are turned down
-- quietly, so strangers can't put a question on your screen. A name with
-- your own realm on it counts as the plain name.
function GP:KnowsSender(sender, channel)
    if channel == "PARTY" or channel == "RAID" or channel == "INSTANCE_CHAT" or channel == "GUILD" then return true end
    local name, realm = sender:match("^([^%-]+)%-(.+)$")
    local mine = GetNormalizedRealmName and GetNormalizedRealmName()
    if not name or realm == mine then name, realm = name or sender, mine end
    local plain = realm == mine and name or sender
    local function yes(fn, ...)
        if not fn then return false end
        local ok, v = pcall(fn, ...)
        if not ok or (issecretvalue and issecretvalue(v)) then return false end
        return v and true or false
    end
    if yes(UnitInParty, plain) or yes(UnitInRaid, plain) then return true end
    if IsInGuild and IsInGuild() and C_GuildInfo and (yes(C_GuildInfo.MemberExistsByName, plain)
        or yes(C_GuildInfo.MemberExistsByName, sender)) then return true end
    if C_FriendList and (yes(C_FriendList.GetFriendInfo, plain) or yes(C_FriendList.GetFriendInfo, sender)) then
        return true
    end
    -- Battle.net friends, by the characters they're on
    if not (BNGetNumFriends and C_BattleNet and C_BattleNet.GetFriendNumGameAccounts) then return false end
    return yes(function()
        for i = 1, BNGetNumFriends() do
            for k = 1, C_BattleNet.GetFriendNumGameAccounts(i) do
                local a = C_BattleNet.GetFriendGameAccountInfo(i, k)
                if a and a.characterName == name
                    and (not a.realmName or not realm or a.realmName:gsub("[%s%-']", "") == realm:gsub("[%s%-']", "")) then
                    return true
                end
            end
        end
    end)
end

-- A piece of a route from someone (CHAT_MSG_ADDON, prefix GPForever, "R1:...").
-- Returns the route's data when the last piece arrives and it reads well.
function GP:OnRoutePiece(text, sender, channel)
    local id, i, total, chunk = text:match("^R1:(%x+):(%d+):(%d+):(.*)$")
    i, total = tonumber(i), tonumber(total)
    if not (id and i and total) or total < 1 or total > self.SHARE_MAX_PIECES or i < 1 or i > total then return nil end
    local now = Now()
    for k, t in pairs(self.inbox) do
        if now - t.last > self.SHARE_STALE then self.inbox[k] = nil end
    end
    local key = sender .. ":" .. id
    local t = self.inbox[key]
    if not t or t.total ~= total then
        if not self:KnowsSender(sender, channel) then return nil end
        t = { parts = {}, got = 0, total = total }
        self.inbox[key] = t
    end
    t.last = now
    if not t.parts[i] then t.parts[i] = chunk; t.got = t.got + 1 end
    if t.got < total then return nil end
    self.inbox[key] = nil
    local data = self:ReadRouteText(table.concat(t.parts, "", 1, total))
    if not data then
        Print(("a route from %s arrived damaged. Ask them to send it again."):format(sender))
        return nil
    end
    if not self.db.shareAccept then return data end   -- turned down quietly
    self.offers[#self.offers + 1] = { data = data, from = sender }
    if self.ShowOffer then self:ShowOffer() end
    return data
end

-- The offer being asked about: yes adds the route. Then the next one, if any.
function GP:AnswerOffer(yes)
    local o = table.remove(self.offers, 1)
    if not o then return nil end
    local route
    if yes then route = self:AddSharedRoute(o.data, o.from) end
    if self.ShowOffer then self:ShowOffer() end
    return route
end
