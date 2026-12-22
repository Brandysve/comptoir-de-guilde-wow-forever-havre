-- Le Comptoir de Guilde : Comptoir des recettes (logique)
-- Pour chacun de NOS métiers : ce qu'il reste à apprendre et comment l'obtenir.
--   « Auprès du maître » : recettes enseignées par les maîtres. Dès l'installation, une liste de référence
--       (maîtres classiques, RecipeData.lua). WoW Forever a changé certains maîtres : la liste lue chez un
--       vrai maître (fenêtre du maître, partagée avec la guilde) remplace la référence.
--   « Recettes » : objets de recette (patrons, plans, formules…) et leurs sources : marchands, butin,
--       quêtes, coffres (RecipeData.lua), plus les recettes que le jeu signale dans la fenêtre de métier.
--   « Trouver un maître » : où trouver un maître de ce métier, et jusqu'à quel rang il enseigne.
-- Statuts : disponible maintenant (compétence suffisante), bientôt (au plus 5 points à gagner), pas encore.
local _, ns = ...
local L = ns.L

local Book = {}
ns.Book = Book

Book.SOON = 5   -- « bientôt disponible » : compétence requise au plus 5 points au-dessus de la nôtre

-- Rangs de maître : plafond de compétence enseigné et compétence minimale pour l'apprendre
Book.RANKS = {
    { cap = 75, from = 1, name = "Apprenti" },
    { cap = 150, from = 50, name = "Compagnon" },
    { cap = 225, from = 125, name = "Expert" },
    { cap = 300, from = 200, name = "Artisan" },
}

-- Métiers sans recettes à apprendre (récolte) : seul l'onglet « Trouver un maître » les concerne
Book.GATHER_ONLY = { [182] = true, [393] = true }

local function DB()
    local db = ns.db
    db.book = db.book or {}
    local b = db.book
    b.trainer = b.trainer or {}   -- [métier] = { [sort] = { s = compétence, c = coût, n = nom, i = icône, u = date } }
    b.npc = b.npc or {}           -- maîtres vus en jeu : [pnj] = { k, n, m, x, y, f, r, u }
    b.game = b.game or {}         -- recettes signalées par la fenêtre de métier : [métier] = { [recette] = { n, i, t, s } }
    b.ui = b.ui or {}
    return b
end
Book.DB = DB

local function Char()
    local c = ns.MyChar()
    c.known = c.known or {}       -- [métier] = { [recette] = true } : recettes apprises par ce personnage
    return c
end

---------------------------------------------------------------------------
-- Nos métiers et notre compétence
---------------------------------------------------------------------------
function Book.MyProfessions()
    local out = {}
    for k, info in pairs(ns.Scanner and ns.Scanner.MyProfessions() or {}) do
        if k ~= ns.Data.LOCK then
            out[#out + 1] = { key = k, name = info.name or ns.Data.ProfName(k), icon = info.icon or ns.Data.ProfIcon(k),
                skill = info.skill or 0, max = info.max or 0 }
        end
    end
    table.sort(out, function(a, b)
        local oa = ns.Data.PROF[a.key] and ns.Data.PROF[a.key].order or 99
        local ob = ns.Data.PROF[b.key] and ns.Data.PROF[b.key].order or 99
        if oa ~= ob then return oa < ob end
        return a.name < b.name
    end)
    return out
end

function Book.Skill(k)
    local info = ns.Scanner and ns.Scanner.MyProfessions()[k]
    if info then return info.skill or 0, info.max or 0 end
    return 0, 0
end

-- Statut d'une recette d'après la compétence requise
--   "now" : disponible maintenant, "soon" : bientôt (≤ 5 points), "later" : pas encore, "unknown" : compétence inconnue
function Book.Status(req, skill)
    if not req then return "unknown" end
    if req <= skill then return "now" end
    if req <= skill + Book.SOON then return "soon" end
    return "later"
end

---------------------------------------------------------------------------
-- Noms dans la langue du client
---------------------------------------------------------------------------
-- Nom d'un PNJ : le jeu le donne parfois (infobulle d'un lien d'unité), sinon le nom anglais de la base
local npcNames, npcTries = {}, {}
function Book.NpcName(id)
    if npcNames[id] then return npcNames[id] end
    npcTries[id] = (npcTries[id] or 0) + 1
    local captured = DB().npc[id]
    local name = captured and captured.n
    if not name and C_TooltipInfo and C_TooltipInfo.GetHyperlink then
        local ok, data = pcall(C_TooltipInfo.GetHyperlink, ("unit:Creature-0-0-0-0-%d-0000000000"):format(id))
        local line = ok and type(data) == "table" and data.lines and data.lines[1]
        local text = line and line.leftText
        if type(text) == "string" and text ~= "" and not text:find("^%s*$") then name = text end
    end
    local row = ns.RecipeDB.npc[id]
    local base = (row and row[1]) or (ns.ForeverDB and ns.ForeverDB.npc[id])
    -- le jeu ne connaît pas encore ce PNJ : nom anglais de la base, on réessaiera un peu plus tard
    if name or npcTries[id] >= 3 then
        name = name or base or ("#" .. id)
        npcNames[id] = name
        return name
    end
    return base or ("#" .. id)
end

function Book.QuestName(id)
    local name
    if C_QuestLog and C_QuestLog.GetTitleForQuestID then
        local ok, t = pcall(C_QuestLog.GetTitleForQuestID, id)
        if ok and type(t) == "string" and t ~= "" then name = t end
        if not name and C_QuestLog.RequestLoadQuestByID then pcall(C_QuestLog.RequestLoadQuestByID, id) end
    end
    local row = ns.RecipeDB.quest[id]
    return name or (row and row[1]) or ("#" .. id)
end

function Book.FactionName(id)
    if C_Reputation and C_Reputation.GetFactionDataByID then
        local ok, info = pcall(C_Reputation.GetFactionDataByID, id)
        if ok and type(info) == "table" and info.name then return info.name end
    end
    if GetFactionInfoByID then
        local ok, name = pcall(GetFactionInfoByID, id)
        if ok and name then return name end
    end
    return "#" .. id
end

function Book.StandingName(rank)
    return _G["FACTION_STANDING_LABEL" .. ((rank or 0) + 1)] or tostring(rank)
end

-- « Patron : Bottes en cuir fin » → « Bottes en cuir fin » (fonctionne dans toutes les langues)
function Book.CraftName(itemName)
    if not itemName then return nil end
    return itemName:match("^[^:：]+[:：]%s*(.+)$") or itemName
end

-- Noms des rangs (« Artisan » est déjà traduit autrement ailleurs : table propre aux rangs)
local RANK_EN = { "Apprentice", "Journeyman", "Expert", "Artisan" }
function Book.RankName(r)
    local rank = Book.RANKS[r]
    if not rank then return "?" end
    if ns.LOCALE ~= "frFR" then return RANK_EN[r] end
    return rank.name
end

---------------------------------------------------------------------------
-- Lieux : la base donne des positions « monde » ; le jeu les convertit en zone et coordonnées
---------------------------------------------------------------------------
local CONTINENT = { [0] = 1415, [1] = 1414 }   -- carte du monde : Royaumes de l'Est, Kalimdor
local placeCache = {}

local function MapPos(map, wx, wy, uiMap)
    if not (C_Map and C_Map.GetMapPosFromWorldPos and CreateVector2D) then return nil end
    local ok, id, pos = pcall(C_Map.GetMapPosFromWorldPos, map, CreateVector2D(wx, wy), uiMap)
    if ok and pos and pos.GetXY then
        local x, y = pos:GetXY()
        if x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1 then return id or uiMap, x, y end
    end
    return nil
end

-- Renvoie { map = carte d'interface ou nil, x, y (0-1), zone = nom } ; nil si inconnu
function Book.Place(map, wx, wy)
    local key = map .. ":" .. wx .. ":" .. wy
    if placeCache[key] ~= nil then return placeCache[key] or nil end
    local place = false
    local cont = CONTINENT[map]
    if cont then
        -- position sur le continent, puis la zone qui s'y trouve, puis les coordonnées dans la zone
        local _, cx, cy = MapPos(map, wx, wy, cont)
        if not cx then _, cx, cy = MapPos(map, wy, wx, cont) if cx then wx, wy = wy, wx end end
        if cx and C_Map.GetMapInfoAtPosition then
            local ok, info = pcall(C_Map.GetMapInfoAtPosition, cont, cx, cy)
            if ok and type(info) == "table" and info.mapID then
                local zone = info.mapID
                local _, zx, zy = MapPos(map, wx, wy, zone)
                if zx then place = { map = zone, x = zx, y = zy, zone = info.name } end
            end
        end
        if not place and cx then
            local info = C_Map.GetMapInfo and C_Map.GetMapInfo(cont)
            place = { zone = info and info.name or "?" }
        end
    else
        -- donjon ou raid : le jeu sait nommer l'instance
        local name = GetRealZoneText and GetRealZoneText(map)
        if name and name ~= "" then place = { zone = name, instance = true } end
    end
    placeCache[key] = place
    return place or nil
end

-- Lieu d'un PNJ : position relevée en jeu (maîtres visités), sinon celle de la base
function Book.NpcPlace(id)
    local cap = DB().npc[id]
    if cap and cap.m and cap.x then
        local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(cap.m)
        return { map = cap.m, x = cap.x, y = cap.y, zone = info and info.name or "?" }
    end
    local row = ns.RecipeDB.npc[id]
    if not row then return nil end
    return Book.Place(row[3], row[4], row[5])
end

function Book.PlaceText(place)
    if not place then return L["lieu inconnu"] end
    if place.x then return ("%s (%.0f, %.0f)"):format(place.zone, place.x * 100, place.y * 100) end
    return place.zone
end

-- Repère sur la carte (et flèche de suivi du jeu)
function Book.Waypoint(place, label)
    if not place or not place.map or not place.x then
        ns.Print(L["Pas de position précise pour ce lieu."])
        return false
    end
    if TomTom and TomTom.AddWaypoint then
        pcall(TomTom.AddWaypoint, TomTom, place.map, place.x, place.y, { title = label, persistent = false })
    end
    local ok = false
    if C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates then
        local can = not C_Map.CanSetUserWaypointOnMap or C_Map.CanSetUserWaypointOnMap(place.map)
        if can then
            ok = pcall(C_Map.SetUserWaypoint, UiMapPoint.CreateFromCoordinates(place.map, place.x, place.y))
            if ok and C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
                pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true)
            end
        end
    end
    ns.Print((L["Repère placé : %s, %s."]):format(label or "?", Book.PlaceText(place)))
    return ok
end

-- Faction du joueur, pour ne montrer que les PNJ qui lui parlent (et les neutres)
function Book.MyFactionLetter()
    local f = UnitFactionGroup and UnitFactionGroup("player")
    return f == "Alliance" and "A" or f == "Horde" and "H" or nil
end

local function FactionOK(f)
    if not f or f == "" then return true end
    local mine = Book.MyFactionLetter()
    return not mine or f == mine
end
Book.FactionOK = FactionOK

---------------------------------------------------------------------------
-- Recettes déjà apprises
---------------------------------------------------------------------------
local knownNames = {}   -- [métier] = { [nom replié] = true }, reconstruit à la demande
local tipKnown = {}     -- [objet] = true / false : « Déjà connu » lu dans l'infobulle de l'objet de recette

function Book.ForgetKnown()
    wipe(knownNames)
    wipe(tipKnown)
end

local function KnownSet(k)
    return Char().known[k] or {}
end

local function Names(k)
    if knownNames[k] then return knownNames[k] end
    local set = {}
    local function add(rid)
        local n = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(rid)
        if n then set[ns.Fold(n)] = true end
        local r = ns.db.recipes[rid]
        local item = r and r.o and r.o > 0 and ns.Data.ItemName(r.o)
        if item then set[ns.Fold(item)] = true end
    end
    for rid in pairs(KnownSet(k)) do add(rid) end
    local prof = ns.G and ns.me and ns.G.profiles[ns.me]
    local p = prof and prof.p and prof.p[k]
    if p and p.r then for _, rid in ipairs(ns.UnpackIDs(p.r)) do add(rid) end end
    knownNames[k] = set
    return set
end

function Book.IsSpellKnown(k, spellID, name)
    if spellID then
        if KnownSet(k)[spellID] then return true end
        if IsPlayerSpell then
            local ok, known = pcall(IsPlayerSpell, spellID)
            if ok and known == true then return true end
        end
    end
    if name and Names(k)[ns.Fold(name)] then return true end
    return false
end

local KNOWN_TEXT = ITEM_SPELL_KNOWN or "Déjà connu"
local function TooltipSaysKnown(itemID)
    if tipKnown[itemID] ~= nil then return tipKnown[itemID] end
    local known = false
    if C_TooltipInfo and C_TooltipInfo.GetItemByID then
        local ok, data = pcall(C_TooltipInfo.GetItemByID, itemID)
        if ok and type(data) == "table" and data.lines then
            for _, line in ipairs(data.lines) do
                if line.leftText == KNOWN_TEXT then known = true break end
            end
        end
    end
    tipKnown[itemID] = known
    return known
end

function Book.IsItemKnown(k, itemID)
    local name = ns.Data.ItemName(itemID)
    if name and Names(k)[ns.Fold(Book.CraftName(name))] then return true end
    return TooltipSaysKnown(itemID)
end

---------------------------------------------------------------------------
-- Construction des listes
---------------------------------------------------------------------------
local function Matches(q, ...)
    if q == "" then return true end
    for i = 1, select("#", ...) do
        local s = select(i, ...)
        if s and ns.Fold(s):find(q, 1, true) then return true end
    end
    return false
end

local function Strip(text)
    if not text then return nil end
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("|n", "\n")
    text = text:gsub("\r", ""):gsub("%s*\n%s*", " · ")
    return ns.Trim(text)
end
Book.Strip = Strip

-- Icône d'une recette : celle de l'objet fabriqué (le jeu donne la même icône bleue de métier pour tous
-- les sorts de fabrication), sinon l'icône lue chez le maître, sinon celle du sort (enchantements).
function Book.RecipeIcon(sid, fallback)
    local item = ns.ForeverDB and ns.ForeverDB.craft[sid]
    if not item then
        local r = ns.db and ns.db.recipes and ns.db.recipes[sid]
        item = r and r.o and r.o > 0 and r.o or nil
    end
    local icon = item and C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(item)
    return icon or fallback or (C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(sid))
end

-- Recettes des maîtres pour un métier : lues chez les maîtres et dans la fenêtre de métier
function Book.TrainerEntries(k)
    local out = {}
    local seen = {}
    local top = 0
    for sid, e in pairs(DB().trainer[k] or {}) do
        local name = (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(sid)) or e.n
        out[#out + 1] = { kind = "trainer", id = sid, name = name or ("#" .. sid), icon = Book.RecipeIcon(sid, e.i),
            req = e.s, cost = e.c, k = k }
        seen[sid] = true
        if e.s and e.s > top then top = e.s end
    end
    -- Liste de référence, affichée dès l'installation : celle de WoW Forever (ForeverData.lua), sinon celle
    -- des maîtres classiques. Un maître montre toutes ses recettes jusqu'à son rang : au-dessous de la plus
    -- haute compétence lue chez un vrai maître, seule la liste lue compte ; au-dessus, la référence comble.
    local ref, stride = ns.ForeverDB and ns.ForeverDB.teach[k], 4
    if not ref then ref, stride = ns.RecipeDB.teach and ns.RecipeDB.teach[k], 3 end
    if ref then
        for i = 1, #ref, stride do
            local sid, req, cost, flags = ref[i], ref[i + 1], ref[i + 2], stride == 4 and ref[i + 3] or 3
            local name
            if C_Spell and C_Spell.GetSpellName then name = C_Spell.GetSpellName(sid) else name = "#" .. sid end
            -- (un sort absent du client de Forever n'a pas de nom : on ne l'affiche pas)
            if name and not seen[sid] and req > top then
                out[#out + 1] = { kind = "trainer", id = sid, name = name,
                    icon = Book.RecipeIcon(sid), req = req, cost = cost > 0 and cost or nil, k = k,
                    ref = true, refSkill = flags % 2 == 1, costApprox = flags >= 2 }
                seen[sid] = true
            end
        end
    end
    for rid, g in pairs(DB().game[k] or {}) do
        if g.tr and not seen[rid] then
            out[#out + 1] = { kind = "trainer", id = rid, name = (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(rid)) or g.n or ("#" .. rid),
                icon = Book.RecipeIcon(rid, g.i), req = g.s, source = g.t, k = k }
        end
    end
    return out
end

-- Recettes à trouver (objets de recette de la base, et recettes signalées par le jeu)
function Book.RecipeEntries(k)
    local out = {}
    local names = {}
    local F = ns.ForeverDB and ns.ForeverDB.item or {}
    for itemID, r in pairs(ns.RecipeDB.recipe) do
        if r[1] == k then
            local iname = ns.Data.ItemName(itemID)
            local craft = Book.CraftName(iname)
            local f = F[itemID]
            -- compétence et marchands de Forever quand on les connaît, sources classiques pour le reste
            out[#out + 1] = { kind = "item", id = itemID, item = itemID, name = craft, itemName = iname,
                req = (f and f[2] > 0) and f[2] or r[2], k = k, row = r, fv = f and f.v, spell = f and f[3] }
            if craft then names[ns.Fold(craft)] = true end
        end
    end
    -- objets de recette propres à Forever (nouvelles recettes) : marchands relevés sur Forever, sinon source inconnue
    for itemID, f in pairs(F) do
        if f[1] == k and not ns.RecipeDB.recipe[itemID] then
            local iname = ns.Data.ItemName(itemID)
            local craft = Book.CraftName(iname) or (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(f[3]))
            out[#out + 1] = { kind = "item", id = itemID, item = itemID, name = craft, itemName = iname,
                req = f[2] > 0 and f[2] or nil, k = k, row = { k, f[2], 0, 0, 0 }, fv = f.v, spell = f[3] }
            if craft then names[ns.Fold(craft)] = true end
        end
    end
    for rid, g in pairs(DB().game[k] or {}) do
        local name = (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(rid)) or g.n
        if not g.tr and not (name and names[ns.Fold(name)]) then
            out[#out + 1] = { kind = "game", id = rid, name = name or ("#" .. rid), icon = Book.RecipeIcon(rid, g.i), req = g.s, source = g.t, k = k }
        end
    end
    return out
end

-- Maîtres d'un métier : base + maîtres vus en jeu (ex. maîtres « juniors » de Forever)
function Book.TrainerNpcs(k)
    local out, seen = {}, {}
    for id, cap in pairs(DB().npc) do
        if cap.k == k and FactionOK(cap.f) then
            local rank = 1
            for i, r in ipairs(Book.RANKS) do if (cap.r or 0) >= r.from then rank = i end end
            out[#out + 1] = { kind = "npc", id = id, rank = cap.rank or rank, k = k, captured = true }
            seen[id] = true
        end
    end
    local list = ns.RecipeDB.trainer[k]
    if list then
        for i = 1, #list, 2 do
            local id, rank = list[i], list[i + 1]
            local row = ns.RecipeDB.npc[id]
            if not seen[id] and row and FactionOK(row[2]) then
                out[#out + 1] = { kind = "npc", id = id, rank = rank, k = k }
            end
        end
    end
    return out
end

-- Résumé d'une recette d'objet : « Marchand », « Butin », « Quête »… (le détail est dans la fiche)
function Book.SourceSummary(e)
    if e.kind == "trainer" then
        local parts = {}
        if e.cost and e.cost > 0 then parts[#parts + 1] = ns.Money(e.cost) end
        parts[#parts + 1] = e.refSkill and L["Maître (à confirmer)"] or L["Maître"]
        return table.concat(parts, " · ")
    end
    if e.kind == "game" then return e.source or L["Source donnée par le jeu"] end
    local r = e.row
    local parts = {}
    if e.fv then
        parts[#parts + 1] = (L["Vendu par %s"]):format(Book.NpcName(e.fv[1])) .. (#e.fv > 2 and (" +" .. (#e.fv / 2 - 1)) or "")
    elseif r.v then
        local id = r.v[1]
        parts[#parts + 1] = (L["Vendu par %s"]):format(Book.NpcName(id)) .. (#r.v > 2 and (" +" .. (#r.v / 2 - 1)) or "")
    end
    if r.d then parts[#parts + 1] = (L["Butin : %s"]):format(Book.NpcName(r.d[1])) .. (#r.d > 2 and (" +" .. (#r.d / 2 - 1)) or "") end
    if r.w then parts[#parts + 1] = (L["Butin aléatoire (niv. %d-%d)"]):format(r.w[1], r.w[2]) end
    if r.q then parts[#parts + 1] = (L["Quête : %s"]):format(Book.QuestName(r.q[1])) end
    if r.o and not r.v and not r.d and not r.q then parts[#parts + 1] = L["Coffres"] end
    if r.c and not r.v and not r.d and not r.q and not r.w then parts[#parts + 1] = L["Contenu d'un objet"] end
    if #parts == 0 then parts[1] = L["Source pas encore connue"] end
    return table.concat(parts, " · ")
end

local ORDER = { now = 1, soon = 2, later = 3, unknown = 4, known = 5 }
Book.GROUPS = {
    { key = "now", label = "Disponible maintenant", color = { 0.25, 0.83, 0.36 } },
    { key = "soon", label = "Bientôt disponible", color = { 1, 0.75, 0.2 } },
    { key = "later", label = "Pas encore disponible", color = { 0.95, 0.4, 0.35 } },
    { key = "unknown", label = "Compétence requise inconnue", color = { 0.7, 0.7, 0.7 } },
    { key = "known", label = "Déjà apprises", color = { 0.55, 0.55, 0.55 } },
}

-- Liste affichée : groupes par statut (repliables), triés par compétence requise puis par nom
-- opts = { tab = "trainer" | "recipes" | "find", query, hideKnown, collapsed = { [groupe] = true } }
function Book.Build(k, opts)
    opts = opts or {}
    local q = ns.Fold(ns.Trim(opts.query or ""))
    local skill, max = Book.Skill(k)
    if opts.tab == "find" then return Book.BuildTrainers(k, q, max, opts) end
    local entries = opts.tab == "recipes" and Book.RecipeEntries(k) or Book.TrainerEntries(k)
    local groups = {}
    local total, knownCount = 0, 0
    for _, e in ipairs(entries) do
        if e.kind == "item" then e.known = Book.IsItemKnown(k, e.item) or (e.spell and Book.IsSpellKnown(k, e.spell)) or false
        else e.known = Book.IsSpellKnown(k, e.id, e.name) end
        e.status = Book.Status(e.req, skill)
        total = total + 1
        if e.known then knownCount = knownCount + 1 end
        local g = e.known and "known" or e.status
        if not (e.known and opts.hideKnown) and Matches(q, e.name, e.itemName, e.kind == "item" and Book.SourceSummary(e) or e.source) then
            groups[g] = groups[g] or {}
            table.insert(groups[g], e)
        end
    end
    local out = {}
    for _, g in ipairs(Book.GROUPS) do
        local list = groups[g.key]
        if list and #list > 0 then
            table.sort(list, function(a, b)
                if (a.req or 9999) ~= (b.req or 9999) then return (a.req or 9999) < (b.req or 9999) end
                return (a.name or "") < (b.name or "")
            end)
            local collapsed = opts.collapsed and opts.collapsed[g.key]
            out[#out + 1] = { kind = "group", key = g.key, text = L[g.label], color = g.color, count = #list, collapsed = collapsed }
            if not collapsed then
                for _, e in ipairs(list) do out[#out + 1] = e end
            end
        end
    end
    return out, { total = total, known = knownCount, skill = skill, max = max }
end

-- « Trouver un maître » : groupes par rang enseigné ; « Masquer les acquis » cache les rangs déjà atteints
function Book.BuildTrainers(k, q, max, opts)
    local groups = {}
    local nextRank
    for i, r in ipairs(Book.RANKS) do
        if r.cap > (max or 0) then nextRank = i break end
    end
    local count = 0
    for _, e in ipairs(Book.TrainerNpcs(k)) do
        local place = Book.NpcPlace(e.id)
        e.name = Book.NpcName(e.id)
        e.place = place
        e.placeText = Book.PlaceText(place)
        local reached = Book.RANKS[e.rank] and Book.RANKS[e.rank].cap <= (max or 0)
        if not (reached and opts.hideKnown) and Matches(q, e.name, e.placeText, Book.RankName(e.rank)) then
            groups[e.rank] = groups[e.rank] or {}
            table.insert(groups[e.rank], e)
            count = count + 1
        end
    end
    local out = {}
    for i = #Book.RANKS, 1, -1 do
        local list = groups[i]
        if list then
            table.sort(list, function(a, b)
                if (a.placeText or "") ~= (b.placeText or "") then return (a.placeText or "") < (b.placeText or "") end
                return a.name < b.name
            end)
            local r = Book.RANKS[i]
            local key = "rank" .. i
            local collapsed = opts.collapsed and opts.collapsed[key]
            local text = (L["%s · jusqu'à %d"]):format(Book.RankName(i), r.cap)
            out[#out + 1] = { kind = "group", key = key, text = text, count = #list, collapsed = collapsed,
                next = (i == nextRank), color = (i == nextRank) and { 1, 0.82, 0 } or ((r.cap <= (max or 0)) and { 0.55, 0.55, 0.55 } or { 0.9, 0.9, 0.9 }) }
            if not collapsed then for _, e in ipairs(list) do out[#out + 1] = e end end
        end
    end
    return out, { total = count, skill = select(1, Book.Skill(k)), max = max, nextRank = nextRank }
end

-- Liste des objets à charger (noms traduits) pour un métier
function Book.RequestItems(k)
    for itemID, r in pairs(ns.RecipeDB.recipe) do
        if r[1] == k then ns.Data.ItemName(itemID) end
    end
    for itemID, f in pairs(ns.ForeverDB and ns.ForeverDB.item or {}) do
        if f[1] == k then ns.Data.ItemName(itemID) end
    end
end

---------------------------------------------------------------------------
-- Lecture dans le jeu : fenêtre d'un maître de métier
---------------------------------------------------------------------------
local SERVICE = { available = true, unavailable = true, used = true }

-- Nom d'un métier → identifiant (Couture → 197), d'après les noms connus du jeu
local function ProfKeyByName(name)
    if not name then return nil end
    local f = ns.Fold(name)
    for k in pairs(ns.Data.PROF) do
        if ns.Fold(ns.Data.ProfName(k)) == f then return k end
    end
    for k, info in pairs(ns.Scanner and ns.Scanner.MyProfessions() or {}) do
        if info.name and ns.Fold(info.name) == f then return k end
    end
    return nil
end
Book.ProfKeyByName = ProfKeyByName

local function ServiceInfo(i)
    local name, a, b, c = GetTrainerServiceInfo(i)
    local stype = SERVICE[a] and a or (SERVICE[b] and b) or (a == "header" or b == "header") and "header" or nil
    return name, stype
end

local function ServiceSpell(i)
    if C_TooltipInfo and C_TooltipInfo.GetTrainerService then
        local ok, data = pcall(C_TooltipInfo.GetTrainerService, i)
        if ok and type(data) == "table" and type(data.id) == "number" and data.id > 0 then return data.id end
    end
    return nil
end

local function NpcIDFromGUID(guid)
    if type(guid) ~= "string" then return nil end
    return tonumber(guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-") or guid:match("^[^-]+%-[^-]+%-[^-]+%-[^-]+%-[^-]+%-(%d+)"))
end
Book.NpcIDFromGUID = NpcIDFromGUID

local capturing = false
function Book.CaptureTrainer()
    if capturing or not GetNumTrainerServices or not GetTrainerServiceInfo then return end
    if IsTradeskillTrainer and not IsTradeskillTrainer() then return end
    capturing = true
    -- tout afficher le temps de la lecture (y compris ce qu'on ne peut pas encore apprendre), puis remettre les filtres
    local filters = {}
    if GetTrainerServiceTypeFilter and SetTrainerServiceTypeFilter then
        for t in pairs(SERVICE) do
            filters[t] = GetTrainerServiceTypeFilter(t)
            if not filters[t] then pcall(SetTrainerServiceTypeFilter, t, 1) end
        end
    end
    if ExpandTrainerSkillLine then pcall(ExpandTrainerSkillLine, 0) end
    local found, k = {}, nil
    local ok, err = pcall(function()
    for i = 1, GetNumTrainerServices() or 0 do
        local name, stype = ServiceInfo(i)
        if name and SERVICE[stype] then
            local cost, isRank = 0, false
            if GetTrainerServiceCost then cost, isRank = GetTrainerServiceCost(i) end
            local skillName, req = nil, nil
            if GetTrainerServiceSkillReq then skillName, req = GetTrainerServiceSkillReq(i) end
            k = k or ProfKeyByName(skillName) or ProfKeyByName(GetTrainerServiceSkillLine and GetTrainerServiceSkillLine(i))
            if not isRank then
                found[#found + 1] = { id = ServiceSpell(i), n = name, s = tonumber(req), c = cost or 0, used = (stype == "used"),
                    i = GetTrainerServiceIcon and GetTrainerServiceIcon(i) }
            end
        end
    end
    end)
    -- quoi qu'il arrive, les filtres de la fenêtre du maître sont remis comme avant
    for t, v in pairs(filters) do if not v then pcall(SetTrainerServiceTypeFilter, t, 0) end end
    capturing = false
    if not ok then ns.Error(err) return end
    if not k or #found == 0 then return end
    Book.StoreTrainer(k, found)
end

function Book.StoreTrainer(k, found)
    local b = DB()
    b.trainer[k] = b.trainer[k] or {}
    local list = b.trainer[k]
    local added, top = 0, 0
    local char = Char()
    for _, e in ipairs(found) do
        if e.id then
            local cur = list[e.id]
            if not cur or cur.s ~= e.s or cur.c ~= e.c then added = added + 1 end
            list[e.id] = { s = e.s or (cur and cur.s), c = e.c or (cur and cur.c), n = e.n, i = e.i, u = ns.Now() }
            if e.used then
                char.known[k] = char.known[k] or {}
                char.known[k][e.id] = true
            end
        end
        if e.s and e.s > top then top = e.s end
    end
    -- le maître lui-même : où il est, pour « Trouver un maître »
    local id = NpcIDFromGUID(UnitGUID and UnitGUID("npc"))
    if id then
        local m = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
        local x, y
        if m and C_Map.GetPlayerMapPosition then
            local pos = C_Map.GetPlayerMapPosition(m, "player")
            if pos then x, y = pos:GetXY() end
        end
        local fg = UnitFactionGroup and UnitFactionGroup("npc")
        local cur = b.npc[id]
        b.npc[id] = { k = k, n = UnitName and UnitName("npc"), m = m, x = x, y = y,
            f = fg == "Alliance" and "A" or fg == "Horde" and "H" or "", r = math.max(top, cur and cur.r or 0), u = ns.Now() }
    end
    Book.ForgetKnown()
    if added > 0 then
        ns.Info((L["Maître de %s lu : %d recettes enregistrées et partagées avec la guilde."]):format(ns.Data.ProfName(k), added))
        Book.Share(k)
    end
    ns.Changed("BOOK_CHANGED")
end

-- Lecture à l'ouverture seulement : changer les filtres provoque des TRAINER_UPDATE, qu'on ne suit donc pas
ns.On("TRAINER_SHOW", function() C_Timer.After(0.3, function() ns.Try(Book.CaptureTrainer) end) end)

---------------------------------------------------------------------------
-- Lecture dans le jeu : fenêtre de métier (recettes apprises, et celles qui restent si le jeu les liste)
---------------------------------------------------------------------------
local TRAINER_WORDS = { "maitre", "trainer", "formateur", "lehrer", "instructor", "entrenador" }
local function LooksLikeTrainer(text)
    local f = ns.Fold(text or "")
    for _, w in ipairs(TRAINER_WORDS) do if f:find(w, 1, true) then return true end end
    return false
end
Book.LooksLikeTrainer = LooksLikeTrainer

function Book.ScanProfession()
    local api = C_TradeSkillUI
    if not api or not api.GetAllRecipeIDs or not api.GetRecipeInfo then return end
    if api.IsTradeSkillReady and not api.IsTradeSkillReady() then return end
    if api.IsTradeSkillLinked and api.IsTradeSkillLinked() then return end
    if api.IsTradeSkillGuild and api.IsTradeSkillGuild() then return end
    if api.IsNPCCrafting and api.IsNPCCrafting() then return end
    local base = api.GetBaseProfessionInfo and api.GetBaseProfessionInfo()
    local k = base and base.professionID
    if not k then return end
    local mine = ns.Scanner and ns.Scanner.MyProfessions() or {}
    if not mine[k] and base.professionName then k = ProfKeyByName(base.professionName) or k end
    local known, game = {}, {}
    for _, rid in ipairs(api.GetAllRecipeIDs() or {}) do
        local ri = api.GetRecipeInfo(rid)
        if ri and not ri.isRecraft and not ri.isDummyRecipe and not ri.isGatheringRecipe then
            if ri.learned then
                known[rid] = true
            else
                local text
                if api.GetRecipeSourceText then
                    local ok, t = pcall(api.GetRecipeSourceText, rid)
                    if ok and type(t) == "string" and t ~= "" then text = Strip(t) end
                end
                local req = text and tonumber(text:match("%((%d+)%)"))
                game[rid] = { n = ri.name, i = ri.icon, t = text, s = req, tr = LooksLikeTrainer(text) or nil }
            end
        end
    end
    if not next(known) then return end
    Char().known[k] = known
    DB().game[k] = next(game) and game or nil
    Book.ForgetKnown()
    ns.Changed("BOOK_CHANGED")
end

local function QueueScan() ns.Debounce("bookScan", 2, function() ns.Try(Book.ScanProfession) end) end
ns.On("TRADE_SKILL_SHOW", QueueScan)
ns.On("TRADE_SKILL_LIST_UPDATE", QueueScan)
ns.On("NEW_RECIPE_LEARNED", function() Book.ForgetKnown() QueueScan() ns.Changed("BOOK_CHANGED") end)
ns.On("LEARNED_SPELL_IN_SKILL_LINE", function() Book.ForgetKnown() ns.Changed("BOOK_CHANGED") end)
ns.On("SKILL_LINES_CHANGED", function() ns.Changed("BOOK_CHANGED") end)

---------------------------------------------------------------------------
-- Partage avec la guilde des listes de maîtres
-- « T » : { k = métier, d = "sort:compétence:coût,…" (base 36), t = { maîtres vus } }
---------------------------------------------------------------------------
function Book.Pack(k)
    local parts = {}
    for sid, e in pairs(DB().trainer[k] or {}) do
        parts[#parts + 1] = ns.ToB36(sid) .. ":" .. ns.ToB36(e.s or 0) .. ":" .. ns.ToB36(e.c or 0)
    end
    table.sort(parts)
    local npcs = {}
    for id, cap in pairs(DB().npc) do
        if cap.k == k and cap.m and cap.x then
            npcs[#npcs + 1] = { id, cap.m, math.floor(cap.x * 10000), math.floor(cap.y * 10000), cap.f or "", cap.r or 0, cap.n }
        end
    end
    return { k = k, d = table.concat(parts, ","), t = npcs }
end

function Book.Merge(d)
    if type(d) ~= "table" or type(d.k) ~= "number" or type(d.d) ~= "string" then return 0 end
    local b = DB()
    b.trainer[d.k] = b.trainer[d.k] or {}
    local list = b.trainer[d.k]
    local added = 0
    for sid, s, c in d.d:gmatch("(%w+):(%w+):(%w+)") do
        sid, s, c = tonumber(sid, 36), tonumber(s, 36), tonumber(c, 36)
        if sid and not list[sid] then
            list[sid] = { s = (s and s > 0) and s or nil, c = c, u = ns.Now() }
            added = added + 1
        elseif sid and list[sid] and not list[sid].s and s and s > 0 then
            list[sid].s = s
        end
    end
    if type(d.t) == "table" then
        for _, t in ipairs(d.t) do
            if type(t) == "table" and type(t[1]) == "number" and not b.npc[t[1]] then
                b.npc[t[1]] = { k = d.k, m = t[2], x = (t[3] or 0) / 10000, y = (t[4] or 0) / 10000, f = t[5], r = t[6], n = t[7], u = ns.Now() }
                added = added + 1
            end
        end
    end
    if added > 0 then
        Book.ForgetKnown()
        ns.Changed("BOOK_CHANGED")
    end
    return added
end

function Book.Count(k)
    local n = 0
    for _ in pairs(DB().trainer[k] or {}) do n = n + 1 end
    return n
end

-- Empreinte envoyée avec le « bonjour » : nombre de recettes de maître connues par métier
function Book.Digest()
    if not ns.db then return nil end
    local parts = {}
    for k in pairs(DB().trainer) do
        local n = Book.Count(k)
        if n > 0 then parts[#parts + 1] = ns.ToB36(k) .. "=" .. ns.ToB36(n) end
    end
    return table.concat(parts, ",")
end

function Book.Share(k, delay)
    if not ns.Comm or not ns.G then return end
    ns.Debounce("bookShare:" .. k, delay or 2, function()
        if ns.Sync and ns.Sync.Seen then ns.Sync.Seen("T:" .. k, Book.Count(k)) end
        ns.Comm.Send("T", Book.Pack(k), 2)
    end)
end

-- Un membre annonce ce qu'il a : s'il lui manque des recettes de maître, on lui envoie les nôtres
function Book.OnHello(digest)
    if type(digest) ~= "string" then digest = "" end
    local theirs = {}
    for k, n in digest:gmatch("(%w+)=(%w+)") do theirs[tonumber(k, 36)] = tonumber(n, 36) end
    for k in pairs(DB().trainer) do
        local mine = Book.Count(k)
        if mine > (theirs[k] or 0) then
            ns.Sync.Later("T:" .. k, mine, 4 + math.random() * 10, function() ns.Comm.Send("T", Book.Pack(k), 2) end)
        end
    end
end

ns.Comm.Handle("T", function(d)
    if type(d) ~= "table" or type(d.k) ~= "number" then return end
    local n = 0
    for _ in (type(d.d) == "string" and d.d or ""):gmatch("[^,]+") do n = n + 1 end
    ns.Sync.Seen("T:" .. d.k, n)
    Book.Merge(d)
end)

---------------------------------------------------------------------------
-- Diagnostic (/comptoir diag) : ce que le jeu fournit au Comptoir des recettes
---------------------------------------------------------------------------
function Book.Diag()
    local function has(t, f) return (t and t[f]) and "oui" or "non" end
    ns.Info((L["comptoir des recettes : %d recettes en base, sources du jeu : GetRecipeSourceText %s, GetMapPosFromWorldPos %s, GetMapInfoAtPosition %s, GetTrainerService %s, GetHyperlink %s"]):format(
        (function() local n = 0 for _ in pairs(ns.RecipeDB.recipe) do n = n + 1 end return n end)(),
        has(C_TradeSkillUI, "GetRecipeSourceText"), has(C_Map, "GetMapPosFromWorldPos"), has(C_Map, "GetMapInfoAtPosition"),
        has(C_TooltipInfo, "GetTrainerService"), has(C_TooltipInfo, "GetHyperlink")))
    local PF = ProfessionsFrame
    ns.Info((L["fenêtre des métiers : chargée %s, onglets latéraux %s, onglets du haut %s, onglet du comptoir %s"]):format(
        PF and "oui" or "non", (PF and PF.rightProfessionTabs) and "oui" or "non", (PF and PF.TabSystem) and "oui" or "non",
        (ns.RecipeBookUI and ns.RecipeBookUI.sideTab) and "oui" or "non"))
    -- un PNJ connu de chaque continent : la conversion de position doit donner une zone
    for _, id in ipairs({ 514, 3355 }) do
        local row = ns.RecipeDB.npc[id]
        if row then
            ns.Info(("  %s → %s"):format(Book.NpcName(id), Book.PlaceText(Book.NpcPlace(id))))
        end
    end
    for _, p in ipairs(Book.MyProfessions()) do
        local game = DB().game[p.key]
        local n, tr, src = 0, 0, nil
        for _, g in pairs(game or {}) do
            n = n + 1
            if g.tr then tr = tr + 1 end
            src = src or g.t
        end
        local known = 0
        for _ in pairs(Char().known[p.key] or {}) do known = known + 1 end
        ns.Info((L["  %s %d/%d : %d apprises lues, %d non apprises listées par le jeu (%d chez un maître), %d recettes de maître enregistrées%s"]):format(
            p.name, p.skill, p.max, known, n, tr, Book.Count(p.key), src and (" · ex. « " .. src .. " »") or ""))
    end
end
