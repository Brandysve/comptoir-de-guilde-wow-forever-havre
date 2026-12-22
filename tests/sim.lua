-- Banc d'essai hors jeu : plusieurs clients simulés qui s'échangent des messages d'addon.
local ADDON_DIR = arg[1] or "ComptoirDeGuilde"
local OLD_DIR = arg[2]   -- facultatif : version précédente, pour simuler un membre pas encore à jour
local FILES = { "Locales/Locales.lua", "Locales/enUS.lua", "Core.lua", "Serialize.lua", "Comm.lua", "Data.lua", "Scanner.lua", "Orders.lua", "Mail.lua",
    "RecipeData.lua", "ForeverData.lua", "Recipes.lua" }

local fails, passes = 0, 0
local function check(cond, msg)
    if cond then passes = passes + 1 else fails = fails + 1; print("ÉCHEC : " .. msg) end
end

---------------------------------------------------------------------------
-- Horloge virtuelle et planificateur
---------------------------------------------------------------------------
local now = 0
local timers = {}
local function schedule(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
local function advance(sec)
    local target = now + sec
    while true do
        table.sort(timers, function(a, b) return a.at < b.at end)
        local t = timers[1]
        if not t or t.at > target then break end
        table.remove(timers, 1)
        now = t.at
        t.fn()
    end
    now = target
end

---------------------------------------------------------------------------
-- Bus de guilde
---------------------------------------------------------------------------
local clients = {}
local sentCount = {}
local function deliver(from, prefix, text, channel)
    sentCount[from.short] = (sentCount[from.short] or 0) + 1
    for _, c in ipairs(clients) do
        if c ~= from and c.online then
            c.fire("CHAT_MSG_ADDON", prefix, text, channel, from.short)
        end
    end
end

local ITEMS = { [785] = "Mage royal", [2447] = "Pacifique", [2589] = "Étoffe de lin", [2996] = "Rouleau d'étoffe de lin", [2568] = "Robe de lin brune", [2320] = "Fil grossier" }

---------------------------------------------------------------------------
-- Création d'un client
---------------------------------------------------------------------------
local function newClient(short, opts)
    opts = opts or {}
    local c = { short = short, name = short .. "-Forever", online = true, prints = {}, savedDB = opts.db }
    local frames = {}
    local env = {}
    setmetatable(env, { __index = _G })
    env._G = env
    env.wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
    env.tinsert = table.insert
    env.time = function() return 1800000000 + math.floor(now) end
    env.GetServerTime = env.time
    env.GetTime = function() return now end
    env.CreateFrame = function()
        local f = { events = {}, scripts = {} }
        function f:RegisterEvent(e) self.events[e] = true end
        function f:SetScript(k, fn) self.scripts[k] = fn end
        frames[#frames + 1] = f
        return f
    end
    env.C_Timer = {
        After = function(d, fn) schedule(d, fn) end,
        NewTicker = function(d, fn)
            local tk = { cancelled = false }
            local function loop() if not tk.cancelled then fn() schedule(d, loop) end end
            schedule(d, loop)
            return tk
        end,
    }
    env.date = os.date
    env.geterrorhandler = function() return function(e)
        if tostring(e):find("de test") or tostring(e):find("autre erreur") then return end   -- erreurs volontaires
        print("ERREUR LUA (" .. short .. ") : " .. tostring(e)) fails = fails + 1
    end end
    env.DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) table.insert(c.prints, m) end }
    env.SLASH_ATELIERDEGUILDE1 = nil
    env.SlashCmdList = {}
    env.StaticPopupDialogs = {}
    env.RAID_CLASS_COLORS = {}
    env.PlaySound = function() end
    env.SOUNDKIT = {}
    env.InCombatLockdown = function() return false end
    env.IsInGuild = function() return true end
    env.GetGuildInfo = function() return opts.guild or "Les Kobolds" end
    env.GetNormalizedRealmName = function() return "" end
    env.UnitName = function(u) if u == "npc" then return "Fimble Finespindle" end return short end
    env.GetLocale = function() return opts.locale or "frFR" end
    env.UnitClass = function() return "Mage", opts.class or "MAGE" end
    env.Ambiguate = function(n) return (n:gsub("%-.*$", "")) end
    env.GetNumGuildMembers = function() return 7 end
    local roster = { "Alice Durand", "Bob Martin", "Carole Petit", "Unit Test", "Rémi Lame", "Vic Ombre", "Hélène Verte" }
    env.GetGuildRosterInfo = function(i)
        local first = roster[i]:match("^%S+")
        return roster[i], "", 0, 60, "Mage", "", "", "", true, 0, "MAGE", 0, 0, false, false, 0, "G-" .. first
    end
    env.UnitGUID = function(u) if u == "npc" then return "Creature-0-1-0-1-5127-0000ABCDEF" end return "G-" .. short end
    env.UnitFactionGroup = function(u) if u == "npc" then return "Alliance" end return opts.faction or "Alliance" end
    -- Maître de Couture (API classique des maîtres) : opts.trainer = { { nom, type, compétence, coût, sort }, … }
    if opts.trainer then
        local T = opts.trainer
        local filters = { available = 1, unavailable = 0, used = 0 }
        local function visible() local out = {} for _, t in ipairs(T) do if filters[t[2]] == 1 then out[#out + 1] = t end end return out end
        env.IsTradeskillTrainer = function() return true end
        env.GetNumTrainerServices = function() return #visible() end
        env.GetTrainerServiceInfo = function(i) local t = visible()[i] return t[1], t[2] end
        env.GetTrainerServiceCost = function(i) return visible()[i][4], visible()[i][6] or false end
        env.GetTrainerServiceSkillReq = function(i) return "Couture", visible()[i][3], true end
        env.GetTrainerServiceIcon = function() return 136249 end
        env.GetTrainerServiceTypeFilter = function(t) return filters[t] == 1 end
        env.SetTrainerServiceTypeFilter = function(t, v) filters[t] = v end
        env.C_TooltipInfo = { GetTrainerService = function(i) return { id = visible()[i][5] } end }
        c.trainerFilters = filters
    end
    env.C_GuildInfo = { GuildRoster = function() schedule(0.5, function() c.fire("GUILD_ROSTER_UPDATE") end) end }
    env.C_ChatInfo = {
        RegisterAddonMessagePrefix = function() end,
        SendAddonMessage = function(prefix, text, channel)
            assert(#text <= 255, "message trop long : " .. #text)
            if c.online then deliver(c, prefix, text, channel) end
            return 0
        end,
    }
    env.C_Item = {
        GetItemNameByID = function(id) return ITEMS[id] end,
        RequestLoadItemDataByID = function() end,
        GetItemIconByID = function() return 134400 end,
        GetItemQualityByID = function() return 1 end,
        GetItemCount = function(id) return (opts.bags or {})[id] or 0 end,
    }
    local stacks = {}
    for id, n in pairs(opts.bags or {}) do stacks[#stacks + 1] = { itemID = id, stackCount = n } end
    env.NUM_BAG_SLOTS = 4
    env.C_Container = {
        GetContainerNumSlots = function(bag) return bag == 0 and 16 or 0 end,
        GetContainerItemInfo = function(bag, slot) return bag == 0 and stacks[slot] or nil end,
    }
    env.Enum = { CraftingReagentType = { Basic = 1 }, SendAddonMessageResult = { Success = 0 } }
    -- Métiers : seul un artisan « connaît » les recettes via l'API ; les autres doivent les demander
    local recipes = opts.recipes or {}
    env.C_TradeSkillUI = {
        IsTradeSkillReady = function() return true end,
        IsTradeSkillLinked = function() return false end,
        IsTradeSkillGuild = function() return false end,
        GetBaseProfessionInfo = function() local pr = opts.prof or { 197, "Couture" } return { professionID = pr[1], professionName = pr[2] } end,
        GetAllRecipeIDs = function() local t = {} for id in pairs(recipes) do t[#t + 1] = id end return t end,
        GetRecipeInfo = function(id) return recipes[id] and { learned = true, categoryID = recipes[id].cat } or nil end,
        -- catégories du jeu : 10 « Armure » contient 11 « Robes » ; 20 « Tissu » (renvoyées en plusieurs valeurs)
        GetCategories = function() return 10, 20 end,
        GetSubCategories = function(id) if id == 10 then return 11 end end,
        GetCategoryInfo = function(id) return ({ [10] = { name = "Armure" }, [11] = { name = "Robes" }, [20] = { name = "Tissu" } })[id] end,
        GetRecipeSchematic = function(id)
            local r = recipes[id]
            if not r then return nil end
            local slots = {}
            for _, g in ipairs(r.reag) do
                slots[#slots + 1] = { reagentType = 1, quantityRequired = g[2], reagents = { { itemID = g[1] } } }
            end
            return { name = r.name, outputItemID = r.out, quantityMin = 1, reagentSlotSchematics = slots }
        end,
    }
    env.GetProfessions = function() if opts.recipes or opts.gather then return 1 end return nil end
    env.UnitLevel = function() return opts.level or 60 end
    if opts.lockSkill then
        -- WoW Forever : onglet Compétences exposé par C_SkillInfo
        local lines = {
            { name = "Compétences de classe", isHeader = true, rank = 0, maxRank = 0, skillID = 0 },
            { name = "Crochetage", isHeader = false, rank = opts.lockSkill, maxRank = 300, skillID = 633 },
        }
        env.C_SkillInfo = {
            GetNumSkillLines = function() return #lines end,
            GetSkillLineInfo = function(i) return lines[i] end,
            GetSkillLineInfoByID = function(id) for _, l in ipairs(lines) do if l.skillID == id then return l end end end,
        }
        c.setLock = function(v) lines[2].rank = v end
    end
    env.IsPlayerSpell = function(id) return opts.class == "ROGUE" and id == 1804 end
    env.GetProfessionInfo = function()
        if opts.gather then return opts.gather.name, 136246, opts.gather.skill, 300, 0, 0, opts.gather.line end
        if opts.prof then return opts.prof[2], 136249, 150, 300, 0, 0, opts.prof[1] end
        return "Couture", 136249, 150, 300, 0, 0, 197
    end

    env.AtelierDeGuildeDB = opts.db
    local ns = {}
    for _, file in ipairs(FILES) do
        local chunk, err = loadfile((opts.dir or ADDON_DIR) .. "/" .. file)
        -- un fichier absent d'une ancienne version est simplement sauté
        if chunk or not (opts.dir and tostring(err):find("No such file")) then
            assert(chunk, err)
            setfenv(chunk, env)
            chunk("ComptoirDeGuilde", ns)
        end
    end
    c.ns, c.env = ns, env
    c.fire = function(event, ...)
        for _, f in ipairs(frames) do
            if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
        end
    end
    c.login = function()
        c.fire("ADDON_LOADED", "ComptoirDeGuilde")
        c.fire("PLAYER_LOGIN")
    end
    clients[#clients + 1] = c
    return c
end

---------------------------------------------------------------------------
-- 1. Tests unitaires des fonctions pures
---------------------------------------------------------------------------
local U = newClient("Unit")
U.online = false
local ns = U.ns
check(ns.ToB36(0) == "0" and ns.FromB36(ns.ToB36(1800000123)) == 1800000123, "base 36 aller-retour")
check(ns.Fold("Épée Œuf Ça") == "epee oeuf ca", "repli des accents : " .. ns.Fold("Épée Œuf Ça"))
local packed = ns.PackReagents({ { 2589, 3 }, { 2320, 1 } })
local un = ns.UnpackReagents(packed)
check(#un == 2 and un[1][1] == 2589 and un[1][2] == 3 and un[2][1] == 2320, "composants aller-retour")
local sample = { n = "Élodie-Forever", v = 1800000000, p = { [197] = { n = "Couture", s = 150, m = 300, r = "a1,b2" } },
    note = "pipe | caret ^ tilde ~ \n fin", flag = true, neg = -5, frac = 0.25 }
local back = ns.Ser.Decode(ns.Ser.Encode(sample))
check(back and back.n == sample.n and back.v == sample.v and back.p[197].n == "Couture" and back.note == sample.note
    and back.flag == true and back.neg == -5 and back.frac == 0.25, "sérialisation aller-retour")
check(ns.Ser.Decode("^T^Sa") == nil, "message tronqué rejeté")
-- découpage sans couper un caractère UTF-8
local long = string.rep("é", 400) .. "fin"
local parts = ns.Ser.Split(long)
local asm = ns.Ser.NewAssembler()
local out
for _, p in ipairs(parts) do
    check(#p <= 250, "morceau trop long")
    local b = p:byte(2)
    check(not (b and b >= 128 and b < 192), "morceau qui commence au milieu d'un caractère")
    out = asm("x", p) or out
end
check(out == long, "réassemblage du texte découpé")
-- répartition des piles
local A = ns.Data.Allocate
local picks = A({ { bag = 0, slot = 1, count = 20 }, { bag = 0, slot = 2, count = 20 }, { bag = 0, slot = 3, count = 5 } }, 23)
local total, splits = 0, 0
for _, p in ipairs(picks) do total = total + p.count if p.split then splits = splits + 1 end end
check(total == 23 and #picks == 2 and splits == 1, "répartition 23 sur 20/20/5")
check(A({ { bag = 0, slot = 1, count = 4 } }, 5) == nil, "répartition impossible détectée")
local exact = A({ { bag = 0, slot = 1, count = 7 }, { bag = 1, slot = 1, count = 5 } }, 5)
check(#exact == 1 and not exact[1].split and exact[1].count == 5, "pile exacte préférée")
local many = {}
for i = 1, 30 do many[i] = { bag = 0, slot = i } end
local mails = ns.Data.SplitMails(many, 12)
check(#mails == 3 and #mails[1] == 12 and #mails[3] == 6, "découpage en courriers de 12 pièces jointes")
check(ns.Orders.ParseSubject("[Comptoir] #AB2CD Robe de lin x2") == "AB2CD", "lecture de l'objet du courrier")
check(ns.Orders.ParseSubject("[Atelier] #XY3ZW Robe") == "XY3ZW", "anciens courriers [Atelier] toujours reconnus")

---------------------------------------------------------------------------
-- 2. Scénario de guilde
---------------------------------------------------------------------------
local RECIPES = {
    [2385] = { name = "Robe de lin brune", out = 2568, reag = { { 2996, 3 }, { 2320, 1 } }, cat = 11 },
    [2963] = { name = "Rouleau d'étoffe de lin", out = 2996, reag = { { 2589, 2 } }, cat = 20 },
}
local alice = newClient("Alice Durand", { recipes = RECIPES, class = "PRIEST" })
local bob = newClient("Bob", { bags = { [2996] = 6, [2320] = 2 } })
alice.login(); bob.login()
advance(20)
bob.fire("GUILD_ROSTER_UPDATE")
advance(2)
check(bob.ns.Data.rosterCount == 7 and bob.ns.me == "Bob Martin", "nom complet du joueur trouvé dans la liste de guilde (" .. tostring(bob.ns.me) .. ")")
check(bob.ns.Data.InGuild("Alice Durand") and bob.ns.Data.Canon("Alice") == "Alice Durand" and bob.ns.Data.Canon("Alice-Royaume") == "Alice Durand", "prénom seul résolu en nom complet")
check(bob.ns.MailName("Alice Durand") == "Alice Durand", "le courrier utilise le nom complet")

-- Alice ouvre sa fenêtre de Couture : scan et publication
alice.fire("TRADE_SKILL_SHOW")
advance(30)
local ap = bob.ns.G and bob.ns.G.profiles["Alice Durand"]
check(ap ~= nil and ap.p[197] and ap.p[197].n == "Couture", "Bob reçoit le profil d'Alice")
local n = ap and #bob.ns.UnpackIDs(ap.p[197].r) or 0
check(n == 2, "le profil contient 2 recettes (" .. n .. ")")

-- Bob ne sait pas résoudre les recettes localement : il les demande à la guilde
bob.ns.Data.RecipeName(2385)
bob.ns.Data.RecipeName(2963)
advance(30)
check(bob.ns.db.recipes[2385] and bob.ns.db.recipes[2385].o == 2568, "Bob a reçu le détail de la recette par la guilde")
check(bob.ns.Data.RecipeName(2385) == "Robe de lin brune", "nom de recette résolu par l'objet produit")
local found = bob.ns.Data.SearchRecipes("robe", nil)
check(#found == 1 and found[1].rid == 2385, "recherche « robe » dans le catalogue")
found = bob.ns.Data.SearchRecipes("ETOFFE", nil)
check(#found == 1 and found[1].rid == 2963, "recherche insensible à la casse et aux accents")
found = bob.ns.Data.SearchRecipes("alice", nil)
check(#found == 2, "recherche par nom d'artisan")

-- Carole arrive plus tard : elle récupère le profil d'Alice, sans doublon d'envoi
local before = sentCount["Bob"] or 0
local carole = newClient("Carole")
carole.login()
advance(60)
check(carole.ns.G.profiles["Alice Durand"] ~= nil, "Carole récupère le profil d'Alice à sa connexion")
check((sentCount["Bob"] or 0) - before <= 2, "Bob n'a pas renvoyé un profil déjà diffusé (" .. ((sentCount["Bob"] or 0) - before) .. " messages)")

-- Bob commande une robe à Alice (le courrier est simulé comme envoyé)
local d = bob.ns.Orders.NewDraft(2385, "Alice Durand", 2, 5000, "pas pressé", { { 2996, 6 }, { 2320, 2 } })
local o = bob.ns.Orders.CreateFromDraft(d)
advance(10)
local ao = alice.ns.G.orders[o.id]
check(ao ~= nil and ao.s == "sent" and ao.q == 2 and ao.m == 5000 and ao.n == "pas pressé", "Alice reçoit la commande")
local notified = false
for _, m in ipairs(alice.prints) do if m:find("Nouvelle commande", 1, true) then notified = true end end
check(notified, "Alice est prévenue dans le chat")
check(alice.ns.Orders.IncomingActive() == 1, "compteur de commandes à fabriquer")
check(#bob.ns.MyDrafts() == 0, "le brouillon disparaît une fois la commande envoyée")
check(alice.ns.Orders.UnseenCount("t") == 1, "nouvelle commande signalée comme non consultée chez l'artisan")
check(bob.ns.Orders.UnseenCount() == 0, "le client ne voit pas sa propre commande comme une nouveauté")
alice.ns.Orders.MarkSeen(ao)
check(alice.ns.Orders.UnseenCount() == 0, "la nouveauté disparaît une fois la commande consultée")
check(bob.ns.Orders.Subject(bob.ns.G.orders[o.id]):find("^%[Comptoir%] #") ~= nil, "objet du courrier en [Comptoir]")

check(not bob.ns.Orders.Can(bob.ns.G.orders[o.id], "accepted"), "le client ne peut pas accepter sa propre commande")
alice.ns.Orders.SetStatus(ao, "accepted")
advance(10)
check(bob.ns.G.orders[o.id].s == "accepted", "Bob voit la commande acceptée")
check(bob.ns.Orders.UnseenCount("f") == 1, "acceptation signalée comme nouveauté chez le client")
check(alice.ns.Orders.UnseenCount() == 0, "l'artisan ne voit pas sa propre action comme une nouveauté")
alice.ns.Orders.SetStatus(ao, "delivered")
advance(10)
check(bob.ns.G.orders[o.id].s == "delivered", "Bob voit la commande livrée")
bob.ns.Orders.SetStatus(bob.ns.G.orders[o.id], "done")
advance(10)
check(alice.ns.G.orders[o.id].s == "done", "Alice voit la commande terminée")

-- Commande passée pendant qu'Alice est hors ligne
alice.online = false
local d2 = bob.ns.Orders.NewDraft(2963, "Alice Durand", 1, 0, "", {})
local o2 = bob.ns.Orders.CreateFromDraft(d2)
advance(10)
check(alice.ns.G.orders[o2.id] == nil, "Alice hors ligne ne reçoit rien")
-- Alice se reconnecte (même sauvegarde)
alice.online = true
local savedDB = alice.env.AtelierDeGuildeDB
alice.online = false
local alice2 = newClient("Alice Durand", { recipes = RECIPES, class = "PRIEST", db = savedDB })
alice2.login()
advance(60)
check(alice2.ns.G.orders[o2.id] ~= nil and alice2.ns.G.orders[o2.id].s == "sent", "Alice reçoit à sa connexion la commande passée en son absence")
check(alice2.ns.G.orders[o.id] ~= nil, "Alice garde l'historique après reconnexion")

-- Catégories des métiers, comme dans la fenêtre du jeu
local ap = alice.ns.G.profiles["Alice Durand"].p[197]
check(ap.rc ~= nil and ap.cn and ap.cn[11] == "Robes" and ap.cn[20] == "Tissu", "l'artisane publie les catégories de ses recettes")
check(alice.ns.UnpackIDs(ap.r)[1] == 2385, "recettes publiées dans l'ordre du jeu (Robes avant Tissu)")
local cl = bob.ns.Data.CategoryList(197)
check(#cl == 2 and cl[1].name == "Robes" and cl[2].name == "Tissu", "liste des catégories dans l'ordre du jeu")
local g = bob.ns.Data.GroupByCategory(bob.ns.Data.SearchRecipes("", 197), 197, nil, nil)
check(#g == 4 and g[1].kind == "cat" and g[1].text == "Robes" and g[2].rid == 2385 and g[3].text == "Tissu" and g[4].rid == 2963,
    "catalogue rangé par catégorie avec un titre par groupe")
g = bob.ns.Data.GroupByCategory(bob.ns.Data.SearchRecipes("", 197), 197, { [11] = true }, nil)
check(#g == 3 and g[1].collapsed and g[2].text == "Tissu", "un groupe replié cache ses recettes")
g = bob.ns.Data.GroupByCategory(bob.ns.Data.SearchRecipes("", 197), 197, nil, 20)
check(#g == 2 and g[1].text == "Tissu" and g[2].rid == 2963, "menu : une seule catégorie affichée")
g = bob.ns.Data.GroupByCategory(bob.ns.Data.SearchRecipes("robe", 197), 197, nil, nil)
check(#g == 2 and g[2].rid == 2385, "la recherche fonctionne à l'intérieur des catégories")
-- Vue Artisans : la recherche porte aussi sur les recettes
local sm = bob.ns.Data.SearchMembers("robe", 197)
check(#sm == 1 and sm[1].name == "Alice Durand" and sm[1].matches == 1, "vue Artisans : « robe » trouve la couturière, 1 recette")
sm = bob.ns.Data.SearchMembers("alice", nil)
check(#sm >= 1 and sm[1].name == "Alice Durand" and sm[1].matches == nil, "vue Artisans : recherche par nom de membre, sans compteur")
sm = bob.ns.Data.SearchMembers("xyzzy", 197)
check(#sm == 0, "vue Artisans : aucune correspondance")
local ar = bob.ns.Data.SearchRecipes("", 197, "Alice Durand")
check(#ar == 2, "page d'artisan : ses 2 recettes de couture")
check(#bob.ns.Data.SearchRecipes("alice", 197, "Alice Durand") == 0, "page d'artisan : la recherche ne porte que sur les recettes")
local mp = bob.ns.Data.MemberProfs("Alice Durand")
check(#mp == 1 and mp[1].key == 197, "métiers d'un artisan")
local mrc = bob.ns.Data.MemberRecipes("Alice Durand", "", 197)
check(mrc[2] and mrc[2].kind == "sub" and mrc[2].text == "Robes" and mrc[3].rid == 2385, "vue Artisans : sous-titres de catégorie")

-- Récolte : une herboriste (compétence 150) publie sans fenêtre de métier, on lui commande des herbes
local helene = newClient("Hélène", { gather = { line = 182, name = "Herboristerie", skill = 150 }, bags = { [785] = 40 } })
helene.login()
advance(60)
check(helene.ns.G.profiles["Hélène Verte"] and helene.ns.G.profiles["Hélène Verte"].p[182] ~= nil, "l'herboriste est publiée sans ouvrir de fenêtre")
local D = bob.ns.Data
local mageroyal = D.GatherRid(785)
check(D.Index().byRecipe[mageroyal] ~= nil and D.Index().byRecipe[mageroyal].crafters[1].name == "Hélène Verte", "le Mage royal (compétence 50) est commandable chez l'herboriste")
check(D.Index().byRecipe[D.GatherRid(3358)] == nil, "une herbe hors de portée (185) n'est pas proposée à une herboriste 150")
local hl = D.SearchRecipes("", 182)
local hasSwift = false
for _, it in ipairs(hl) do if it.rid == D.GatherRid(2452) then hasSwift = true end end
check(hasSwift, "le Chardon-agile (bonus, 50) est proposé")
local hereG = D.GroupByCategory(hl, 182, nil, nil)
check(hereG[2].rid == D.GatherRid(2447) and hereG[3].rid == D.GatherRid(765), "herbes dans l'ordre de la table (compétence croissante)")
local hc2 = D.CategoryList(182)
check(#hc2 == 2 and hc2[1].name == "Herbes" and hc2[2].name == "Graines", "groupes « Herbes » puis « Graines »")
local lichen, rosecap = false, false
for _, it in ipairs(hl) do
    if it.rid == D.GatherRid(249399) then lichen = true end
    if it.rid == D.GatherRid(249424) then rosecap = true end
end
check(lichen and rosecap, "récoltes secondaires de Forever proposées (Frilled Lichen, Rosecap à 150)")
check(D.GatherInfo(D.GatherRid(249274)).req == 230 and D.GatherInfo(D.GatherRid(19726)).req == 300, "Stranglevine (230) et Vignesang (300) présents")
check(D.GatherInfo(D.GatherRid(248823)).req == 300 and D.GatherInfo(D.GatherRid(248822)) ~= nil, "nouveautés de Forever présentes (Hantefeuille, Lotus mortifère)")
check(D.Recipe(mageroyal).o == 785 and #D.Reagents(mageroyal) == 0, "la ressource se commande comme un objet, sans composants")
check(D.RecipeName(mageroyal) == "Mage royal", "nom de la ressource")
local hc = D.CategoryList(182)
check(hc[1].name == "Herbes", "groupe « Herbes » en premier dans le Catalogue")
local hm = D.MemberRecipes("Hélène Verte", "", 182)
check(hm[2] and hm[2].kind == "sub" and hm[2].text == "Herbes", "vue Artisans : sous-titre « Herbes »")
local dG = bob.ns.Orders.NewDraft(mageroyal, "Hélène Verte", 20, 5000, "", {})
check(bob.ns.Orders.Body(dG):find("Ressource : Mage royal") ~= nil, "le courrier parle de ressource")
local oG = bob.ns.Orders.CreateFromDraft(dG)
advance(10)
local hoG = helene.ns.G.orders[oG.id]
check(hoG ~= nil and hoG.q == 20 and helene.ns.Orders.ItemLabel(hoG) == "Mage royal x20", "l'herboriste reçoit la commande de 20 Mage royal")
check(helene.ns.Orders.SetStatus(hoG, "accepted"), "l'herboriste accepte la commande de récolte")
local rG = helene.ns.Data.Recipe(hoG.r)
check(rG.o == 785 and (hoG.q * rG.q) == 20, "la livraison joindra 20 Mage royal")

-- Crochetage : un voleur avec la compétence chiffrée, un autre sans (estimée d'après le niveau)
local remi = newClient("Rémi", { class = "ROGUE", lockSkill = 175 })
local vic = newClient("Vic", { class = "ROGUE", level = 40 })
remi.login(); vic.login()
advance(60)
local lockE = bob.ns.Data.Index().byRecipe[bob.ns.Data.LOCK_RID]
check(lockE ~= nil and #lockE.crafters == 2, "entrée « Ouvrir un coffre » avec les deux voleurs")
local byName = {}
for _, c in ipairs(lockE and bob.ns.Data.SortedCrafters(lockE) or {}) do byName[c.name] = c end
check(byName["Rémi Lame"] and byName["Rémi Lame"].skill == 175 and byName["Rémi Lame"].max == 300, "compétence lue via C_SkillInfo (onglet Compétences de Forever)")
check(byName["Vic Ombre"] and byName["Vic Ombre"].skill == nil, "sans compétence fournie par le jeu : aucun chiffre inventé")
check(bob.ns.Data.SkillText(byName["Vic Ombre"] or {}) == "Sait crocheter", "affichage « Sait crocheter » sans chiffre")
check(bob.ns.Data.SkillText({ s = 200, m = 300, e = true, prof = 633 }) == "Sait crocheter", "ancienne valeur estimée (0.1.x) : plus affichée comme un chiffre")
check(bob.ns.Data.SkillText(byName["Rémi Lame"] or {}) == "175 / 300", "affichage 175 / 300")
local first = lockE and bob.ns.Data.SortedCrafters(lockE)[1]
check(first and first.name == "Rémi Lame", "voleurs triés : compétence connue avant inconnue")
-- progression : la compétence relue est republiée
remi.setLock(182)
remi.ns.Scanner.ScanLockpicking()
advance(60)
local remiP = bob.ns.G.profiles["Rémi Lame"]
check(remiP and remiP.p[633] and remiP.p[633].s == 182, "progression du crochetage republiée (182)")
local hits = bob.ns.Data.SearchRecipes("coffre", nil)
check(#hits == 1 and hits[1].rid == bob.ns.Data.LOCK_RID, "recherche « coffre » trouve le crochetage")
check(bob.ns.Data.Recipe(bob.ns.Data.LOCK_RID) == nil, "le crochetage n'est jamais demandé comme recette")
local mr = bob.ns.Data.MemberRecipes("Rémi Lame", "", nil)
check(#mr == 2 and mr[2].rid == bob.ns.Data.LOCK_RID, "vue Artisans : le voleur a une ligne Crochetage")
check(bob.ns.Data.ProfIcon(633):find("MoonKey") ~= nil, "icône du crochetage")
check(alice.ns.G.profiles["Alice Durand"].p[633] == nil, "pas de crochetage pour une prêtresse")

-- Nettoyage de connexion : le Crochetage reste, les Poisons (plus partagés depuis 0.2.2) partent
-- (sur Alice, qui a un vrai métier : sinon le nettoyage ne s'exécute pas)
local ap2 = alice.ns.G.profiles["Alice Durand"]
ap2.p[40] = { n = "Poisons", s = 230, m = 300, r = "1" }
ap2.p[633] = { n = "Crochetage", s = 100, m = 300, r = "" }
ap2.p[164] = { n = "Forge", s = 10, m = 75, r = "1" }   -- métier abandonné : doit partir
alice.ns.Scanner.Prune()
check(ap2.p[40] == nil, "les Poisons sont retirés du profil au nettoyage")
check(ap2.p[633] ~= nil, "le Crochetage reste dans le profil après le nettoyage")
check(ap2.p[164] == nil, "un métier abandonné est bien retiré au nettoyage")
check(ap2.p[197] ~= nil, "le métier actuel (Couture) est conservé")
ap2.p[40], ap2.p[633] = nil, nil

-- Icônes de métier : celle du jeu en priorité, puis le tableau (Pêche, Dépeçage), jamais le point d'interrogation
check(bob.ns.Data.ProfIcon(197) == 136249, "icône de Couture fournie par le jeu via le profil")
check(bob.ns.Data.ProfIcon(356):find("Trade_Fishing") ~= nil, "icône de Pêche")
check(bob.ns.Data.ProfIcon(393):find("Pelt") ~= nil, "icône de Dépeçage")

-- Données d'une ancienne version enregistrées sous un prénom seul
bob.ns.G.profiles["Carole"] = { v = 5, c = "MAGE", p = { [185] = { n = "Cuisine", s = 10, m = 75, r = "1" } } }
bob.fire("GUILD_ROSTER_UPDATE")
advance(2)
check(bob.ns.G.profiles["Carole"] == nil and bob.ns.G.profiles["Carole Petit"] ~= nil, "profil « Carole » renommé en « Carole Petit »")
check(alice2.ns.me == "Alice Durand", "nom complet retrouvé après reconnexion")

-- Journal : erreurs et infos techniques hors du chat, notifications désactivables
local nPrints = #carole.prints
carole.ns.Error("erreur de test")
carole.ns.Info("info technique de test")
check(#carole.prints == nPrints, "erreurs et infos techniques absentes du chat par défaut")
local found = 0
for _, e in ipairs(carole.ns.db.log) do if e.m == "erreur de test" or e.m == "info technique de test" then found = found + 1 end end
check(found == 2, "erreurs et infos techniques écrites dans le journal")
carole.ns.db.settings.notify = false
carole.ns.Notify("notification de test")
check(#carole.prints == nPrints, "notifications coupées quand l'option est désactivée")
carole.ns.db.settings.verbose = true
carole.ns.Error("autre erreur")
check(#carole.prints == nPrints + 1, "mode verbeux : erreur affichée dans le chat")
for i = 1, 350 do carole.ns.Info("ligne " .. i) end
check(#carole.ns.db.log == 300, "journal limité à 300 lignes")

-- Nom d'un enchantement reçu d'un membre anglais : affiché dans la langue de notre client
bob.ns.db.recipes[13746] = { o = 0, q = 1, n = "Enchant Cloak - Greater Defense", g = "", k = 333 }
bob.env.C_Spell = { GetSpellName = function(id) if id == 13746 then return "Ench. de cape (Défense supérieure)" end end }
bob.ns.Data.ClearNameCache()
check(bob.ns.Data.RecipeName(13746) == "Ench. de cape (Défense supérieure)", "enchantement affiché dans la langue du client, pas celle de l'artisan")
bob.env.C_Spell = nil
bob.ns.Data.ClearNameCache()
check(bob.ns.Data.RecipeName(13746) == "Enchant Cloak - Greater Defense", "nom reçu utilisé en dernier recours")
bob.ns.Data.ClearNameCache()
-- Nom de métier publié en anglais par un artisan : affiché dans la langue du client
bob.ns.G.profiles["Zed Test"] = { v = 1, c = "MAGE", p = { [202] = { n = "Engineering", s = 50, m = 75, r = "" } } }
bob.ns.Data.Invalidate()
bob.env.C_TradeSkillUI.GetProfessionInfoBySkillLineID = function(k) if k == 202 then return { professionName = "Ingénierie" } end end
check(bob.ns.Data.ProfName(202) == "Ingénierie", "nom de métier dans la langue du client")
bob.ns.G.profiles["Zed Test"] = nil
bob.ns.Data.Invalidate()

-- Joueur au client anglais dans la même guilde
local una = newClient("Unit", { locale = "enUS", bags = { [2589] = 10 } })
una.login()
advance(60)
check(una.ns.Orders.STATUS.sent.label == "Sent" and una.ns.Orders.STATUS.delivered.label == "Delivered", "statuts traduits en anglais")
check(alice.ns.Orders.STATUS.sent.label == "Envoyée", "statuts en français pour un client français")
check(una.ns.Ago(una.ns.Now() - 7200) == "2 h ago", "durées en anglais")
check(una.ns.Data.RecipeName(una.ns.Data.LOCK_RID) == "Open a lockbox (lockpicking)", "entrée crochetage en anglais")
check(#una.ns.Data.SearchRecipes("lockbox", nil) == 1, "recherche en anglais")
local dE = una.ns.Orders.NewDraft(2963, "Alice Durand", 1, 0, "no rush", { { 2589, 2 } })
check(una.ns.Orders.Body(dE):find("Order placed with") ~= nil and una.ns.Orders.Body(dE):find("Note: no rush") ~= nil, "message du courrier en anglais")
check(una.ns.Orders.Subject(dE):find("^%[Comptoir%] #") ~= nil, "objet du courrier identique quelle que soit la langue")
local oE = una.ns.Orders.CreateFromDraft(dE)
advance(10)
check(alice2.ns.G.orders[oE.id] ~= nil, "une commande passée en anglais arrive chez une artisane française")
local seenFr = false
for _, m in ipairs(alice2.prints) do if m:find("Nouvelle commande de", 1, true) and m:find("Unit") then seenFr = true end end
check(seenFr, "l'artisane française est prévenue en français")
alice2.ns.Orders.SetStatus(alice2.ns.G.orders[oE.id], "accepted")
advance(10)
local seenEn = false
for _, m in ipairs(una.prints) do if m:find("accepted your order", 1, true) then seenEn = true end end
check(seenEn, "le client anglais est prévenu en anglais")

-- Apparence : neutre pour une guilde quelconque, emblème pour le Havre des Cimes
check(bob.ns.Brand() == nil, "apparence neutre pour une autre guilde")
local havre = newClient("Hugo", { guild = "Le Havre des Cimes" })
havre.login()
advance(20)
local br = havre.ns.Brand()
check(br ~= nil and br.minimap:find("HavreDesCimes_Minimap") ~= nil and br.logo:find("HavreDesCimes_Logo") ~= nil, "emblème réservé au Havre des Cimes")
havre.online = false

-- Un message d'un autre protocole est ignoré
local okBefore = fails
carole.fire("CHAT_MSG_ADDON", "AtelierG", "AP9^T^E", "GUILD", "Zed-Forever")
check(fails == okBefore, "message d'une autre version ignoré sans erreur")


---------------------------------------------------------------------------
-- 3. Fumée de l'interface : faux moteur de frames qui exécute build/update
---------------------------------------------------------------------------
local function UISmoke(c)
    local env, ns = c.env, c.ns
    local newMock
    local RET = {
        GetText = function(obj) return rawget(obj, "_text") or "" end, GetHeight = function() return 400 end, GetWidth = function() return 300 end,
        IsShown = function() return true end, IsEnabled = function() return true end, GetChecked = function() return false end,
        GetCenter = function() return 0, 0 end, GetEffectiveScale = function() return 1 end, GetName = function() return "Mock" end,
        GetStringWidth = function() return 80 end, GetFrameLevel = function() return 5 end, GetAlpha = function() return 1 end,
        GetTop = function() return 500 end, GetBottom = function() return 460 end, GetFrameStrata = function() return "MEDIUM" end,
    }
    local function member(key)
        local m = newMock()
        getmetatable(m).__call = function(_, obj, ...)
            if RET[key] then return RET[key](obj) end
            if key == "SetText" and type(obj) == "table" then rawset(obj, "_text", (...)) end
            -- comme le jeu : pas de SetTexCoord sur une texture masquée
            if (key == "SetMask" or key == "AddMaskTexture") and type(obj) == "table" then rawset(obj, "_masked", true) end
            if key == "RemoveMaskTexture" and type(obj) == "table" then rawset(obj, "_masked", nil) end
            if key == "SetTexCoord" and type(obj) == "table" and rawget(obj, "_masked") then
                error("Texture:SetTextCoord(): Cannot set tex coords when texture has mask.")
            end
            if key == "SetDataProvider" and obj.view then
                obj.rows = {}
                for _, item in ipairs(...) do
                    local row = newMock()
                    obj.rows[#obj.rows + 1] = row
                    obj.view.init(row, item)
                end
                return
            end
            if key == "ForEachFrame" then
                local fn = ...
                for _, row in ipairs(obj.rows or {}) do fn(row) end
                return
            end
            if key == "SetElementInitializer" then local _, init = ... obj.init = init return end
            if key == "SetScript" or key == "HookScript" then
                local name, fn = ...
                obj.scripts = obj.scripts or {}
                obj.scripts[name] = fn
                return
            end
            return newMock()
        end
        return m
    end
    newMock = function()
        local o = {}
        return setmetatable(o, { __index = function(t, k)
            -- Comme dans le jeu : les méthodes et sous-cadres (Majuscule) existent, un champ absent vaut nil
            if type(k) == "string" and k:match("^%l") then return nil end
            local m = member(k)
            rawset(t, k, m)
            return m
        end })
    end
    env.CreateFrame = function() return newMock() end
    env.UIParent = newMock()
    env.MailFrame = newMock()
    env.Minimap = newMock()
    env.GameTooltip = newMock()
    env.GameTooltip_Hide = function() end
    env.UISpecialFrames = {}
    env.ITEM_QUALITY_COLORS = { [1] = { r = 1, g = 1, b = 1 } }
    env.GetMoney = function() return 1000000 end
    env.GetMoneyString = function(v) return tostring(v) .. "c" end
    env.GameFontNormal, env.GameFontHighlight = {}, {}
    env.PanelTemplates_SetNumTabs = function() end
    env.PanelTemplates_SetTab = function() end
    env.PanelTemplates_TabResize = function() end
    env.CreateScrollBoxListLinearView = function() return newMock() end
    env.CreateDataProvider = function(items) return items end
    env.ScrollUtil = { InitScrollBoxListWithScrollBar = function(box, bar, view) box.view = view end }
    env.StaticPopup_Show = function() end
    env.ATTACHMENTS_MAX_SEND = 12
    env.GetProfessions = env.GetProfessions
    for _, file in ipairs({ "UI/Widgets.lua", "UI/MainFrame.lua", "UI/Catalog.lua", "UI/Composer.lua", "UI/OrdersTab.lua", "UI/ProfessionsTab.lua", "UI/MailPanel.lua", "UI/Journal.lua", "UI/Minimap.lua", "UI/RecipeBook.lua" }) do
        local chunk = assert(loadfile(ADDON_DIR .. "/" .. file))
        setfenv(chunk, env)
        chunk("ComptoirDeGuilde", ns)
    end
    local function try(label, fn)
        local ok, err = pcall(fn)
        check(ok, label .. " : " .. tostring(err))
    end
    try("ouverture de la fenêtre", function() ns.UI.Show() end)
    local cat = ns.UI.pages.catalog
    try("catalogue, vue Objets", function() cat:Refresh() end)
    try("catalogue, sélection d'une recette", function() cat.selRid = 2385 cat:Refresh() end)
    try("catalogue, vue Artisans", function() cat.mode = "members" cat:Refresh() end)
    try("catalogue, page d'un artisan", function()
        cat.OpenArtisan("Alice Durand") 
        check(cat.artisan == "Alice Durand" and cat.aprof == 197, "page d'artisan ouverte sur la Couture")
        cat.collapsed[197] = { [11] = true } cat:Refresh() cat.collapsed = {}
        cat.cat = 20 cat:Refresh() cat.cat = nil
        cat.aSel = 2385 cat:Refresh() cat:Repaint()
        cat.CloseArtisan()
        check(cat.artisan == nil, "retour à la liste des artisans")
    end)
    try("catalogue, recherche de recette dans les artisans", function()
        cat.prof = 197 cat.search:SetText("robe") cat:Refresh()
        cat.OpenArtisan("Alice Durand", 1)
        check(cat.search:GetText() == "robe" and cat.aSel == 2385, "la recherche suit sur la page de l'artisan (seul résultat choisi)")
        cat.CloseArtisan()
        check(cat.prof == 197 and cat.search:GetText() == "robe", "retour : filtre et recherche retrouvés")
        cat.search:SetText("") cat.prof = nil cat:Refresh()
    end)
    try("catalogue, Couture rangée par catégorie", function()
        cat.mode = "items" cat.prof = 197 cat.cat = nil cat:Refresh()
        cat.collapsed[197] = { [11] = true } cat:Refresh()
        cat.cat = 20 cat:Refresh() cat:Repaint()
        cat.prof = nil cat.cat = nil cat.collapsed = {}
    end)
    try("catalogue, fiche de récolte", function() cat.mode = "items" cat.prof = 182 cat:Refresh() cat.selRid = ns.Data.GatherRid(785) cat:Refresh() cat.prof = nil end)
    try("panneau de commande, récolte", function() ns.Composer.Open(ns.Data.GatherRid(785), "Hélène Verte") ns.Composer.Refresh() end)
    try("catalogue, fiche crochetage", function() cat.mode = "items" cat.selRid = ns.Data.LOCK_RID cat:Refresh() cat:Repaint() end)
    try("catalogue, voleur en vue Artisans", function() cat.mode = "members" cat.OpenArtisan("Rémi Lame") cat.CloseArtisan() end)
    try("option emblème", function() ns.db.settings.brand = false ns.Fire("GUILD_READY") ns.UI.Show("profs") ns.db.settings.brand = nil end)
    try("diagnostic du client", function() ns.Diag() env.SlashCmdList.COMPTOIRDEGUILDE("diag") end)
    try("chuchoter à un voleur", function() env.ChatFrame_SendTell = function(n) whispered = n end cat.Act(ns.Data.LOCK_RID, "Rémi Lame") end)
    check(whispered == "Rémi Lame", "le bouton Chuchoter vise le nom complet du voleur")
    try("catalogue, mise à jour légère", function() cat:Repaint() end)
    try("catalogue, vue Objets puis mise à jour légère", function() cat.mode = "items" cat:Refresh() cat:Repaint() cat.mode = "members" end)
    try("onglet Mes commandes", function() ns.UI.Show("placed") end)
    try("Mes commandes, mise à jour légère", function() ns.UI.pages.placed:Repaint() end)
    try("onglet À fabriquer", function() ns.UI.Show("incoming") end)
    try("onglet Mes métiers", function() ns.UI.Show("profs") end)
    try("panneau de commande", function() ns.Composer.Open(2385, "Alice Durand") end)
    try("panneau de commande, rafraîchi", function() ns.Composer.Refresh() end)
    for _, o in pairs(ns.G.orders) do
        for _, role in ipairs({ "placed", "incoming" }) do
            try("détail de commande " .. o.s .. " (" .. role .. ")", function() ns.UI.pages[role]:SelectID(o.id) end)
        end
    end
    ns.Orders.NewDraft(2963, "Alice Durand", 3, 0, "", { { 2589, 6 } })
    try("brouillon dans Mes commandes", function() ns.UI.Show("placed") end)
    ns.Mail.atMailbox = true
    try("panneau de boîte aux lettres (liste)", function() ns.MailPanel.Refresh() end)
    ns.Mail.job = { kind = "order", id = ns.MyDrafts()[1].id, to = "Alice Durand", picks = { { itemID = 2589, count = 6 } },
        part = 1, parts = 2, money = 500, busy = false, toOK = true, itemsOK = true, ready = true }
    try("panneau de boîte aux lettres (préparation)", function() ns.MailPanel.Refresh() end)
    ns.Mail.job = nil
    ns.Mail.atMailbox = false
    try("bouton de minicarte", function() ns.Fire("GUILD_READY") end)
    try("fenêtre du journal", function() ns.Journal.Show() end)
    try("diagnostic", function() ns.Debug() end)
    try("commandes slash", function()
        for _, m in ipairs({ "journal", "verbeux", "verbeux", "debug", "scan", "minicarte", "minicarte" }) do env.SlashCmdList.COMPTOIRDEGUILDE(m) end
    end)
    check(ns.db.ui.minimap.hide == false, "l'option du bouton de minicarte revient à l'état initial")
    try("infobulle du menu des addons", function() env.ComptoirDeGuilde_OnCompartmentEnter(nil, nil) env.ComptoirDeGuilde_OnCompartmentLeave() end)
    -- Comptoir des recettes : fenêtre seule, trois onglets, fiches ; puis dans la fenêtre des métiers du jeu
    local RB = ns.RecipeBookUI
    try("comptoir des recettes, fenêtre seule", function() RB.OpenStandalone() end)
    for _, tab in ipairs({ "trainer", "recipes", "find" }) do
        try("comptoir des recettes, onglet " .. tab, function()
            RB.SetTab(tab)
            RB.Select()
        end)
    end
    try("comptoir des recettes, métier Couture", function() RB.SetProf(197) RB.SetTab("recipes") RB.Select() end)
    try("comptoir des recettes, fiche d'objet avec toutes ses sources", function()
        RB.SetProf(197)
        for id, r in pairs(ns.RecipeDB.recipe) do
            if r[1] == 197 and (r.v or r.d or r.q) then RB.Select({ kind = "item", id = id, item = id, k = 197, req = r[2], row = r }) end
        end
    end)
    try("comptoir des recettes, fiches de maître", function()
        for _, e in ipairs(ns.Book.TrainerNpcs(197)) do RB.Select(e) end
        RB.Select({ kind = "trainer", id = 3840, k = 197, req = 70, cost = 200, name = "Gants" })
        RB.Select({ kind = "game", id = 7002, k = 197, name = "Sac", source = "Butin : Gnoll" })
        for id, f in pairs(ns.ForeverDB.item) do
            if f[1] == 197 then RB.Select({ kind = "item", id = id, item = id, k = 197, req = f[2], row = ns.RecipeDB.recipe[id] or { 197, f[2], 0, 0, 0 }, fv = f.v }) end
        end
        RB.Select({ kind = "trainer", id = 2393, k = 197, req = 1, cost = 22, name = "Chemise", ref = true, refSkill = true, costApprox = true })
    end)
    try("comptoir des recettes, dans la fenêtre des métiers", function()
        local PF = newMock()
        rawset(PF, "rightProfessionTabs", { newMock(), newMock() })
        rawset(PF, "ProfessionsOverviewTab", newMock())
        local head = { title = "Cuisine", tex = 133971 }
        rawset(PF, "SetTitle", function(_, t) head.title = t end)
        rawset(PF, "SetPortraitToAsset", function(_, t) head.tex = t end)
        rawset(PF, "PortraitContainer", { portrait = { GetTexture = function() return head.tex end } })
        rawset(PF, "GetTitleText", function() return { GetText = function() return head.title end } end)
        env.ProfessionsFrame = PF
        env.hooksecurefunc = function() end
        RB.InstallProfessions()
        check(RB.sideTab ~= nil, "onglet ajouté à la suite des onglets de métier")
        check(RB.OpenInProfessions(), "le comptoir s'ouvre dans la fenêtre des métiers")
        check(head.title ~= "Cuisine" and head.tex ~= 133971, "comptoir ouvert : la fenêtre n'affiche plus le titre ni l'icône du dernier métier")
        RB.CloseInProfessions()
        check(head.title == "Cuisine" and head.tex == 133971, "comptoir fermé : titre et icône du métier remis")
        local shown
        rawset(RB.sideTab, "SetShown", function(_, v) shown = v end)
        ns.db.settings.recipeBook = false
        RB.ApplyEnabled()
        local off = shown
        ns.db.settings.recipeBook = nil
        RB.ApplyEnabled()
        check(off == false and shown == true, "option décochée dans Mes métiers : plus d'onglet dans la fenêtre des métiers")
        check(ns.Book.RecipeIcon(2385) ~= nil, "icône d'une recette de maître : celle de l'objet fabriqué")
    end)
    try("comptoir des recettes, commande /comptoir recettes", function() env.SlashCmdList.COMPTOIRDEGUILDE("recettes") end)
end
whispered = nil
UISmoke(bob)
UISmoke(una)
UISmoke(alice2)

---------------------------------------------------------------------------
-- 3. Poisons (0.2.2) : jamais partagés avec la guilde
---------------------------------------------------------------------------
local POISONS = { [8681] = { name = "Poison instantané", out = 6947, reag = { { 2928, 1 }, { 3371, 1 } } } }
local dan = newClient("Dan", { recipes = POISONS, class = "ROGUE", prof = { 40, "Poisons" } })
dan.login(); advance(20)
dan.fire("TRADE_SKILL_SHOW"); advance(30)
local dp = dan.ns.G.profiles[dan.ns.me]
check(not (dp and dp.p[40]), "les Poisons ne sont pas publiés par le voleur")
check(dan.ns.Scanner.MyProfessions()[40] == nil, "les Poisons n'apparaissent pas dans Mes métiers")
local bd = bob.ns.G.profiles[dan.ns.me]
check(not (bd and bd.p[40]), "Bob ne reçoit pas les Poisons de Dan")
if OLD_DIR then
    -- Eve, voleuse encore en version précédente, publie ses Poisons
    local eve = newClient("Eve", { recipes = POISONS, class = "ROGUE", prof = { 40, "Poisons" }, dir = OLD_DIR })
    eve.login(); advance(20)
    eve.fire("TRADE_SKILL_SHOW"); advance(30)
    local ep = eve.ns.G.profiles[eve.ns.me]
    check(ep and ep.p[40] ~= nil, "(contrôle) l'ancienne version publiait bien les Poisons")
    local be = bob.ns.G.profiles[eve.ns.me]
    check(be ~= nil and be.p[40] == nil, "profil reçu d'une ancienne version : Poisons ignorés")
    -- Bob avait déjà enregistré des Poisons avant la mise à jour : nettoyés au chargement
    local bobDB = bob.env.AtelierDeGuildeDB
    for _, G in pairs(bobDB.guilds) do
        G.profiles["Vieux Voleur"] = { v = 5, c = "ROGUE", p = { [40] = { n = "Poisons", s = 1, m = 300, r = "1" } } }
    end
    -- Eve met à jour l'addon : son profil perd les Poisons et repart avec une version plus récente
    local oldV = ep and ep.v or 0
    eve.online = false
    local eve2 = newClient("Eve", { recipes = POISONS, class = "ROGUE", prof = { 40, "Poisons" }, db = eve.env.AtelierDeGuildeDB })
    advance(5)
    eve2.login(); advance(30)
    local e2 = eve2.ns.G.profiles[eve2.ns.me]
    check(e2 and e2.p[40] == nil and e2.v > oldV, "après mise à jour, ses Poisons sont retirés et le profil republié")
    bob.online = false
    local bob2 = newClient("Bob", { bags = { [2996] = 6, [2320] = 2 }, db = bobDB })
    bob2.login(); advance(30)
    local vv = bob2.ns.G.profiles["Vieux Voleur"]
    check(vv and vv.p[40] == nil, "Poisons déjà enregistrés retirés au chargement")
end


---------------------------------------------------------------------------
-- 3. Comptoir des recettes (0.3.0)
---------------------------------------------------------------------------
do
    local B = ns.Book
    check(B.Status(100, 100) == "now" and B.Status(105, 100) == "soon" and B.Status(106, 100) == "later" and B.Status(nil, 100) == "unknown",
        "statuts : disponible, bientôt (≤ 5 points), pas encore, inconnu")
    check(B.CraftName("Patron : Bottes en cuir fin") == "Bottes en cuir fin" and B.CraftName("Pattern: Fine Leather Boots") == "Fine Leather Boots"
        and B.CraftName("Robe") == "Robe", "nom de la recette tiré du nom de l'objet (FR et EN)")
    -- cohérence de la base générée
    local DB, nRec, bad = ns.RecipeDB, 0, 0
    for id, r in pairs(DB.recipe) do
        nRec = nRec + 1
        if not (ns.Data.PROF[r[1]] and r[2] >= 1 and r[2] <= 300) then bad = bad + 1 end
        for _, key in ipairs({ "v", "d" }) do
            if r[key] then for i = 1, #r[key], 2 do if not DB.npc[r[key][i]] then bad = bad + 1 end end end
        end
        for _, q in ipairs(r.q or {}) do if not DB.quest[q] then bad = bad + 1 end end
        if not (r.v or r.d or r.w or r.q or r.o or r.c) then bad = bad + 1 end
    end
    check(nRec > 700 and bad == 0, ("base de recettes cohérente (%d recettes, %d anomalies)"):format(nRec, bad))
    local nT, badT = 0, 0
    for k, list in pairs(DB.trainer) do
        for i = 1, #list, 2 do
            nT = nT + 1
            if not DB.npc[list[i]] or list[i + 1] < 1 or list[i + 1] > 4 then badT = badT + 1 end
        end
    end
    check(nT > 200 and badT == 0 and #DB.trainer[197] > 0, "maîtres de métier en base, avec leur rang")
    check(DB.recipe[2406] and DB.recipe[2406][1] == 165 and DB.recipe[2406][2] == 90 and DB.recipe[2406].w, "Patron : Bottes en cuir fin = Travail du cuir 90, butin aléatoire")
end

-- Liste « Recettes » d'Alice (Couture 150) : groupes par statut, recette connue repérée par son nom
do
    local B = alice.ns.Book
    alice.env.C_Item.GetItemNameByID = function(id)
        if id == 999001 then return "Patron : Robe de lin brune" end
        if id == 999002 then return "Patron : Chemise de soie" end
        return ITEMS[id]
    end
    alice.ns.RecipeDB.recipe[999001] = { 197, 10, 0, 0, 100, v = { 5127, 0 } }
    alice.ns.RecipeDB.recipe[999002] = { 197, 153, 0, 0, 0, w = { 20, 30, 50 } }
    local list, info = B.Build(197, { tab = "recipes", hideKnown = false })
    local groupOf, seen, order = {}, {}, {}
    local cur
    for _, d in ipairs(list) do
        if d.kind == "group" then cur = d.key order[#order + 1] = d.key
        else groupOf[d.id] = cur seen[#seen + 1] = d end
    end
    local okStatus = true
    for _, d in ipairs(seen) do
        local g = groupOf[d.id]
        if g == "now" and d.req > 150 then okStatus = false end
        if g == "soon" and (d.req <= 150 or d.req > 155) then okStatus = false end
        if g == "later" and d.req <= 155 then okStatus = false end
    end
    check(okStatus and info.skill == 150, "recettes rangées par statut d'après la compétence (150)")
    check(groupOf[999001] == "known" and groupOf[999002] == "soon", "patron d'une recette connue → Déjà apprises ; 153 → bientôt disponible")
    check(order[1] == "now" and order[#order] == "known", "ordre des groupes : disponible maintenant d'abord, déjà apprises à la fin")
    local hidden = B.Build(197, { tab = "recipes", hideKnown = true })
    local stillThere = false
    for _, d in ipairs(hidden) do if d.id == 999001 then stillThere = true end end
    check(not stillThere, "« Masquer les acquis » retire la recette connue")
    local found = B.Build(197, { tab = "recipes", query = "chemise" })
    check(#found == 2 and found[2].id == 999002, "recherche dans le comptoir des recettes")
    local col = B.Build(197, { tab = "recipes", hideKnown = false, collapsed = { now = true } })
    check(col[1].kind == "group" and col[1].collapsed and col[2].kind == "group", "un groupe de statut se replie")
    -- Trouver un maître : faction Alliance seulement (et neutres), groupés par rang
    local tr = B.Build(197, { tab = "find" })
    local wrong = false
    for _, d in ipairs(tr) do
        if d.kind == "npc" then
            local row = alice.ns.RecipeDB.npc[d.id]
            if row and row[2] == "H" then wrong = true end
        end
    end
    check(#tr > 2 and tr[1].kind == "group" and not wrong, "Trouver un maître : maîtres de Couture de sa faction, par rang")
end

-- Visite d'un maître : lecture de sa liste (même ce qu'on ne peut pas encore apprendre), partage avec la guilde
do
    local TRAINER = {
        { "Chemise blanche", "used", 1, 50, 2393 },
        { "Gants de lin brun", "available", 70, 200, 3840 },
        { "Pantalon de lin", "unavailable", 155, 400, 12045 },
        { "Couturier expert", "available", 125, 10000, 3913, true },   -- rang de métier : ignoré
    }
    local fred = newClient("Rémi Lame", { recipes = RECIPES, trainer = TRAINER })
    fred.login(); advance(30)
    local B = fred.ns.Book
    -- avant toute visite : la liste de référence des maîtres remplit déjà « Auprès du maître »
    local before = B.Build(197, { tab = "trainer", hideKnown = false })
    local nref, allRef = 0, true
    for _, d in ipairs(before) do
        if d.kind ~= "group" then nref = nref + 1 if not d.ref then allRef = false end end
    end
    check(nref > 50 and allRef, "Auprès du maître rempli dès l'installation par la liste de référence (" .. nref .. ")")
    check(nref == #fred.ns.ForeverDB.teach[197] / 4, "la liste de référence est celle de WoW Forever (ForeverData.lua)")
    -- objets de recette propres à Forever : dans « Recettes », avec les marchands relevés sur Forever
    local newItem, withVendor
    for id, f in pairs(fred.ns.ForeverDB.item) do
        if f[1] == 197 and not fred.ns.RecipeDB.recipe[id] then newItem = newItem or id if f.v then withVendor = withVendor or id end end
    end
    local rec = B.Build(197, { tab = "recipes", hideKnown = false })
    local seenNew, seenVendor = false, false
    for _, d in ipairs(rec) do
        if d.id == newItem then seenNew = true end
        if d.id == withVendor and d.fv and B.SourceSummary(d):find(B.NpcName(d.fv[1]), 1, true) then seenVendor = true end
    end
    check(seenNew and seenVendor, "Recettes : objets propres à Forever listés, marchand de Forever en résumé")
    fred.fire("TRAINER_SHOW"); advance(3)
    local book = fred.ns.db.book.trainer[197]
    check(book and book[2393] and book[3840] and book[12045] and not book[3913], "liste du maître lue en entier, rang de métier ignoré")
    check(book and book[12045].s == 155 and book[12045].c == 400, "compétence requise et coût enregistrés")
    check(fred.trainerFilters.unavailable == 0 and fred.trainerFilters.used == 0, "filtres de la fenêtre du maître remis comme avant")
    check(fred.ns.db.book.npc[5127] and fred.ns.db.book.npc[5127].k == 197, "le maître visité est enregistré pour « Trouver un maître »")
    local list = B.Build(197, { tab = "trainer", hideKnown = false })
    local g = {}
    local cur
    for _, d in ipairs(list) do if d.kind == "group" then cur = d.key else g[d.id] = cur end end
    check(g[2393] == "known" and g[3840] == "now" and g[12045] == "soon", "Auprès du maître : apprise, disponible, bientôt")
    advance(30)
    local bb = bob.ns.db.book and bob.ns.db.book.trainer[197]
    check(bb and bb[12045] and bb[12045].s == 155, "Bob reçoit la liste du maître par la guilde")
    local bl = bob.ns.Book.Build(197, { tab = "trainer", hideKnown = true })
    local n, refLow = 0, false
    for _, d in ipairs(bl) do
        if d.kind ~= "group" then
            if d.ref then
                if d.req <= 155 then refLow = true end
            else n = n + 1 end
        end
    end
    check(n == 3, "chez Bob, les 3 recettes du maître sont listées (" .. n .. ")")
    check(not refLow, "sous la compétence lue chez un vrai maître, la liste de référence ne s'affiche plus")
    -- un membre qui arrive plus tard la reçoit au « bonjour »
    local gina = newClient("Vic Ombre")
    gina.login(); advance(60)
    local gb = gina.ns.db.book and gina.ns.db.book.trainer[197]
    check(gb and gb[3840] ~= nil, "un membre connecté plus tard reçoit les listes des maîtres")
    -- fusion : rien de nouveau, rien de changé
    check(bob.ns.Book.Merge(fred.ns.Book.Pack(197)) == 0, "fusion idempotente")
end

-- Fenêtre de métier : recettes non apprises listées par le jeu, avec leur source
do
    local recipes2 = { [2385] = RECIPES[2385] }
    local hel = newClient("Hélène Verte", { recipes = recipes2 })
    hel.login(); advance(30)
    local api = hel.env.C_TradeSkillUI
    api.GetAllRecipeIDs = function() return { 2385, 7001, 7002 } end
    local base = api.GetRecipeInfo
    api.GetRecipeInfo = function(id)
        if id == 7001 then return { learned = false, name = "Cape runique", icon = 1 } end
        if id == 7002 then return { learned = false, name = "Sac de soie", icon = 2 } end
        return base(id)
    end
    api.GetRecipeSourceText = function(id)
        if id == 7001 then return "|cFFFFD200Maître :|r Couture (175)" end
        return "|cFFFFD200Butin :|r Gnoll pillard|n|cFFFFD200Zone :|r Marche de l'Ouest"
    end
    hel.fire("TRADE_SKILL_SHOW"); advance(5)
    local game = hel.ns.db.book.game[197]
    check(game and game[7001] and game[7001].tr and game[7001].s == 175, "recette de maître signalée par le jeu, compétence lue (175)")
    check(game and game[7002] and not game[7002].tr and game[7002].t:find("Gnoll pillard") and not game[7002].t:find("|c", 1, true),
        "recette d'une autre source : texte du jeu nettoyé")
    local rl = hel.ns.Book.Build(197, { tab = "recipes" })
    local has = false
    for _, d in ipairs(rl) do if d.id == 7002 and d.kind == "game" then has = true end end
    check(has, "la recette signalée par le jeu apparaît dans l'onglet Recettes")
    check(hel.ns.MyChar().known[197] and hel.ns.MyChar().known[197][2385], "recettes apprises mémorisées pour le personnage")
end

local before = #bob.prints
bob.ns.Debug()
for i = before + 1, #bob.prints do print("  " .. bob.prints[i]) end
print(("%d vérifications réussies, %d échecs"):format(passes, fails))
os.exit(fails == 0 and 0 or 1)
