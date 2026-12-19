-- Le Comptoir de Guilde : données (membres, recettes, objets, catalogue, sacs)
local _, ns = ...
local L = ns.L

local Data = {}
ns.Data = Data
ns.Roster = {}

---------------------------------------------------------------------------
-- Métiers connus (icônes de secours, l'ordre sert au tri des filtres)
---------------------------------------------------------------------------
Data.PROF = {
    [171] = { icon = "Interface\\Icons\\Trade_Alchemy", order = 1 },
    [164] = { icon = "Interface\\Icons\\Trade_BlackSmithing", order = 2 },
    [333] = { icon = "Interface\\Icons\\Trade_Engraving", order = 3 },
    [202] = { icon = "Interface\\Icons\\Trade_Engineering", order = 4 },
    [165] = { icon = "Interface\\Icons\\Trade_LeatherWorking", order = 5 },
    [197] = { icon = "Interface\\Icons\\Trade_Tailoring", order = 6 },
    [186] = { icon = "Interface\\Icons\\Trade_Mining", order = 7 },
    [185] = { icon = "Interface\\Icons\\INV_Misc_Food_15", order = 8 },
    [129] = { icon = "Interface\\Icons\\Spell_Holy_SealOfSacrifice", order = 9 },
    [755] = { icon = "Interface\\Icons\\INV_Misc_Gem_01", order = 10 },
    [773] = { icon = "Interface\\Icons\\INV_Inscription_Tradeskill01", order = 11 },
    [356] = { icon = "Interface\\Icons\\Trade_Fishing", order = 12 },
    [182] = { icon = "Interface\\Icons\\Trade_Herbalism", order = 13 },
    [393] = { icon = "Interface\\Icons\\INV_Misc_Pelt_Wolf_01", order = 14 },
    [633] = { icon = "Interface\\Icons\\Spell_Nature_MoonKey", order = 15 },
}

-- Compétences de classe (voleur) : absentes de la liste des métiers du jeu,
-- elles ne doivent pas être retirées du profil au nettoyage de connexion.
Data.CLASS_SKILLS = { [633] = true }

-- Compétences jamais partagées avec la guilde (0.2.2) : les Poisons ne servent qu'au voleur
-- lui-même. Elles ne sont ni publiées, ni gardées si un membre d'une version plus ancienne les envoie.
Data.NOT_SHARED = { [40] = true }

-- Retire d'une table de métiers { [skillLine] = … } les compétences non partagées.
-- Renvoie true si quelque chose a été retiré.
function Data.StripUnshared(profs)
    if type(profs) ~= "table" then return false end
    local changed = false
    for k in pairs(Data.NOT_SHARED) do
        if profs[k] ~= nil then profs[k] = nil changed = true end
    end
    return changed
end

-- Crochetage (voleurs) : pas de recettes. Il apparaît dans le catalogue comme une entrée
-- spéciale « Ouvrir un coffre », d'identifiant négatif pour ne jamais être pris pour une recette.
Data.LOCK = 633
Data.LOCK_RID = -633
Data.PICK_LOCK_SPELL = 1804

function Data.IsLock(rid) return rid == Data.LOCK_RID end

---------------------------------------------------------------------------
-- Récolte : Herboristerie, Minage, Dépeçage n'ont pas de recettes. Chaque ressource
-- récoltable devient une « recette » de commande d'identifiant -(1000000 + objet) :
-- le client choisit la ressource et la quantité, le récolteur l'envoie par courrier.
-- Table classique (vanilla) : { objet, compétence requise }, rangée par groupe.
---------------------------------------------------------------------------
Data.GATHER_BASE = 1000000
Data.GATHER_GROUPS = {
    herb    = { id = -11, name = "Herbes" },
    ore     = { id = -12, name = "Minerais" },
    stone   = { id = -13, name = "Pierres" },
    leather = { id = -14, name = "Cuirs" },
    hide    = { id = -15, name = "Peaux" },
    seed    = { id = -16, name = "Graines" },
}
Data.GATHER = {
    [182] = { -- Herboristerie
        { 2447, 1, "herb" }, { 765, 1, "herb" }, { 2449, 15, "herb" },
        { 249399, 15, "herb" }, -- Frilled Lichen (Forever, récolte rare sur les herbes de 15 à 125)
        { 785, 50, "herb" },
        { 2452, 50, "herb" },   -- Chardon-agile (bonus du Mage royal et de l'Églantine)
        { 2450, 70, "herb" },
        { 3820, 85, "herb" }, { 2453, 100, "herb" }, { 3355, 115, "herb" }, { 3369, 120, "herb" }, { 3356, 125, "herb" },
        { 3357, 150, "herb" },
        { 249424, 150, "herb" }, -- Rosecap (Forever, récolte rare sur les herbes de 150 à 210)
        { 3818, 160, "herb" }, { 3821, 170, "herb" }, { 3358, 185, "herb" }, { 3819, 195, "herb" },
        { 4625, 205, "herb" }, { 8831, 210, "herb" },
        { 8153, 210, "herb" },  -- Sauvageonne (bonus du Lotus pourpre)
        { 8836, 220, "herb" }, { 8838, 230, "herb" },
        { 249274, 230, "herb" }, -- Stranglevine (Forever, récolte rare sur les herbes de 230 à 300)
        { 8839, 235, "herb" },
        { 8845, 245, "herb" }, { 8846, 250, "herb" }, { 13464, 260, "herb" }, { 13463, 270, "herb" }, { 13465, 280, "herb" },
        { 13466, 285, "herb" }, { 13467, 290, "herb" }, { 13468, 300, "herb" },
        { 19726, 300, "herb" },  -- Vignesang (Bloodvine), Zul'Gurub
        -- Nouveautés de WoW Forever (Mont Hyjal)
        { 248823, 300, "herb" }, -- Hantefeuille (Marefoil)
        { 248821, 300, "herb" }, -- Sauge démoniaque (Demonsage)
        { 248822, 300, "herb" }, -- Lotus mortifère (Death Lotus), butin bonus avec l'enchantement de gants Lotus Claw
        -- Graines d'herbes de Forever (petite chance en récoltant n'importe quelle herbe, pour le campement)
        { 268415, 1, "seed" }, -- Commonplace Herb Seeds
        { 268416, 1, "seed" }, -- Uncommon Herb Seeds
        { 268417, 1, "seed" }, -- Unusual Herb Seeds
        { 268418, 1, "seed" }, -- Scarce Herb Seeds
    },
    [186] = { -- Minage : minerais et pierres
        { 2770, 1, "ore" }, { 2771, 65, "ore" }, { 2775, 75, "ore" }, { 2772, 125, "ore" }, { 2776, 155, "ore" },
        { 3858, 175, "ore" }, { 7911, 230, "ore" }, { 10620, 245, "ore" },
        { 2835, 1, "stone" }, { 2836, 65, "stone" }, { 2838, 125, "stone" }, { 7912, 175, "stone" }, { 12365, 245, "stone" },
    },
    [393] = { -- Dépeçage : cuirs et peaux, selon le niveau des créatures
        { 2934, 1, "leather" }, { 2318, 1, "leather" }, { 2319, 100, "leather" }, { 4234, 150, "leather" },
        { 4304, 200, "leather" }, { 8170, 250, "leather" },
        { 783, 1, "hide" }, { 4232, 100, "hide" }, { 4235, 150, "hide" }, { 8169, 200, "hide" }, { 8171, 250, "hide" },
    },
}
local gatherInfo = {}   -- [objet] = { prof, compétence, groupe }
for k, list in pairs(Data.GATHER) do
    for i, g in ipairs(list) do gatherInfo[g[1]] = { prof = k, req = g[2], group = g[3], idx = i } end
end

function Data.IsGather(rid) return rid <= -Data.GATHER_BASE end
function Data.GatherRid(itemID) return -(Data.GATHER_BASE + itemID) end
function Data.GatherItem(rid) return -rid - Data.GATHER_BASE end
function Data.GatherInfo(rid) return gatherInfo[Data.GatherItem(rid)] end

-- Ressources qu'un récolteur de ce niveau peut fournir
function Data.GatherRids(k, skill)
    local out = {}
    for _, g in ipairs(Data.GATHER[k] or {}) do
        if (skill or 0) >= g[2] then out[#out + 1] = Data.GatherRid(g[1]) end
    end
    return out
end

function Data.GroupName(group)
    local gr = Data.GATHER_GROUPS[group]
    return gr and L[gr.name] or L["Autres"]
end

-- Icône d'un métier : celle que le jeu a fournie à l'artisan lors de son scan (la plus sûre),
-- sinon le tableau ci-dessus, sinon le point d'interrogation.
function Data.ProfIcon(k)
    local fromGame = Data.Index().icons[k]
    if fromGame then return fromGame end
    local p = Data.PROF[k]
    return p and p.icon or "Interface\\Icons\\INV_Misc_QuestionMark"
end

---------------------------------------------------------------------------
-- Membres de la guilde
---------------------------------------------------------------------------
Data.rosterCount = 0

function Data.UpdateRoster()
    local n = GetNumGuildMembers() or 0
    if n == 0 then return end
    wipe(ns.Roster)
    wipe(Data.firstNames)
    Data.rawSample = {}
    local myGUID, myFirst = UnitGUID("player"), UnitName("player")
    local meFull, candidates = nil, {}
    for i = 1, n do
        local name, _, _, _, _, _, _, _, online, _, classFile, _, _, _, _, _, guid = GetGuildRosterInfo(i)
        if i <= 3 then Data.rawSample[i] = tostring(name) end
        if name then
            name = ns.FullName(name)
            if guid and myGUID and guid == myGUID then meFull = name end
            local first = name:match("^(%S+)")
            if first == myFirst then candidates[#candidates + 1] = name end
            if first then
                -- prénom -> nom complet, seulement s'il est unique dans la guilde
                Data.firstNames[first] = (Data.firstNames[first] == nil) and name or false
            end
            local offFor = 0
            if not online and GetGuildRosterLastOnline then
                local y, m, d, h = GetGuildRosterLastOnline(i)
                offFor = ((((y or 0) * 365 + (m or 0) * 30 + (d or 0)) * 24) + (h or 0)) * 3600
            end
            ns.Roster[name] = { online = online and true or false, class = classFile, offFor = offFor }
        end
    end
    -- on ne prévient l'interface que si quelqu'un s'est connecté ou déconnecté
    local sig = {}
    for name, r in pairs(ns.Roster) do if r.online then sig[#sig + 1] = name end end
    table.sort(sig)
    sig = table.concat(sig, ",")
    local changed = sig ~= Data.onlineSig or n ~= Data.rosterCount
    Data.onlineSig = sig
    Data.rosterCount = n
    if not meFull and #candidates == 1 then meFull = candidates[1] end
    local oldMe = ns.me
    if meFull then ns.SetMe(meFull) end
    if Data.MigrateNames() or ns.me ~= oldMe then changed = true end
    if changed then
        Data.Invalidate()
        ns.Changed("ROSTER_CHANGED")
    end
end

ns.On("GUILD_ROSTER_UPDATE", function() ns.Debounce("roster", 2, Data.UpdateRoster) end)

function Data.RequestRoster()
    if C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster()
    elseif GuildRoster then GuildRoster() end
end

ns.Listen("GUILD_READY", function()
    Data.RequestRoster()
    C_Timer.NewTicker(90, Data.RequestRoster)
end)

-- Nom canonique : le nom complet de la liste de guilde quand on le connaît.
-- Accepte « Muldes », « Muldes-Royaume » ou « Muldes Tournevent ».
Data.firstNames = {}
function Data.Canon(name)
    name = ns.FullName(name)
    if not name or ns.Roster[name] then return name end
    if not name:find(" ", 1, true) then
        local full = Data.firstNames[name]
        if full then return full end
    end
    return name
end

-- Données enregistrées sous un prénom seul (anciennes versions) : renommées en nom complet
function Data.MigrateNames()
    if not ns.G then return end
    local renames = {}
    for name in pairs(ns.G.profiles) do
        local full = Data.Canon(name)
        if full ~= name then renames[name] = full end
    end
    local renamed = next(renames) ~= nil
    for name, full in pairs(renames) do
        local p = ns.G.profiles[name]
        do
            ns.G.profiles[name] = nil
            local cur = ns.G.profiles[full]
            if not cur or (cur.v or 0) < (p.v or 0) then ns.G.profiles[full] = p end
        end
    end
    for _, o in pairs(ns.G.orders) do
        o.f, o.t = Data.Canon(o.f), Data.Canon(o.t)
    end
    for _, d in ipairs(ns.MyDrafts()) do d.t = Data.Canon(d.t) end
    return renamed
end

-- Si la liste de guilde ne contient même pas le personnage connecté, c'est que les noms
-- ne sont pas comparables : on ne filtre pas plutôt que de tout masquer.
function Data.InGuild(name)
    if Data.rosterCount == 0 or not ns.Roster[ns.me] then return true end
    return ns.Roster[name] ~= nil
end

function Data.IsOnline(name)
    if name == ns.me then return true end
    local r = ns.Roster[name]
    return r and r.online or false
end

function Data.StatusText(name)
    if Data.IsOnline(name) then return L["|cff3fd35cEn ligne|r"] end
    local r = ns.Roster[name]
    if r and r.offFor and r.offFor > 0 then
        return L["|cff9d9d9dVu "] .. ns.Ago(ns.Now() - r.offFor) .. "|r"
    end
    return L["|cff9d9d9dHors ligne|r"]
end

---------------------------------------------------------------------------
-- Objets (le cache du jeu se remplit de façon asynchrone)
---------------------------------------------------------------------------
local requested = {}

function Data.ItemName(id)
    if not id or id == 0 then return nil end
    local name = C_Item.GetItemNameByID(id)
    if not name and not requested[id] then
        requested[id] = true
        C_Item.RequestLoadItemDataByID(id)
    end
    return name
end

function Data.ItemIcon(id)
    return (id and id > 0 and C_Item.GetItemIconByID(id)) or "Interface\\Icons\\INV_Misc_QuestionMark"
end

function Data.ItemColor(id)
    local q = id and id > 0 and C_Item.GetItemQualityByID(id)
    if q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q] then
        local c = ITEM_QUALITY_COLORS[q]
        return c.r, c.g, c.b
    end
    return 1, 1, 1
end

ns.On("ITEM_DATA_LOAD_RESULT", function(id)
    if requested[id] then
        ns.Debounce("itemsLoaded", 1, function()
            Data.ClearNameCache()
            ns.Fire("ITEMS_LOADED")
        end)
    end
end)

function Data.Count(itemID)
    if C_Item.GetItemCount then return C_Item.GetItemCount(itemID, false) or 0 end
    return GetItemCount(itemID) or 0
end

---------------------------------------------------------------------------
-- Recettes
---------------------------------------------------------------------------
-- Construit la fiche d'une recette depuis l'API du jeu
function Data.FromSchematic(rid, profKey)
    if not C_TradeSkillUI or not C_TradeSkillUI.GetRecipeSchematic then return nil end
    local ok, s = pcall(C_TradeSkillUI.GetRecipeSchematic, rid, false)
    if not ok or type(s) ~= "table" or not s.name then return nil end
    local reag = {}
    for _, slot in ipairs(s.reagentSlotSchematics or {}) do
        local basic = true
        if Enum.CraftingReagentType and slot.reagentType then
            basic = (slot.reagentType == Enum.CraftingReagentType.Basic)
        end
        local first = slot.reagents and slot.reagents[1]
        if basic and first and first.itemID then
            reag[#reag + 1] = { first.itemID, slot.quantityRequired or 1 }
        end
    end
    return { o = s.outputItemID or 0, q = s.quantityMin or 1, n = s.name, g = ns.PackReagents(reag), k = profKey }
end

function Data.Recipe(rid)
    if Data.IsGather(rid) then
        local info = Data.GatherInfo(rid)
        if not info then return nil end
        -- « recette » de récolte : produit l'objet lui-même, sans composants
        return { o = Data.GatherItem(rid), q = 1, g = "", k = info.prof, gather = info.req }
    end
    if rid < 0 then return nil end
    local r = ns.db.recipes[rid]
    if r then return r end
    r = Data.FromSchematic(rid)
    if r then
        ns.db.recipes[rid] = r
        return r
    end
    if ns.Sync then ns.Sync.WantRecipe(rid) end
    return nil
end

function Data.Reagents(rid)
    local r = Data.Recipe(rid)
    return r and ns.UnpackReagents(r.g) or {}
end

local nameCache = {}
function Data.ClearNameCache() wipe(nameCache) end

function Data.RecipeName(rid)
    if Data.IsLock(rid) then return L["Ouvrir un coffre (crochetage)"] end
    if nameCache[rid] then return nameCache[rid] end
    local r = Data.Recipe(rid)
    local name
    -- Toujours dans la langue de NOTRE client : l'objet produit, sinon le sort de la recette
    -- (enchantements). Le nom reçu d'un autre membre (r.n) peut être dans sa langue à lui :
    -- il ne sert qu'en dernier recours.
    if r and r.o and r.o > 0 then name = Data.ItemName(r.o) end
    if not name and rid > 0 and C_Spell and C_Spell.GetSpellName then name = C_Spell.GetSpellName(rid) end
    if not name and r and r.n then name = r.n end
    if name then
        nameCache[rid] = name
        return name
    end
    return nil
end

function Data.RecipeIcon(rid, profKey)
    if Data.IsLock(rid) then return Data.ProfIcon(Data.LOCK) end
    local r = Data.Recipe(rid)
    if r and r.o and r.o > 0 then return Data.ItemIcon(r.o) end
    local tex = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(rid)
    return tex or Data.ProfIcon(profKey or (r and r.k))
end

function Data.RecipeColor(rid)
    if Data.IsLock(rid) then return 1, 0.82, 0 end
    local r = Data.Recipe(rid)
    if r and r.o and r.o > 0 then return Data.ItemColor(r.o) end
    return 0.9, 0.82, 0.55
end

-- Affiche l'infobulle de l'objet produit (ou du sort pour l'enchantement)
function Data.ShowRecipeTooltip(owner, rid)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    if Data.IsLock(rid) then
        GameTooltip:SetSpellByID(Data.PICK_LOCK_SPELL)
        GameTooltip:Show()
        return
    end
    local r = Data.Recipe(rid)
    if r and r.o and r.o > 0 then GameTooltip:SetItemByID(r.o)
    else GameTooltip:SetSpellByID(rid) end
    GameTooltip:Show()
end

---------------------------------------------------------------------------
-- Catalogue : index recette -> artisans
---------------------------------------------------------------------------
local index

function Data.Invalidate() index = nil end

function Data.Index()
    if index then return index end
    index = { byRecipe = {}, list = {}, profs = {}, icons = {}, cats = {} }
    if not ns.G then return index end
    for name, p in pairs(ns.G.profiles) do
        if type(p.p) == "table" and Data.InGuild(name) then
            for k, prof in pairs(p.p) do
                index.profs[k] = index.profs[k] or prof.n
                if prof.i and not index.icons[k] then index.icons[k] = prof.i end
                local rids = ns.UnpackIDs(prof.r)
                if k == Data.LOCK then rids = { Data.LOCK_RID } end
                Data.MergeCategories(index, k, prof, rids)
                if Data.GATHER[k] then
                    local gr = Data.GatherRids(k, prof.s)
                    Data.AddGatherCategories(index, k, gr)
                    for _, rid in ipairs(gr) do rids[#rids + 1] = rid end
                end
                for _, rid in ipairs(rids) do
                    local e = index.byRecipe[rid]
                    if not e then
                        e = { rid = rid, prof = k, crafters = {} }
                        index.byRecipe[rid] = e
                        index.list[#index.list + 1] = e
                    end
                    local known = Data.HasSkill(prof)
                    e.crafters[#e.crafters + 1] = { name = name, skill = known and prof.s or nil, max = known and prof.m or nil, prof = k }
                end
            end
        end
    end
    return index
end

---------------------------------------------------------------------------
-- Catégories de recettes (celles de la fenêtre de métier du jeu)
---------------------------------------------------------------------------
-- Catégorie de chaque recette d'un profil : { [rid] = catID }, ou nil si l'artisan n'a pas
-- encore publié ses catégories (version antérieure à la 0.1.11).
function Data.ProfileCategories(prof, rids)
    if type(prof.rc) ~= "string" or prof.rc == "" then return nil end
    local of, i = {}, 1
    for _, run in ipairs(ns.UnpackReagents(prof.rc)) do
        for _ = 1, run[2] do
            local rid = rids[i]
            if rid then of[rid] = run[1] end
            i = i + 1
        end
    end
    return of
end

-- Fusionne les catégories de tous les artisans d'un métier : ordre du jeu, noms, catégorie et position de chaque recette
function Data.MergeCategories(idx, k, prof, rids)
    local of = Data.ProfileCategories(prof, rids)
    if not of then return end
    local c = idx.cats[k]
    if not c then
        c = { order = {}, known = {}, names = {}, of = {}, pos = {}, n = 0 }
        idx.cats[k] = c
    end
    for i, rid in ipairs(rids) do
        local cat = of[rid] or 0
        if cat ~= 0 and not c.known[cat] then
            c.known[cat] = true
            c.order[#c.order + 1] = cat
        end
        if not c.of[rid] then
            c.of[rid] = cat
            c.n = c.n + 1
            c.pos[rid] = c.n
        end
    end
    if type(prof.cn) == "table" then
        for id, name in pairs(prof.cn) do
            if not c.names[id] then c.names[id] = name end
        end
    end
end

-- Groupes de récolte (Herbes, Minerais, Pierres, Cuirs, Peaux), placés avant les catégories du jeu
function Data.AddGatherCategories(idx, k, rids)
    if #rids == 0 then return end
    local c = idx.cats[k]
    if not c then
        c = { order = {}, known = {}, names = {}, of = {}, pos = {}, n = 0 }
        idx.cats[k] = c
    end
    local front = {}
    for _, rid in ipairs(rids) do
        local info = Data.GatherInfo(rid)
        local gr = info and Data.GATHER_GROUPS[info.group]
        if gr then
            if not c.known[gr.id] then
                c.known[gr.id] = true
                c.names[gr.id] = L[gr.name]
                front[#front + 1] = gr.id
            end
            if not c.of[rid] then
                c.of[rid] = gr.id
                c.pos[rid] = info.idx - 100000   -- avant les recettes, dans l'ordre de la table (compétence croissante)
            end
        end
    end
    for i = #front, 1, -1 do table.insert(c.order, 1, front[i]) end
end

function Data.CategoryName(k, cat)
    local c = Data.Index().cats[k]
    if cat == 0 or not c then return L["Autres"] end
    return Data.LocalCategoryName(cat, c.names[cat]) or L["Autres"]
end

-- Catégories d'un métier, dans l'ordre du jeu (pour le menu). « Autres » en dernier s'il y en a.
function Data.CategoryList(k)
    local c = Data.Index().cats[k]
    local out = {}
    if not c then return out end
    for _, id in ipairs(c.order) do out[#out + 1] = { id = id, name = Data.CategoryName(k, id) } end
    for _, e in ipairs(Data.Index().list) do
        if e.prof == k and (c.of[e.rid] or 0) == 0 then
            out[#out + 1] = { id = 0, name = L["Autres"] }
            break
        end
    end
    return out
end

-- Range une liste de recettes d'un métier par catégorie, comme la fenêtre du jeu.
-- collapsed[cat] = true replie le groupe ; onlyCat limite à une catégorie.
function Data.GroupByCategory(items, k, collapsed, onlyCat)
    local c = Data.Index().cats[k]
    if not c then return items end
    local groups = {}
    for _, it in ipairs(items) do
        local cat = c.of[it.rid] or 0
        groups[cat] = groups[cat] or {}
        table.insert(groups[cat], it)
    end
    local seq = {}
    for _, id in ipairs(c.order) do seq[#seq + 1] = id end
    seq[#seq + 1] = 0
    local out = {}
    for _, id in ipairs(seq) do
        local g = groups[id]
        if g and (onlyCat == nil or onlyCat == id) then
            table.sort(g, function(a, b) return (c.pos[a.rid] or 1e9) < (c.pos[b.rid] or 1e9) end)
            local closed = collapsed and collapsed[id]
            out[#out + 1] = { kind = "cat", cat = id, prof = k, text = Data.CategoryName(k, id), count = #g, collapsed = closed }
            if not closed then for _, it in ipairs(g) do out[#out + 1] = it end end
        end
    end
    return out
end

-- « 175 / 300 ». Sans chiffre lu dans le jeu (ou ancienne valeur estimée d'une version
-- précédente, champ e) : « Sait crocheter » pour le crochetage, rien d'inventé.
-- Accepte un profil publié (s, m) ou une ligne d'artisan (skill, max).
local function SkillOf(prof)
    if not prof or prof.e then return nil end
    local s, m = prof.s or prof.skill, prof.m or prof.max
    if type(s) == "number" and type(m) == "number" and m > 0 then return s, m end
    return nil
end
function Data.HasSkill(prof) return SkillOf(prof) ~= nil end
function Data.SkillText(prof)
    local s, m = SkillOf(prof)
    if not s then
        return prof and prof.prof == Data.LOCK and L["Sait crocheter"] or L["niveau inconnu"]
    end
    return ("%d / %d"):format(s, m)
end

-- Nom du métier dans la langue de notre client (le nom publié par un artisan peut être dans la sienne)
local profNames = {}
function Data.ProfName(k)
    if k == Data.LOCK then return L["Crochetage"] end
    if profNames[k] then return profNames[k] end
    local name
    if C_TradeSkillUI and C_TradeSkillUI.GetProfessionInfoBySkillLineID then
        local ok, info = pcall(C_TradeSkillUI.GetProfessionInfoBySkillLineID, k)
        if ok and type(info) == "table" and info.professionName and info.professionName ~= "" then name = info.professionName end
    end
    if not name and ns.Scanner then
        local mine = ns.Scanner.MyProfessions()[k]
        if mine then name = mine.name end
    end
    if name then profNames[k] = name return name end
    return Data.Index().profs[k] or (L["Métier "] .. tostring(k))
end

-- Nom d'une catégorie dans la langue de notre client si le jeu la connaît, sinon celui de l'artisan
local catNames = {}
function Data.LocalCategoryName(cat, fallback)
    if not cat or cat <= 0 then return fallback end
    if catNames[cat] == nil then
        local name = false
        if C_TradeSkillUI and C_TradeSkillUI.GetCategoryInfo then
            local ok, info = pcall(C_TradeSkillUI.GetCategoryInfo, cat)
            if ok and type(info) == "table" and info.name and info.name ~= "" then name = info.name end
        end
        catNames[cat] = name
    end
    return catNames[cat] or fallback
end

function Data.ProfList()
    local out = {}
    for k in pairs(Data.Index().profs) do out[#out + 1] = { key = k, name = Data.ProfName(k) } end
    table.sort(out, function(a, b)
        local oa = Data.PROF[a.key] and Data.PROF[a.key].order or 99
        local ob = Data.PROF[b.key] and Data.PROF[b.key].order or 99
        if oa ~= ob then return oa < ob end
        return a.name < b.name
    end)
    return out
end

local function OnlineCount(crafters)
    local n = 0
    for _, c in ipairs(crafters) do if c.name ~= ns.me and Data.IsOnline(c.name) then n = n + 1 end end
    return n
end
Data.OnlineCount = OnlineCount

-- Artisans d'une recette triés : en ligne d'abord, puis niveau de métier
function Data.SortedCrafters(e)
    local list = {}
    for _, c in ipairs(e.crafters) do list[#list + 1] = c end
    table.sort(list, function(a, b)
        local oa, ob = Data.IsOnline(a.name) and a.name ~= ns.me, Data.IsOnline(b.name) and b.name ~= ns.me
        if oa ~= ob then return oa end
        if (a.skill or 0) ~= (b.skill or 0) then return (a.skill or 0) > (b.skill or 0) end
        return a.name < b.name
    end)
    return list
end

local function Matches(query, text)
    return query == "" or (text and ns.Fold(text):find(query, 1, true) ~= nil)
end

-- Vue « Objets » : recettes correspondant à la recherche.
-- crafter (facultatif) : seulement les recettes de cet artisan, et la recherche ne porte que sur le nom des recettes.
function Data.SearchRecipes(query, profFilter, crafter)
    query = ns.Fold(ns.Trim(query or ""))
    local out = {}
    for _, e in ipairs(Data.Index().list) do
        if not profFilter or e.prof == profFilter then
            local mine = not crafter
            if crafter then
                for _, c in ipairs(e.crafters) do
                    if c.name == crafter then mine = true break end
                end
            end
            if mine then
                local name = Data.RecipeName(e.rid)
                local hit = Matches(query, name)
                if not hit and query ~= "" and not crafter then
                    for _, c in ipairs(e.crafters) do
                        if Matches(query, ns.Short(c.name)) then hit = true break end
                    end
                end
                if hit then
                    out[#out + 1] = { rid = e.rid, prof = e.prof, entry = e, name = name, online = OnlineCount(e.crafters) }
                end
            end
        end
    end
    table.sort(out, function(a, b)
        if (a.name ~= nil) ~= (b.name ~= nil) then return a.name ~= nil end
        if a.name and b.name and a.name ~= b.name then return a.name < b.name end
        return a.rid < b.rid
    end)
    return out
end

-- Nombre de recettes dont le nom correspond à la recherche, par artisan : { [nom] = n }
function Data.RecipeMatchesByCrafter(query, profFilter)
    query = ns.Fold(ns.Trim(query or ""))
    local counts = {}
    if query == "" then return counts end
    for _, e in ipairs(Data.Index().list) do
        if (not profFilter or e.prof == profFilter) and Matches(query, Data.RecipeName(e.rid)) then
            for _, c in ipairs(e.crafters) do counts[c.name] = (counts[c.name] or 0) + 1 end
        end
    end
    return counts
end

-- Vue « Artisans » : membres ayant au moins un métier publié.
-- La recherche porte sur le nom du membre, le nom du métier et le nom de ses recettes ;
-- matches = nombre de recettes correspondantes (affiché sous le nom).
function Data.SearchMembers(query, profFilter)
    local folded = ns.Fold(ns.Trim(query or ""))
    local out = {}
    if not ns.G then return out end
    local recipeHits = Data.RecipeMatchesByCrafter(folded, profFilter)
    for name, p in pairs(ns.G.profiles) do
        if type(p.p) == "table" and Data.InGuild(name) then
            local has = not profFilter or p.p[profFilter] ~= nil
            if has and next(p.p) then
                local hit = Matches(folded, ns.Short(name))
                if not hit then
                    for k, prof in pairs(p.p) do
                        if (not profFilter or k == profFilter) and (Matches(folded, Data.ProfName(k)) or Matches(folded, prof.n)) then hit = true break end
                    end
                end
                local matches = recipeHits[name]
                if hit or matches then out[#out + 1] = { name = name, profile = p, matches = matches } end
            end
        end
    end
    table.sort(out, function(a, b)
        local oa, ob = Data.IsOnline(a.name), Data.IsOnline(b.name)
        if oa ~= ob then return oa end
        return a.name < b.name
    end)
    return out
end

-- Métiers d'un membre, dans l'ordre habituel
function Data.MemberProfs(name)
    local p = ns.G and ns.G.profiles[name]
    local out = {}
    if not p or type(p.p) ~= "table" then return out end
    for k in pairs(p.p) do out[#out + 1] = { key = k, name = Data.ProfName(k) } end
    table.sort(out, function(a, b)
        local oa = Data.PROF[a.key] and Data.PROF[a.key].order or 99
        local ob = Data.PROF[b.key] and Data.PROF[b.key].order or 99
        if oa ~= ob then return oa < ob end
        return a.name < b.name
    end)
    return out
end

-- Recettes d'un membre, groupées par métier (pour la vue Artisans)
function Data.MemberRecipes(name, query, profFilter)
    query = ns.Fold(ns.Trim(query or ""))
    local p = ns.G and ns.G.profiles[name]
    local out = {}
    if not p or type(p.p) ~= "table" then return out end
    local keys = {}
    for k in pairs(p.p) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b)
        return ((Data.PROF[a] and Data.PROF[a].order) or 99) < ((Data.PROF[b] and Data.PROF[b].order) or 99)
    end)
    for _, k in ipairs(keys) do
        if not profFilter or profFilter == k then
            local prof = p.p[k]
            local rows = {}
            local rids = (k == Data.LOCK) and { Data.LOCK_RID } or ns.UnpackIDs(prof.r)
            local scanned = rids
            local gatherRids = Data.GATHER[k] and Data.GatherRids(k, prof.s) or {}
            if #gatherRids > 0 then
                rids = {}
                for _, rid in ipairs(gatherRids) do rids[#rids + 1] = rid end
                for _, rid in ipairs(scanned) do rids[#rids + 1] = rid end
            end
            for _, rid in ipairs(rids) do
                local nm = Data.RecipeName(rid)
                if query == "" or Matches(query, nm) or Matches(query, prof.n) then
                    rows[#rows + 1] = { kind = "recipe", rid = rid, prof = k, name = nm, crafter = name }
                end
            end
            local of = (k ~= Data.LOCK) and Data.ProfileCategories(prof, scanned) or nil
            local catName = function(cat)
                if cat == 0 then return L["Autres"] end
                return Data.LocalCategoryName(cat, type(prof.cn) == "table" and prof.cn[cat] or nil) or L["Autres"]
            end
            if #gatherRids > 0 then
                -- ressources de récolte : un sous-titre par groupe, avant les recettes éventuelles (fonte)
                of = of or {}
                local names = {}
                for _, rid in ipairs(gatherRids) do
                    local info = Data.GatherInfo(rid)
                    local gr = Data.GATHER_GROUPS[info.group]
                    of[rid] = gr.id
                    names[gr.id] = L[gr.name]
                end
                local base = catName
                catName = function(cat) return names[cat] or base(cat) end
            end
            if of then
                -- ordre du jeu, avec un sous-titre par catégorie
                local pos = {}
                for i, rid in ipairs(rids) do pos[rid] = i end
                table.sort(rows, function(a, b) return pos[a.rid] < pos[b.rid] end)
                local grouped, lastCat = {}, nil
                for _, r in ipairs(rows) do
                    local cat = of[r.rid] or 0
                    if cat ~= lastCat then
                        grouped[#grouped + 1] = { kind = "sub", text = catName(cat) }
                        lastCat = cat
                    end
                    grouped[#grouped + 1] = r
                end
                rows = grouped
            else
                table.sort(rows, function(a, b)
                    if (a.name ~= nil) ~= (b.name ~= nil) then return a.name ~= nil end
                    return (a.name or "") < (b.name or "")
                end)
            end
            if #rows > 0 then
                local nRec = 0
                for _, r in ipairs(rows) do if r.kind == "recipe" then nRec = nRec + 1 end end
                local detail = (k == Data.LOCK) and Data.SkillText({ s = prof.s, m = prof.m, e = prof.e, prof = k }) or (L["%d / %d · %d recettes"]):format(prof.s or 0, prof.m or 0, nRec)
                out[#out + 1] = { kind = "header", prof = k, text = ("%s  |cff9d9d9d%s|r"):format(Data.ProfName(k), detail) }
                for _, r in ipairs(rows) do out[#out + 1] = r end
            end
        end
    end
    return out
end

---------------------------------------------------------------------------
-- Sacs : piles disponibles et répartition dans les pièces jointes
---------------------------------------------------------------------------
function Data.BagStacks(itemID)
    local out = {}
    local last = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
    for bag = 0, last do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.itemID == itemID and not info.isLocked and not info.isBound then
                out[#out + 1] = { bag = bag, slot = slot, count = info.stackCount or 1 }
            end
        end
    end
    return out
end

-- Choisit les piles à joindre pour obtenir exactement `need` objets.
-- Piles entières d'abord (les plus grosses), puis une seule pile scindée pour le reste.
-- Renvoie la liste des prises, ou nil si les sacs n'en contiennent pas assez.
function Data.Allocate(stacks, need)
    local total = 0
    for _, s in ipairs(stacks) do total = total + s.count end
    if total < need then return nil end
    local sorted = {}
    for i, s in ipairs(stacks) do sorted[i] = s end
    table.sort(sorted, function(a, b) return a.count > b.count end)
    local picks, used, remaining = {}, {}, need
    for i, s in ipairs(sorted) do
        if remaining <= 0 then break end
        if s.count <= remaining then
            picks[#picks + 1] = { bag = s.bag, slot = s.slot, count = s.count, split = false }
            used[i] = true
            remaining = remaining - s.count
        end
    end
    if remaining > 0 then
        local best
        for i = #sorted, 1, -1 do
            if not used[i] and sorted[i].count > remaining then best = sorted[i] break end
        end
        if not best then return nil end
        picks[#picks + 1] = { bag = best.bag, slot = best.slot, count = remaining, split = true }
    end
    return picks
end

-- Découpe une liste de prises en courriers de `max` pièces jointes
function Data.SplitMails(picks, max)
    max = max or 12
    local mails = {}
    for i, p in ipairs(picks) do
        local m = math.floor((i - 1) / max) + 1
        mails[m] = mails[m] or {}
        table.insert(mails[m], p)
    end
    if #mails == 0 then mails[1] = {} end
    return mails
end
