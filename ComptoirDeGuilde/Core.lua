-- Le Comptoir de Guilde : noyau (espace de noms, base de données, événements, utilitaires)
local ADDON, ns = ...
local L = ns.L

ns.VERSION = "0.3.0"
ns.PROTOCOL = "1"

---------------------------------------------------------------------------
-- Utilitaires purs (testables hors jeu)
---------------------------------------------------------------------------
local B36 = "0123456789abcdefghijklmnopqrstuvwxyz"

function ns.ToB36(n)
    n = math.floor(tonumber(n) or 0)
    if n == 0 then return "0" end
    local neg = n < 0
    if neg then n = -n end
    local s = ""
    while n > 0 do
        local r = n % 36
        s = B36:sub(r + 1, r + 1) .. s
        n = math.floor(n / 36)
    end
    return neg and ("-" .. s) or s
end

function ns.FromB36(s)
    return tonumber(s, 36)
end

-- Liste "a,b,c" (base 36) <-> table de nombres
function ns.PackIDs(list)
    local out = {}
    for i = 1, #list do out[i] = ns.ToB36(list[i]) end
    return table.concat(out, ",")
end

local unpackCache = {}
function ns.UnpackIDs(s)
    if s and unpackCache[s] then return unpackCache[s] end
    local out = {}
    if not s or s == "" then return out end
    for part in s:gmatch("[^,]+") do
        local n = tonumber(part, 36)
        if n then out[#out + 1] = n end
    end
    if #s > 40 then unpackCache[s] = out end
    return out
end

-- Composants "id*n,id*n" (base 36) <-> { {itemID, count}, ... }
function ns.PackReagents(list)
    local out = {}
    for i = 1, #list do
        out[i] = ns.ToB36(list[i][1]) .. "*" .. ns.ToB36(list[i][2])
    end
    return table.concat(out, ",")
end

function ns.UnpackReagents(s)
    local out = {}
    if not s or s == "" then return out end
    for id, n in s:gmatch("(%w+)%*(%w+)") do
        out[#out + 1] = { tonumber(id, 36), tonumber(n, 36) }
    end
    return out
end

-- Recherche insensible aux accents et à la casse ("epee" trouve "Épée")
local FOLD = {
    ["à"] = "a", ["â"] = "a", ["ä"] = "a", ["á"] = "a", ["À"] = "a", ["Â"] = "a", ["Ä"] = "a",
    ["é"] = "e", ["è"] = "e", ["ê"] = "e", ["ë"] = "e", ["É"] = "e", ["È"] = "e", ["Ê"] = "e", ["Ë"] = "e",
    ["î"] = "i", ["ï"] = "i", ["í"] = "i", ["Î"] = "i", ["Ï"] = "i",
    ["ô"] = "o", ["ö"] = "o", ["ó"] = "o", ["Ô"] = "o", ["Ö"] = "o",
    ["ù"] = "u", ["û"] = "u", ["ü"] = "u", ["ú"] = "u", ["Ù"] = "u", ["Û"] = "u", ["Ü"] = "u",
    ["ç"] = "c", ["Ç"] = "c", ["œ"] = "oe", ["Œ"] = "oe", ["æ"] = "ae", ["Æ"] = "ae",
    ["ñ"] = "n", ["Ñ"] = "n", ["ß"] = "ss",
}

function ns.Fold(s)
    if not s then return "" end
    s = s:gsub("[\192-\223][\128-\191]", function(c) return FOLD[c] or c end)
    return s:lower()
end

function ns.Trim(s)
    return (s and s:gsub("^%s+", ""):gsub("%s+$", "")) or ""
end

-- Durée lisible : L["à l'instant"], "il y a 5 min", "il y a 3 h", "il y a 2 j"
function ns.Ago(ts, now)
    if not ts or ts == 0 then return L["jamais"] end
    local d = (now or ns.Now()) - ts
    if d < 60 then return L["à l'instant"] end
    if d < 3600 then return (L["il y a %d min"]):format(math.floor(d / 60)) end
    if d < 86400 then return (L["il y a %d h"]):format(math.floor(d / 3600)) end
    return (L["il y a %d j"]):format(math.floor(d / 86400))
end

---------------------------------------------------------------------------
-- Fonctions liées au jeu
---------------------------------------------------------------------------
function ns.Now()
    return GetServerTime and GetServerTime() or time()
end

---------------------------------------------------------------------------
-- Messages : trois niveaux, pour ne pas encombrer le chat des membres
--   ns.Print  : réponse à une action du joueur (clic, commande slash) -> chat
--   ns.Notify : événement utile (nouvelle commande…) -> chat si l'option est active
--   ns.Info   : information technique -> journal uniquement (/comptoir journal)
-- Tout est aussi écrit dans le journal, enregistré avec les données de l'addon.
---------------------------------------------------------------------------
local LOGMAX = 300
local early = {}   -- messages émis avant le chargement des données

local function Plain(msg)
    return (tostring(msg):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""))
end

function ns.Log(level, msg)
    local entry = { t = time(), l = level, m = Plain(msg) }
    if not ns.db then early[#early + 1] = entry return end
    local log = ns.db.log
    log[#log + 1] = entry
    while #log > LOGMAX do table.remove(log, 1) end
    if ns.Fire then ns.Fire("LOG_CHANGED") end
end

local function Chat(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cffe6c35cComptoir de Guilde|r : " .. msg)
end

function ns.Print(msg)
    ns.Log("info", msg)
    Chat(msg)
end

function ns.Notify(msg)
    ns.Log("info", msg)
    if not ns.db or ns.db.settings.notify ~= false then Chat(msg) end
end

function ns.Info(msg)
    ns.Log("tech", msg)
end

-- Sur Forever, un personnage s'appelle « Prénom Nom » (ex. « Muldes Tournevent ») alors que
-- UnitName ne renvoie que le prénom. Le nom complet, celui qu'il faut pour le courrier, vient
-- de la liste de guilde (voir Data.UpdateRoster). Un éventuel suffixe de royaume est retiré.
function ns.FullName(name)
    if not name or name == "" then return nil end
    if name:find(" ", 1, true) then return name end
    return (name:gsub("%-.*$", ""))
end

function ns.Short(name)
    return ns.FullName(name) or "?"
end

function ns.MailName(name)
    return ns.FullName(name)
end

-- Le personnage connecté a été reconnu dans la liste de guilde sous son nom complet :
-- on renomme tout ce qui avait été enregistré sous le prénom seul.
function ns.SetMe(full)
    local old = ns.me
    if not full or full == old then ns.meResolved = true return end
    ns.me = full
    ns.meResolved = true
    local db = ns.db
    if db.drafts[old] then
        db.drafts[full] = db.drafts[full] or {}
        for _, d in ipairs(db.drafts[old]) do
            if d.f == old then d.f = full end
            table.insert(db.drafts[full], d)
        end
        db.drafts[old] = nil
    end
    if db.seen[old] and not db.seen[full] then db.seen[full] = db.seen[old] end
    db.seen[old] = nil
    if db.chars[old] and not db.chars[full] then db.chars[full] = db.chars[old] end
    db.chars[old] = nil
    if ns.G then
        local p = ns.G.profiles[old]
        if p then
            ns.G.profiles[old] = nil
            local cur = ns.G.profiles[full]
            if not cur or (cur.v or 0) < (p.v or 0) then
                p.v = math.max(p.v or 0, ns.Now())
                ns.G.profiles[full] = p
            end
        end
        for _, o in pairs(ns.G.orders) do
            if o.f == old then o.f = full end
            if o.t == old then o.t = full end
        end
    end
    ns.Fire("ME_RESOLVED")
end

function ns.ClassColor(classFile)
    local c = classFile and (C_ClassColor and C_ClassColor.GetClassColor(classFile) or RAID_CLASS_COLORS[classFile])
    if c then return c.r, c.g, c.b end
    return 0.85, 0.85, 0.85
end

function ns.ColoredName(name)
    local p = ns.G and ns.G.profiles[name]
    local r = ns.Roster and ns.Roster[name]
    local classFile = (r and r.class) or (p and p.c)
    local cr, cg, cb = ns.ClassColor(classFile)
    return ("|cff%02x%02x%02x%s|r"):format(cr * 255, cg * 255, cb * 255, ns.Short(name))
end

function ns.Money(copper)
    copper = copper or 0
    if GetMoneyString then return GetMoneyString(copper, true) end
    return (L["%d po %d pa %d pc"]):format(copper / 10000, (copper / 100) % 100, copper % 100)
end

-- Les erreurs Lua sont masquées par défaut dans le jeu : on les signale aussi dans le chat
local reported = {}
function ns.Error(err)
    err = tostring(err)
    if not reported[err] then
        reported[err] = true
        ns.Log("erreur", err)
        if ns.db and ns.db.settings.verbose then
            Chat(L["|cffff5a5aerreur :|r "] .. err)
        end
    end
    geterrorhandler()(err)
end

function ns.Try(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then ns.Error(err) end
    return ok
end

---------------------------------------------------------------------------
-- Événements et messages internes
---------------------------------------------------------------------------
local frame = CreateFrame("Frame")
local handlers = {}
local callbacks = {}

function ns.On(event, fn)
    if not handlers[event] then
        handlers[event] = {}
        frame:RegisterEvent(event)
    end
    table.insert(handlers[event], fn)
end

frame:SetScript("OnEvent", function(_, event, ...)
    for _, fn in ipairs(handlers[event]) do
        local ok, err = pcall(fn, ...)
        if not ok then ns.Error(err) end
    end
end)

function ns.Listen(msg, fn)
    callbacks[msg] = callbacks[msg] or {}
    table.insert(callbacks[msg], fn)
end

function ns.Fire(msg, ...)
    for _, fn in ipairs(callbacks[msg] or {}) do
        local ok, err = pcall(fn, ...)
        if not ok then ns.Error(err) end
    end
end

local debounced = {}
function ns.Debounce(key, delay, fn)
    if debounced[key] then return end
    debounced[key] = true
    C_Timer.After(delay, function()
        debounced[key] = nil
        fn()
    end)
end

-- Notifie l'interface qu'il faut se rafraîchir (regroupé pour éviter les rafales)
function ns.Changed(what)
    ns.Debounce("changed:" .. what, 0.2, function() ns.Fire(what) end)
end

---------------------------------------------------------------------------
-- Base de données
---------------------------------------------------------------------------
local function InitDB()
    -- Nom de variable d'origine conservé pour pouvoir reprendre les données de l'ancienne version
    AtelierDeGuildeDB = AtelierDeGuildeDB or {}
    local db = AtelierDeGuildeDB
    db.guilds = db.guilds or {}
    db.recipes = db.recipes or {}   -- cache des recettes : [recipeID] = { o, q, n, g, k }
    db.drafts = db.drafts or {}     -- brouillons par personnage
    db.ui = db.ui or {}
    db.ui.minimap = db.ui.minimap or { angle = 200, hide = false }
    db.chars = db.chars or {}       -- infos locales par personnage (dernier scan…)
    db.log = db.log or {}           -- journal technique (/comptoir journal)
    db.settings = db.settings or {}
    if db.settings.notify == nil then db.settings.notify = true end
    db.seen = db.seen or {}         -- commandes consultées, par personnage
    ns.db = db
    for _, e in ipairs(early) do db.log[#db.log + 1] = e end
    wipe(early)
end

-- Les données de guilde (profils, commandes) dépendent de la guilde du personnage
function ns.LoadGuild()
    if not IsInGuild() then ns.G = nil return false end
    local gname = GetGuildInfo("player")
    if not gname then return false end
    local key = gname .. "-" .. (GetNormalizedRealmName() or "")
    ns.db.guilds[key] = ns.db.guilds[key] or {}
    local G = ns.db.guilds[key]
    G.profiles = G.profiles or {}
    G.orders = G.orders or {}
    G.lastSync = G.lastSync or 0
    -- 0.2.2 : les Poisons ne sont plus partagés. On les retire des profils déjà enregistrés ;
    -- pour son propre profil, une nouvelle version est publiée afin que les autres l'oublient aussi.
    local me = ns.me and G.profiles[ns.me]
    for name, p in pairs(G.profiles) do
        if ns.Data.StripUnshared(p.p) and p == me then p.v = ns.Now() end
    end
    ns.G = G
    ns.guildKey = key
    ns.guildName = gname
    return true
end

-- Apparence propre à une guilde : l'emblème du Havre des Cimes (guilde d'origine de l'addon)
-- n'est affiché qu'à ses membres. Les autres guildes ont une apparence neutre.
local BRANDS = {
    ["le havre des cimes"] = {
        logo = "HavreDesCimes_Logo",       -- filigrane des panneaux de droite
        minimap = "HavreDesCimes_Minimap", -- icône ronde du bouton de minicarte
    },
}
ns.NEUTRAL_ICON = "Interface\\Icons\\INV_Crate_01"

-- La guilde a-t-elle un emblème fourni avec l'addon ?
function ns.BrandAvailable()
    return (ns.guildName and BRANDS[ns.Fold(ns.guildName)]) and true or false
end

-- Emblème à afficher (filigrane, minicarte), ou nil : pas d'emblème, ou masqué par le joueur
function ns.Brand()
    local b = ns.guildName and BRANDS[ns.Fold(ns.guildName)]
    if not b or (ns.db and ns.db.settings.brand == false) then return nil end
    return {
        logo = "Interface\\AddOns\\" .. ADDON .. "\\Media\\" .. b.logo,
        minimap = "Interface\\AddOns\\" .. ADDON .. "\\Media\\" .. b.minimap,
    }
end

function ns.MyDrafts()
    ns.db.drafts[ns.me] = ns.db.drafts[ns.me] or {}
    return ns.db.drafts[ns.me]
end

function ns.MyChar()
    ns.db.chars[ns.me] = ns.db.chars[ns.me] or { scans = {} }
    return ns.db.chars[ns.me]
end

ns.On("ADDON_LOADED", function(name)
    if name ~= ADDON then return end
    InitDB()
end)

ns.On("PLAYER_LOGIN", function()
    ns.me = ns.FullName(UnitName("player"))
    ns.myClass = select(2, UnitClass("player"))
    local tries = 0
    local function tryGuild()
        tries = tries + 1
        if ns.LoadGuild() then
            ns.Fire("GUILD_READY")
        elseif IsInGuild() and tries < 20 then
            C_Timer.After(3, tryGuild)
        end
    end
    C_Timer.After(2, tryGuild)
end)

ns.On("PLAYER_GUILD_UPDATE", function()
    local had = ns.G
    if ns.LoadGuild() and not had then ns.Fire("GUILD_READY") end
end)

---------------------------------------------------------------------------
-- Commandes slash
---------------------------------------------------------------------------
SLASH_COMPTOIRDEGUILDE1 = "/comptoir"
SLASH_COMPTOIRDEGUILDE2 = "/atelier"   -- ancien nom, gardé quelques versions
SlashCmdList.COMPTOIRDEGUILDE = function(msg)
    msg = ns.Trim(msg or ""):lower()
    if msg == "scan" then
        ns.Print(L["Ouvrez la fenêtre de chacun de vos métiers une fois : l'addon lit vos recettes et les publie automatiquement."])
    elseif msg == "sync" then
        if ns.Sync then ns.Sync.Hello(true) end
        ns.Print(L["Synchronisation relancée avec la guilde."])
    elseif msg == "debug" then
        ns.Debug()
        if ns.Journal then ns.Journal.Show() end
        ns.Print(L["Diagnostic écrit dans le journal."])
    elseif msg == "diag" then
        ns.Diag()
        if ns.Journal then ns.Journal.Show() end
    elseif msg == "recettes" or msg == "recipes" or msg == "r" then
        if ns.RecipeBookUI then ns.RecipeBookUI.Toggle() end
    elseif msg == "journal" or msg == "log" then
        if ns.Journal then ns.Journal.Toggle() end
    elseif msg == "verbeux" or msg == "verbose" then
        ns.db.settings.verbose = not ns.db.settings.verbose
        ns.Print(ns.db.settings.verbose and L["Mode verbeux activé : les erreurs s'afficheront aussi dans votre chat."]
            or L["Mode verbeux désactivé : les erreurs vont uniquement dans le journal."])
    elseif msg == "minimap" or msg == "minicarte" then
        ns.db.ui.minimap.hide = not ns.db.ui.minimap.hide
        if ns.Minimap then ns.Minimap.Update() end
        ns.Print(ns.db.ui.minimap.hide and L["Bouton de la minicarte masqué. Tapez /comptoir minicarte pour le réafficher."]
            or L["Bouton de la minicarte affiché."])
    elseif msg == "reset" then
        StaticPopup_Show("ATELIER_RESET")
    else
        if ns.UI and ns.UI.Toggle then ns.UI.Toggle() end
    end
end

StaticPopupDialogs["ATELIER_RESET"] = {
    text = L["Effacer les données de guilde enregistrées par le Comptoir de Guilde sur ce compte ?\nVos brouillons de commande sont conservés."],
    button1 = YES or L["Oui"],
    button2 = NO or L["Non"],
    OnAccept = function()
        if ns.guildKey then
            ns.db.guilds[ns.guildKey] = nil
            ns.LoadGuild()
            ns.Fire("DATA_CHANGED")
            ns.Fire("ORDERS_CHANGED")
            ns.Print(L["Données effacées. Elles seront reconstruites à la prochaine synchronisation."])
        end
    end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}

function ComptoirDeGuilde_OnCompartmentClick()
    if ns.UI and ns.UI.Toggle then ns.UI.Toggle() end
end

function ComptoirDeGuilde_OnCompartmentEnter(_, button)
    GameTooltip:SetOwner(button or UIParent, "ANCHOR_LEFT")
    GameTooltip:SetText("Le Comptoir de Guilde", 1, 1, 1)
    GameTooltip:AddLine(L["Clic : ouvrir le Comptoir"], 0.8, 0.8, 0.8)
    GameTooltip:Show()
end

function ComptoirDeGuilde_OnCompartmentLeave()
    GameTooltip:Hide()
end

-- Diagnostic du client : fonctions du jeu disponibles et compétences lues (onglet Compétences),
-- écrit dans le journal pour être copié. Sert à adapter l'addon à WoW Forever sans /run.
local function Has(path)
    local t = _G
    for part in path:gmatch("[^%.]+") do
        if type(t) ~= "table" then return false end
        t = t[part]
    end
    return t ~= nil
end

function ns.Diag()
    ns.Info((L["— diagnostic du client · Comptoir %s —"]):format(ns.VERSION))
    if GetBuildInfo then
        local version, build, _, iface = GetBuildInfo()
        ns.Info((L["client : %s (%s) · interface %s · langue %s"]):format(tostring(version), tostring(build), tostring(iface), tostring(ns.LOCALE)))
    end
    ns.Info((L["personnage : %s · classe %s · niveau %s"]):format(tostring(ns.me), tostring(ns.myClass), tostring(UnitLevel and UnitLevel("player"))))
    local apis = { "C_SkillInfo", "C_SkillInfo.GetSkillLineInfoByID", "C_SkillInfo.GetNumSkillLines", "C_SkillInfo.GetSkillLineInfo",
        "GetSkillLineInfo", "GetNumSkillLines", "C_TradeSkillUI.GetCategories", "C_TradeSkillUI.GetProfessionInfoBySkillLineID",
        "GetProfessions", "SkillsFrame" }
    local yes, no = {}, {}
    for _, a in ipairs(apis) do
        if Has(a) then yes[#yes + 1] = a else no[#no + 1] = a end
    end
    ns.Info((L["présent : %s"]):format(#yes > 0 and table.concat(yes, ", ") or "-"))
    ns.Info((L["absent : %s"]):format(#no > 0 and table.concat(no, ", ") or "-"))
    local api = C_SkillInfo
    if api and api.GetNumSkillLines and api.GetSkillLineInfo then
        local ok, n = pcall(api.GetNumSkillLines)
        n = ok and tonumber(n) or 0
        ns.Info((L["compétences (onglet Compétences) : %d lignes"]):format(n))
        for i = 1, n do
            local ok2, info = pcall(api.GetSkillLineInfo, i)
            if ok2 and type(info) == "table" then
                if info.isHeader then
                    ns.Info(("  [%s]"):format(tostring(info.name)))
                else
                    ns.Info(("    %s · %s / %s · id %s"):format(tostring(info.name), tostring(info.rank), tostring(info.maxRank), tostring(info.skillID)))
                end
            end
        end
    end
    if ns.Scanner then
        local lp = ns.Scanner.Lockpicking()
        ns.Info(lp and lp.skill and (L["crochetage : %d / %d (source : %s)"]):format(lp.skill, lp.max, lp.source)
            or lp and L["crochetage : sort connu, niveau non fourni par le jeu"]
            or (L["crochetage : aucun (classe %s)"]):format(tostring(ns.myClass)))
    end
    if ns.Book then ns.Try(ns.Book.Diag) end
end

-- Diagnostic : ce que l'addon a en mémoire pour cette guilde
function ns.Debug()
    ns.Info((L["version %s · personnage %s · guilde %s"]):format(ns.VERSION, tostring(ns.me), tostring(ns.guildKey)))
    if GetBuildInfo then
        local build, _, _, iface = GetBuildInfo()
        ns.Info((L["client : %s · interface %s · langue %s"]):format(tostring(build), tostring(iface), tostring(ns.LOCALE)))
    end
    if not ns.G then
        ns.Info(L["Aucune donnée de guilde chargée (IsInGuild = "] .. tostring(IsInGuild()) .. ").")
        return
    end
    local n = 0
    for name, p in pairs(ns.G.profiles) do
        n = n + 1
        local profs = {}
        if type(p.p) == "table" then
            for k, prof in pairs(p.p) do
                profs[#profs + 1] = (L["%s[%s] %d rec."]):format(tostring(prof.n), tostring(k), #ns.UnpackIDs(prof.r))
            end
        end
        ns.Info((L["  profil %s · dans la guilde : %s · %s"]):format(name, tostring(ns.Data.InGuild(name)),
            #profs > 0 and table.concat(profs, ", ") or L["aucun métier"]))
    end
    ns.Info((L["liste de guilde, exemples : %s · moi trouvé : %s · nom brut du joueur : %s"]):format(
        table.concat(ns.Data.rawSample or {}, ", "), tostring(ns.Roster[ns.me] ~= nil), tostring(UnitName("player"))))
    if ns.Scanner then
        local lp = ns.Scanner.Lockpicking()
        ns.Info(lp and lp.skill and (L["crochetage : %d / %d (source : %s)"]):format(lp.skill, lp.max, lp.source)
            or lp and L["crochetage : sort connu, niveau non fourni par le jeu"]
            or (L["crochetage : aucun (classe %s)"]):format(tostring(ns.myClass)))
    end
    local idx = ns.Data.Index()
    local recipes = 0
    for _ in pairs(ns.db.recipes) do recipes = recipes + 1 end
    ns.Info((L["%d profil(s) · roster : %d membres · catalogue : %d recettes · fiches de recettes en cache : %d · messages en attente : %d"]):format(
        n, ns.Data.rosterCount, #idx.list, recipes, ns.Comm.Pending()))
end
