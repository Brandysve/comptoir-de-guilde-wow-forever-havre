-- Le Comptoir de Guilde : messages d'addon (file d'envoi limitée, réception) et synchronisation
local _, ns = ...
local L = ns.L

local Comm = {}
ns.Comm = Comm
local Sync = {}
ns.Sync = Sync

local PREFIX = "AtelierG"   -- ancien nom gardé : changer le préfixe couperait la synchro entre versions
local Ser = ns.Ser

---------------------------------------------------------------------------
-- File d'envoi : deux priorités, débit limité (seau de jetons), pause en combat
---------------------------------------------------------------------------
local queues = { {}, {} }       -- [1] urgent (commandes), [2] synchronisation de fond
local tokens, MAXTOKENS, REGEN = 6, 6, 1.0   -- 1 message par seconde en régime établi
local lastPump = 0

local function Lockdown()
    if InCombatLockdown() then return true end
    if C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() then return true end
    return false
end

local function SendOK(r)
    if r == nil or r == true or r == 0 then return true end
    if Enum and Enum.SendAddonMessageResult and r == Enum.SendAddonMessageResult.Success then return true end
    return false
end

local function Pump()
    local now = GetTime()
    tokens = math.min(MAXTOKENS, tokens + (now - lastPump) * REGEN)
    lastPump = now
    if Lockdown() then return end
    while tokens >= 1 do
        local q = (#queues[1] > 0) and queues[1] or ((#queues[2] > 0) and queues[2] or nil)
        if not q then return end
        local m = q[1]
        local r = C_ChatInfo.SendAddonMessage(PREFIX, m.text, m.channel, m.target)
        if SendOK(r) then
            table.remove(q, 1)
            tokens = tokens - 1
        else
            m.tries = (m.tries or 0) + 1
            if m.tries > 8 then table.remove(q, 1) end
            tokens = 0   -- le jeu nous freine : on attend la prochaine recharge
            return
        end
    end
end

C_Timer.NewTicker(0.2, Pump)

-- type : une lettre ; payload : table ; channel : "GUILD" ou "WHISPER"
function Comm.Send(msgType, payload, prio, channel, target)
    if not IsInGuild() then return end
    local data = msgType .. ns.PROTOCOL .. Ser.Encode(payload)
    local q = queues[prio or 2]
    for _, chunk in ipairs(Ser.Split(data)) do
        q[#q + 1] = { text = chunk, channel = channel or "GUILD", target = target }
    end
end

function Comm.Pending()
    return #queues[1] + #queues[2]
end

---------------------------------------------------------------------------
-- Réception
---------------------------------------------------------------------------
local assemble = Ser.NewAssembler()
local handlers = {}
local warnedVersion = false

function Comm.Handle(msgType, fn) handlers[msgType] = fn end

local held = {}   -- messages reçus en combat, traités à la sortie du combat

local function Process(full, sender, channel)
    local msgType, proto, body = full:sub(1, 1), full:sub(2, 2), full:sub(3)
    if proto ~= ns.PROTOCOL then
        if not warnedVersion and tonumber(proto) and tonumber(proto) > tonumber(ns.PROTOCOL) then
            warnedVersion = true
            ns.newerVersion = true
            ns.Info(L["Un membre utilise une version plus récente de l'addon."])
        end
        return
    end
    local payload = Ser.Decode(body)
    if type(payload) ~= "table" then return end
    local fn = handlers[msgType]
    if fn then fn(payload, sender, channel) end
end

ns.On("CHAT_MSG_ADDON", function(prefix, text, channel, sender)
    if prefix ~= PREFIX then return end
    if not ns.G then return end
    sender = ns.Data.Canon(sender)
    if sender == ns.me then return end
    if channel ~= "GUILD" and channel ~= "WHISPER" then return end
    local full = assemble(sender .. channel, text)
    if not full then return end
    if Lockdown() then
        if #held < 500 then held[#held + 1] = { full, sender, channel } end
        return
    end
    Process(full, sender, channel)
end)

ns.On("PLAYER_REGEN_ENABLED", function()
    local list = held
    held = {}
    for _, m in ipairs(list) do Process(m[1], m[2], m[3]) end
end)

C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)

---------------------------------------------------------------------------
-- Synchronisation « bavarde » : chacun garde une copie de la guilde et la
-- repartage. Un envoi prévu est annulé si quelqu'un d'autre l'a déjà fait.
---------------------------------------------------------------------------
local scheduled = {}   -- [clé] = { ver = n, cancelled = bool }

local function Schedule(key, ver, delay, fn)
    local s = scheduled[key]
    if s and s.ver >= ver then return end
    s = { ver = ver }
    scheduled[key] = s
    C_Timer.After(delay, function()
        if scheduled[key] ~= s then return end
        scheduled[key] = nil
        if not s.cancelled then fn() end
    end)
end

-- À appeler quand on voit passer une donnée : annule nos envois devenus inutiles
function Sync.Seen(key, ver)
    local s = scheduled[key]
    if s and ver >= s.ver then s.cancelled = true end
end

local function Jitter(a, b) return a + math.random() * (b - a) end

-- Envoi différé annulable, pour les autres modules (Comptoir des recettes)
Sync.Later = Schedule

-- Profils -----------------------------------------------------------------
function Sync.SendProfile(name, prio)
    local p = ns.G and ns.G.profiles[name]
    if not p then return end
    ns.Data.StripUnshared(p.p)
    Comm.Send("P", { n = name, v = p.v, c = p.c, p = p.p }, prio or 2)
end

Comm.Handle("P", function(d, sender)
    if type(d.n) ~= "string" or type(d.v) ~= "number" or type(d.p) ~= "table" then return end
    d.n = ns.Data.Canon(d.n)
    Sync.Seen("P:" .. d.n, d.v)
    if d.n == ns.me then return end
    local cur = ns.G.profiles[d.n]
    if cur and cur.v >= d.v then return end
    ns.Data.StripUnshared(d.p)   -- Poisons envoyés par une version plus ancienne : ignorés
    ns.G.profiles[d.n] = { v = d.v, c = d.c, p = d.p, seen = ns.Now() }
    ns.Data.Invalidate()
    ns.Changed("DATA_CHANGED")
end)

-- Commandes ---------------------------------------------------------------
function Sync.SendOrder(o, prio)
    Comm.Send("O", o, prio or 1)
end

Comm.Handle("O", function(d, sender)
    if type(d.id) ~= "string" or type(d.u) ~= "number" then return end
    Sync.Seen("O:" .. d.id, d.u)
    ns.Orders.Merge(d, sender)
end)

-- Recettes : demande des détails qu'on ne sait pas résoudre localement --------
local wanted = {}
function Sync.WantRecipe(rid)
    if wanted[rid] then return end
    wanted[rid] = true
    ns.Debounce("wantRecipes", 6, function()
        local list = {}
        for id in pairs(wanted) do
            if not ns.db.recipes[id] then list[#list + 1] = id end
            if #list >= 60 then break end
        end
        wipe(wanted)
        if #list > 0 then Comm.Send("Q", { r = ns.PackIDs(list) }, 2) end
    end)
end

Comm.Handle("Q", function(d)
    local have = {}
    for _, rid in ipairs(ns.UnpackIDs(d.r)) do
        if ns.db.recipes[rid] then have[#have + 1] = rid end
    end
    if #have == 0 then return end
    for i = 1, #have, 15 do
        local batch = {}
        for j = i, math.min(i + 14, #have) do batch[#batch + 1] = have[j] end
        local key = "R:" .. batch[1]
        Schedule(key, 1, Jitter(1, 6), function()
            local out = {}
            for _, rid in ipairs(batch) do
                local r = ns.db.recipes[rid]
                if r then out[#out + 1] = { i = rid, o = r.o, q = r.q, n = r.n, g = r.g, k = r.k } end
            end
            Comm.Send("R", { r = out }, 2)
        end)
    end
end)

Comm.Handle("R", function(d)
    if type(d.r) ~= "table" then return end
    local added = false
    for _, r in pairs(d.r) do
        if type(r) == "table" and type(r.i) == "number" then
            Sync.Seen("R:" .. r.i, 1)
            if not ns.db.recipes[r.i] then
                ns.db.recipes[r.i] = { o = r.o, q = r.q, n = r.n, g = r.g, k = r.k }
                added = true
            end
        end
    end
    if added then
        ns.Data.Invalidate()
        ns.Changed("DATA_CHANGED")
    end
end)

-- Bonjour : on annonce l'état de notre copie, les autres complètent ---------
local function ProfileDigest()
    local parts = {}
    for name, p in pairs(ns.G.profiles) do
        parts[#parts + 1] = name .. "=" .. ns.ToB36(p.v)
    end
    return table.concat(parts, ",")
end

local function OrderDigest(forName)
    local parts = {}
    for id, o in pairs(ns.G.orders) do
        if o.f == forName or o.t == forName then
            parts[#parts + 1] = id .. "=" .. ns.ToB36(o.u)
        end
    end
    return table.concat(parts, ",")
end

local function ParseDigest(s)
    local out = {}
    if type(s) ~= "string" then return out end
    for k, v in s:gmatch("([^,=]+)=(%w+)") do out[k] = tonumber(v, 36) end
    return out
end

function Sync.Hello(force)
    if not ns.G then return end
    Comm.Send("H", { me = ns.me, d = ProfileDigest(), o = OrderDigest(ns.me), vr = ns.VERSION,
        tb = ns.Book and ns.Book.Digest() or nil }, 2)
    if ns.G.profiles[ns.me] then
        C_Timer.After(force and 1 or 4, function() Sync.SendProfile(ns.me, 2) end)
    end
    ns.G.lastSync = ns.Now()
end

Comm.Handle("H", function(d, sender)
    if type(d.me) == "string" then sender = ns.Data.Canon(d.me) end
    local theirs = ParseDigest(d.d)
    -- Profils qu'ils n'ont pas ou plus anciens
    for name, p in pairs(ns.G.profiles) do
        if name ~= sender and (not theirs[name] or theirs[name] < p.v) then
            local delay = (name == ns.me) and Jitter(0.5, 2) or Jitter(3, 12)
            Schedule("P:" .. name, p.v, delay, function() Sync.SendProfile(name, 2) end)
        end
    end
    -- Listes des maîtres (Comptoir des recettes) qu'ils n'ont pas encore
    if ns.Book then ns.Book.OnHello(d.tb) end
    -- Commandes qui les concernent
    local theirOrders = ParseDigest(d.o)
    for id, o in pairs(ns.G.orders) do
        if (o.f == sender or o.t == sender) and (not theirOrders[id] or theirOrders[id] < o.u) then
            local mine = (o.f == ns.me or o.t == ns.me)
            Schedule("O:" .. id, o.u, mine and Jitter(0.5, 2) or Jitter(3, 10), function()
                local cur = ns.G.orders[id]
                if cur then Sync.SendOrder(cur, 2) end
            end)
        end
    end
end)

-- On attend de connaître notre nom complet (liste de guilde) avant de nous annoncer
ns.Listen("GUILD_READY", function()
    local tries = 0
    local function go()
        tries = tries + 1
        if ns.meResolved or tries >= 10 then Sync.Hello(false) else C_Timer.After(3, go) end
    end
    C_Timer.After(5, go)
end)
