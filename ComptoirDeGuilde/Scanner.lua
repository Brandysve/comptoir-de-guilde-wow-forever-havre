-- Le Comptoir de Guilde : lecture des métiers du personnage et publication du profil
local _, ns = ...
local L = ns.L

local Scanner = {}
ns.Scanner = Scanner

-- Métiers du personnage : [skillLine] = { name, icon, skill, max }
function Scanner.MyProfessions()
    local out = {}
    -- tous les métiers renvoyés (Forever peut en donner plus de cinq : Secourisme)
    local list = { GetProfessions() }
    for i = 1, math.max(5, select("#", GetProfessions())) do
        local idx = list[i]
        if idx then
            local name, icon, rank, maxRank, _, _, skillLine = GetProfessionInfo(idx)
            if skillLine and not ns.Data.NOT_SHARED[skillLine] then
                out[skillLine] = { name = name, icon = icon, skill = rank or 0, max = maxRank or 0 }
            end
        end
    end
    return out
end

local function Publish()
    ns.Debounce("publish", 3, function() ns.Sync.SendProfile(ns.me, 2) end)
end

-- Les fonctions de catégories renvoient soit une table, soit plusieurs valeurs selon les versions du client
local function AsList(...)
    local t = { ... }
    if #t == 1 and type(t[1]) == "table" then return t[1] end
    return t
end

-- Ordre des catégories tel qu'affiché dans la fenêtre de métier (parcours des catégories et sous-catégories)
local function CategoryOrder()
    local order, seen = {}, {}
    if not C_TradeSkillUI.GetCategories then return order end
    local function walk(id)
        if not id or seen[id] then return end
        seen[id] = true
        order[#order + 1] = id
        if C_TradeSkillUI.GetSubCategories then
            for _, sub in ipairs(AsList(C_TradeSkillUI.GetSubCategories(id))) do walk(sub) end
        end
    end
    for _, id in ipairs(AsList(C_TradeSkillUI.GetCategories())) do walk(id) end
    return order
end

local function CategoryName(id)
    local ok, info = pcall(C_TradeSkillUI.GetCategoryInfo, id)
    return ok and type(info) == "table" and info.name or nil
end

local function SameNames(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for k, v in pairs(a) do if b[k] ~= v then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end

function Scanner.Scan()
    if not ns.G or not C_TradeSkillUI then return end
    if C_TradeSkillUI.IsTradeSkillReady and not C_TradeSkillUI.IsTradeSkillReady() then return end
    -- Ne jamais publier la fenêtre de métier d'un autre joueur ou d'un PNJ
    if C_TradeSkillUI.IsTradeSkillLinked and C_TradeSkillUI.IsTradeSkillLinked() then return end
    if C_TradeSkillUI.IsTradeSkillGuild and C_TradeSkillUI.IsTradeSkillGuild() then return end
    if C_TradeSkillUI.IsNPCCrafting and C_TradeSkillUI.IsNPCCrafting() then return end

    local base = C_TradeSkillUI.GetBaseProfessionInfo and C_TradeSkillUI.GetBaseProfessionInfo()
    local mine = Scanner.MyProfessions()
    local key = base and base.professionID
    local info = key and mine[key]
    if not info and base then
        for sk, inf in pairs(mine) do
            if inf.name == base.professionName then key, info = sk, inf break end
        end
    end
    if not key or ns.Data.NOT_SHARED[key] then return end   -- Poisons : jamais publiés

    local ids = C_TradeSkillUI.GetAllRecipeIDs() or {}
    local learned, catOf, gamePos = {}, {}, {}
    for pos, rid in ipairs(ids) do
        local ri = C_TradeSkillUI.GetRecipeInfo(rid)
        if ri and ri.learned and not ri.isRecraft and not ri.isDummyRecipe and not ri.isGatheringRecipe then
            learned[#learned + 1] = rid
            catOf[rid] = ri.categoryID or 0
            gamePos[rid] = pos
            if not ns.db.recipes[rid] then
                local r = ns.Data.FromSchematic(rid, key)
                if r then ns.db.recipes[rid] = r end
            elseif not ns.db.recipes[rid].k then
                ns.db.recipes[rid].k = key
            end
        end
    end
    if #learned == 0 then return end

    -- Recettes rangées comme dans la fenêtre du jeu : par catégorie, puis dans l'ordre du jeu.
    -- « rc » donne la catégorie et le nombre de recettes de chaque groupe, « cn » les noms des catégories.
    local rank, names = {}, {}
    for i, id in ipairs(CategoryOrder()) do rank[id] = i end
    local extra = 100000
    for _, rid in ipairs(learned) do
        local c = catOf[rid]
        if c ~= 0 and not rank[c] then extra = extra + 1 rank[c] = extra end
        if c ~= 0 and not names[c] then names[c] = CategoryName(c) end
    end
    rank[0] = math.huge
    table.sort(learned, function(a, b)
        local ra, rb = rank[catOf[a]], rank[catOf[b]]
        if ra ~= rb then return ra < rb end
        return gamePos[a] < gamePos[b]
    end)
    local runs, last = {}, nil
    for _, rid in ipairs(learned) do
        local c = catOf[rid]
        if c ~= last then runs[#runs + 1] = { c, 0 } last = c end
        runs[#runs][2] = runs[#runs][2] + 1
    end
    local rc = ns.PackReagents(runs)   -- même format « id*n,id*n »
    local hasCats = next(names) ~= nil

    local packed = ns.PackIDs(learned)
    local name = (info and info.name) or (base and base.professionName) or "?"
    local skill = (info and info.skill) or (base and base.skillLevel) or 0
    local max = (info and info.max) or (base and base.maxSkillLevel) or 0

    local G = ns.G
    local prof = G.profiles[ns.me]
    if not prof then
        prof = { v = 0, c = ns.myClass, p = {} }
        G.profiles[ns.me] = prof
    end
    ns.MyChar().scans[key] = ns.Now()

    local icon = info and info.icon
    local cur = prof.p[key]
    if cur and cur.r == packed and cur.s == skill and cur.m == max and cur.n == name and cur.i == icon
        and cur.rc == (hasCats and rc or nil) and SameNames(cur.cn, hasCats and names or nil) then
        ns.Changed("DATA_CHANGED")
        return
    end
    prof.p[key] = { n = name, s = skill, m = max, r = packed, i = icon,
        rc = hasCats and rc or nil, cn = hasCats and names or nil }
    prof.c = ns.myClass
    prof.v = ns.Now()
    ns.Data.Invalidate()
    ns.Changed("DATA_CHANGED")
    Publish()
    if not cur then
        ns.Info((L["%s publié : %d recettes visibles par la guilde."]):format(name, #learned))
    end
end

-- Retire du profil les métiers que le personnage a abandonnés
function Scanner.Prune()
    if not ns.G then return end
    local mine = Scanner.MyProfessions()
    if not next(mine) then return end
    local prof = ns.G.profiles[ns.me]
    local changed = false
    -- Métiers de récolte : pas de fenêtre à ouvrir, ils sont publiés d'après la liste des métiers du jeu
    for k, inf in pairs(mine) do
        if ns.Data.GATHER[k] then
            if not prof then
                prof = { v = 0, c = ns.myClass, p = {} }
                ns.G.profiles[ns.me] = prof
            end
            if not prof.p[k] then
                prof.p[k] = { n = inf.name, s = inf.skill, m = inf.max, r = "", i = inf.icon }
                changed = true
                ns.Info((L["%s publié : récolte visible par la guilde."]):format(inf.name or "?"))
            end
        end
    end
    if not prof then return end
    for k in pairs(prof.p) do
        if not mine[k] and not ns.Data.CLASS_SKILLS[k] then prof.p[k] = nil changed = true end
    end
    -- met aussi à jour les niveaux de compétence sans rouvrir le métier
    for k, inf in pairs(mine) do
        local p = prof.p[k]
        if p and (p.s ~= inf.skill or p.m ~= inf.max or p.i ~= inf.icon) then
            p.s, p.m, p.i = inf.skill, inf.max, inf.icon
            changed = true
        end
    end
    if changed then
        prof.v = ns.Now()
        ns.Data.Invalidate()
        ns.Changed("DATA_CHANGED")
        Publish()
    end
end

local function Queue() ns.Debounce("scan", 1.5, Scanner.Scan) end
ns.On("TRADE_SKILL_SHOW", Queue)
ns.On("TRADE_SKILL_LIST_UPDATE", Queue)
ns.On("TRADE_SKILL_DATA_SOURCE_CHANGED", Queue)
ns.On("SKILL_LINES_CHANGED", function()
    ns.Debounce("prune", 2, Scanner.Prune)
end)
---------------------------------------------------------------------------
-- Crochetage (voleurs) : compétence lue dans l'onglet Compétences du jeu ;
-- si le jeu ne la donne pas, seulement « Sait crocheter », sans chiffre.
---------------------------------------------------------------------------
local LOCK_NAMES = { ["crochetage"] = true, ["lockpicking"] = true }

-- Compétence de crochetage, lue dans l'onglet Compétences du jeu.
-- WoW Forever : C_SkillInfo.GetSkillLineInfoByID(633) → { rank, maxRank, name, ... }.
-- Ancien client : GetSkillLineInfo. Si aucune des deux ne répond, on sait seulement que le voleur
-- connaît Crochetage : pas de chiffre (jamais d'estimation).
function Scanner.SkillLineInfo(id)
    local api = C_SkillInfo
    if api and api.GetSkillLineInfoByID then
        local ok, info = pcall(api.GetSkillLineInfoByID, id)
        if ok and type(info) == "table" and type(info.rank) == "number" and type(info.maxRank) == "number" and info.maxRank > 0 then
            return info
        end
    end
    return nil
end

function Scanner.Lockpicking()
    if ns.myClass ~= "ROGUE" then return nil end
    local info = Scanner.SkillLineInfo(ns.Data.LOCK)
    if info then
        return { skill = info.rank, max = info.maxRank, source = L["compétences"] }
    end
    if GetNumSkillLines and GetSkillLineInfo then
        for i = 1, GetNumSkillLines() do
            local name, isHeader, _, rank, _, _, maxRank = GetSkillLineInfo(i)
            if name and not isHeader and LOCK_NAMES[ns.Fold(name)] and rank and maxRank and maxRank > 0 then
                return { skill = rank, max = maxRank, source = L["compétences"] }
            end
        end
    end
    local known = (IsPlayerSpell and IsPlayerSpell(ns.Data.PICK_LOCK_SPELL))
        or (IsSpellKnown and IsSpellKnown(ns.Data.PICK_LOCK_SPELL))
    if known then
        return { source = L["sort connu"] }   -- niveau inconnu : pas de chiffre
    end
    return nil
end

function Scanner.ScanLockpicking()
    if not ns.G then return end
    local lp = Scanner.Lockpicking()
    local prof = ns.G.profiles[ns.me]
    if not lp then
        if prof and prof.p[ns.Data.LOCK] then
            prof.p[ns.Data.LOCK] = nil
            prof.v = ns.Now()
            ns.Data.Invalidate()
            ns.Changed("DATA_CHANGED")
            Publish()
        end
        return
    end
    if not prof then
        prof = { v = 0, c = ns.myClass, p = {} }
        ns.G.profiles[ns.me] = prof
    end
    local name = (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(ns.Data.PICK_LOCK_SPELL)) or L["Crochetage"]
    local cur = prof.p[ns.Data.LOCK]
    if cur and cur.s == lp.skill and cur.m == lp.max and cur.e == nil then return end
    prof.p[ns.Data.LOCK] = { n = name, s = lp.skill, m = lp.max, r = "" }
    prof.v = ns.Now()
    if lp.skill then
        ns.Info((L["Crochetage publié : %d / %d (%s)."]):format(lp.skill, lp.max, lp.source))
    else
        ns.Info(L["Crochetage publié, sans niveau : le jeu ne donne pas la compétence."])
    end
    ns.Data.Invalidate()
    ns.Changed("DATA_CHANGED")
    Publish()
end

local function QueueLock() ns.Debounce("lockpick", 2, Scanner.ScanLockpicking) end
ns.On("SKILL_LINES_CHANGED", QueueLock)
ns.On("PLAYER_LEVEL_UP", QueueLock)
ns.On("CHAT_MSG_SKILL", QueueLock)   -- « Votre compétence en Crochetage passe à … »
ns.Listen("ME_RESOLVED", QueueLock)

ns.Listen("GUILD_READY", function()
    C_Timer.After(5, Scanner.Prune)
    C_Timer.After(6, Scanner.ScanLockpicking)
end)
