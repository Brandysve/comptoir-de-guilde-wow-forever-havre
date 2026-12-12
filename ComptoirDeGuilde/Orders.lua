-- Le Comptoir de Guilde : commandes (brouillons, statuts, notifications)
local _, ns = ...
local L = ns.L

local Orders = {}
ns.Orders = Orders

Orders.STATUS = {
    draft     = { label = L["Brouillon"],  color = "9d9d9d", order = 0 },
    sent      = { label = L["Envoyée"],    color = "5cb8ff", order = 1 },
    accepted  = { label = L["Acceptée"],   color = "ffd100", order = 2 },
    delivered = { label = L["Livrée"],     color = "3fd35c", order = 3 },
    done      = { label = L["Terminée"],   color = "9d9d9d", order = 4, final = true },
    declined  = { label = L["Refusée"],    color = "ff5a5a", order = 4, final = true },
    cancelled = { label = L["Annulée"],    color = "9d9d9d", order = 4, final = true },
}

local AUTO_DONE = 7 * 86400
local PURGE = 30 * 86400

-- Statut tel qu'affiché (une commande livrée depuis 7 jours est considérée terminée)
function Orders.Effective(o)
    if o.s == "delivered" and o.u and ns.Now() - o.u > AUTO_DONE then return "done" end
    return o.s or "draft"
end

function Orders.IsFinal(o)
    local st = Orders.STATUS[Orders.Effective(o)]
    return st and st.final or false
end

function Orders.StatusText(o)
    local s = Orders.STATUS[Orders.Effective(o)] or Orders.STATUS.draft
    return "|cff" .. s.color .. s.label .. "|r"
end

local ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"   -- sans 0/O ni 1/I, plus lisible
function Orders.NewID()
    while true do
        local t = {}
        for i = 1, 5 do
            local n = math.random(1, #ALPHABET)
            t[i] = ALPHABET:sub(n, n)
        end
        local id = table.concat(t)
        local used = (ns.G and ns.G.orders[id])
        for _, d in ipairs(ns.MyDrafts()) do if d.id == id then used = true end end
        if not used then return id end
    end
end

function Orders.ItemLabel(o)
    local name = ns.Data.RecipeName(o.r) or (L["Recette "] .. o.r)
    if (o.q or 1) > 1 then name = name .. " x" .. o.q end
    return name
end

-- Objet du courrier : « [Comptoir] #ABCDE Robe de lin x2 » (64 caractères au plus)
function Orders.Subject(o, delivery)
    local s = ("[Comptoir] #%s %s%s"):format(o.id, delivery and L["Livraison : "] or "", Orders.ItemLabel(o))
    if #s > 64 then s = s:sub(1, 61) .. "..." end
    return s
end

function Orders.ParseSubject(subject)
    -- « [Atelier] » : courriers envoyés avant le changement de nom (versions 0.1.7 et antérieures)
    return subject and (subject:match("^%[Comptoir%] #(%w+)") or subject:match("^%[Atelier%] #(%w+)"))
end

function Orders.Body(o, part, parts)
    local lines = {
        (L["Commande passée avec l'addon Le Comptoir de Guilde (référence %s)."]):format(o.id),
        "",
        ((ns.Data.IsGather(o.r) and L["Ressource : %s"]) or L["Recette : %s"]):format(ns.Data.RecipeName(o.r) or o.r),
        (L["Quantité : %d"]):format(o.q or 1),
    }
    if (o.m or 0) > 0 then
        lines[#lines + 1] = (L["Argent joint : %d po %d pa %d pc"]):format(math.floor(o.m / 10000), math.floor(o.m / 100) % 100, o.m % 100)
    end
    if o.n and o.n ~= "" then lines[#lines + 1] = L["Note : "] .. o.n end
    if parts and parts > 1 then lines[#lines + 1] = (L["Courrier %d sur %d."]):format(part, parts) end
    lines[#lines + 1] = ""
    lines[#lines + 1] = L["Merci !"]
    return table.concat(lines, "\n")
end

---------------------------------------------------------------------------
-- Brouillons (locaux, jamais diffusés)
---------------------------------------------------------------------------
function Orders.NewDraft(rid, to, qty, money, note, reagents)
    local d = {
        id = Orders.NewID(), r = rid, t = to, f = ns.me, q = qty, m = money or 0,
        n = note or "", a = ns.PackReagents(reagents or {}), s = "draft",
        c = ns.Now(), u = ns.Now(), sentParts = 0,
    }
    table.insert(ns.MyDrafts(), d)
    ns.Changed("ORDERS_CHANGED")
    return d
end

function Orders.FindDraft(id)
    for i, d in ipairs(ns.MyDrafts()) do
        if d.id == id then return d, i end
    end
end

function Orders.DeleteDraft(id)
    local _, i = Orders.FindDraft(id)
    if i then table.remove(ns.MyDrafts(), i) end
    ns.Changed("ORDERS_CHANGED")
end

---------------------------------------------------------------------------
-- Commandes partagées
---------------------------------------------------------------------------
local FIELDS = { "id", "f", "t", "r", "q", "m", "n", "a", "s", "c", "u" }

local function Copy(src)
    local o = {}
    for _, k in ipairs(FIELDS) do o[k] = src[k] end
    return o
end

local function Broadcast(o)
    ns.Sync.SendOrder(Copy(o), 1)
end

-- Le courrier de commande est parti : la commande devient réelle
-- keepDraft : il reste des courriers à envoyer pour cette commande
function Orders.CreateFromDraft(d, keepDraft)
    local o = Copy(d)
    o.s, o.c, o.u = "sent", ns.Now(), ns.Now()
    ns.G.orders[o.id] = o
    Orders.MarkSeen(o)
    if not keepDraft then Orders.DeleteDraft(d.id) end
    Broadcast(o)
    ns.Changed("ORDERS_CHANGED")
    return o
end

local ALLOWED = {
    -- [nouveau statut] = { qui, statuts de départ autorisés }
    accepted  = { "t", { sent = true } },
    declined  = { "t", { sent = true, accepted = true } },
    delivered = { "t", { sent = true, accepted = true } },
    cancelled = { "f", { sent = true } },
    done      = { "f", { delivered = true } },
}

function Orders.Can(o, status)
    local rule = ALLOWED[status]
    if not rule then return false end
    if o[rule[1]] ~= ns.me then return false end
    return rule[2][o.s] or false
end

function Orders.SetStatus(o, status)
    if not Orders.Can(o, status) then return false end
    o.s = status
    o.u = math.max(ns.Now(), (o.u or 0) + 1)
    Orders.MarkSeen(o)   -- un changement qu'on fait soi-même n'est pas une nouveauté
    Broadcast(o)
    ns.Changed("ORDERS_CHANGED")
    return true
end

local function Notify(o, old)
    local who, item = nil, Orders.ItemLabel(o)
    if o.t == ns.me and not old and o.s == "sent" then
        ns.Notify((L["Nouvelle commande de %s : %s. Voir l'onglet À fabriquer."]):format(ns.ColoredName(o.f), item))
        PlaySound(SOUNDKIT and SOUNDKIT.TELL_MESSAGE or 3081)
        return
    end
    if o.f == ns.me and old and old.s ~= o.s then
        who = ns.ColoredName(o.t)
        if o.s == "accepted" then ns.Notify((L["%s a accepté votre commande : %s."]):format(who, item))
        elseif o.s == "declined" then ns.Notify((L["%s a refusé votre commande : %s. Vos composants vous seront renvoyés."]):format(who, item))
        elseif o.s == "delivered" then ns.Notify((L["%s a livré votre commande : %s. Passez à la boîte aux lettres."]):format(who, item)) end
    elseif o.t == ns.me and old and old.s ~= o.s and o.s == "cancelled" then
        ns.Notify((L["%s a annulé sa commande : %s. Pensez à lui renvoyer le courrier."]):format(ns.ColoredName(o.f), item))
    end
end

-- Réception d'une commande diffusée par un autre membre
function Orders.Merge(d, sender)
    if type(d.f) ~= "string" or type(d.t) ~= "string" or type(d.r) ~= "number" then return end
    if not Orders.STATUS[d.s] or d.s == "draft" then return end
    d.f, d.t = ns.Data.Canon(d.f), ns.Data.Canon(d.t)
    local old = ns.G.orders[d.id]
    if old and (old.u or 0) >= d.u then return end
    local o = Copy(d)
    o.q = tonumber(o.q) or 1
    o.m = tonumber(o.m) or 0
    if old then o.mailIn = old.mailIn end
    ns.G.orders[d.id] = o
    Notify(o, old)
    ns.Changed("ORDERS_CHANGED")
end

function Orders.Mine(role)   -- role : "f" (passées) ou "t" (à fabriquer)
    local out = {}
    if not ns.G then return out end
    for _, o in pairs(ns.G.orders) do
        if o[role] == ns.me then out[#out + 1] = o end
    end
    if role == "f" then
        for _, d in ipairs(ns.MyDrafts()) do
            if not ns.G.orders[d.id] then out[#out + 1] = d end
        end
    end
    table.sort(out, function(a, b)
        local fa, fb = Orders.IsFinal(a), Orders.IsFinal(b)
        if fa ~= fb then return fb end
        return (a.u or 0) > (b.u or 0)
    end)
    return out
end

function Orders.IncomingActive()
    local n = 0
    if not ns.G then return 0 end
    for _, o in pairs(ns.G.orders) do
        if o.t == ns.me and (o.s == "sent" or o.s == "accepted") then n = n + 1 end
    end
    return n
end

---------------------------------------------------------------------------
-- Nouveautés : commandes qui ont changé depuis la dernière consultation
---------------------------------------------------------------------------
local function Seen()
    ns.db.seen[ns.me] = ns.db.seen[ns.me] or {}
    return ns.db.seen[ns.me]
end

-- Artisan : nouvelle commande ou annulation. Client : acceptée, refusée ou livrée.
function Orders.IsUnseen(o)
    if not o or o.s == "draft" or not o.u then return false end
    if (Seen()[o.id] or 0) >= o.u then return false end
    if o.t == ns.me then return o.s == "sent" or o.s == "cancelled" end
    if o.f == ns.me then return o.s == "accepted" or o.s == "declined" or o.s == "delivered" end
    return false
end

function Orders.MarkSeen(o)
    if not o or not o.u or o.s == "draft" then return end
    local t = Seen()
    if (t[o.id] or 0) < o.u then
        t[o.id] = o.u
        ns.Changed("SEEN_CHANGED")
    end
end

-- role : "t" (à fabriquer), "f" (mes commandes) ou nil (toutes)
function Orders.UnseenCount(role)
    local n = 0
    if not ns.G then return 0 end
    for _, o in pairs(ns.G.orders) do
        if (not role or o[role] == ns.me) and Orders.IsUnseen(o) then n = n + 1 end
    end
    return n
end

function Orders.Get(id)
    return (ns.G and ns.G.orders[id]) or (Orders.FindDraft(id))
end

ns.Listen("GUILD_READY", function()
    local now = ns.Now()
    local purge = {}
    for id, o in pairs(ns.G.orders) do
        if Orders.IsFinal(o) and now - (o.u or 0) > PURGE then purge[#purge + 1] = id end
    end
    for _, id in ipairs(purge) do ns.G.orders[id] = nil end
    -- Première utilisation de l'alerte : les commandes déjà connues ne sont pas des nouveautés
    if not ns.db.seen[ns.me] then
        local t = Seen()
        for id, o in pairs(ns.G.orders) do t[id] = o.u end
    end
    local seen, gone = Seen(), {}
    for id in pairs(seen) do if not ns.G.orders[id] then gone[#gone + 1] = id end end
    for _, id in ipairs(gone) do seen[id] = nil end
    ns.Changed("ORDERS_CHANGED")
end)
