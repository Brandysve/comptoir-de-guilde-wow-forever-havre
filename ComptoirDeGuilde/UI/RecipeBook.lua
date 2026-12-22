-- Le Comptoir de Guilde : Comptoir des recettes (interface)
-- Un onglet de plus dans la fenêtre des métiers du jeu (à la suite des métiers sur le côté), qui ouvre
-- « Le comptoir des recettes » : trois onglets, recherche, « Masquer les acquis », choix du métier.
-- Sans fenêtre des métiers, le même panneau s'ouvre seul (/comptoir recettes, bouton de « Mes métiers »).
local ADDON, ns = ...
local L = ns.L
local W, Data, Book = ns.W, ns.Data, ns.Book

local RB = {}
ns.RecipeBookUI = RB

local TABS = {
    { key = "trainer", label = "Auprès du maître" },
    { key = "recipes", label = "Recettes" },
    { key = "find", label = "Trouver un maître" },
}

local state = { tab = "trainer", prof = nil, query = "", sel = nil, collapsed = {} }
local panel, list, detail, standalone
local host            -- "professions" ou "window"
local Refresh, RefreshDetail, Layout

local function Settings()
    local ui = Book.DB().ui
    if ui.hideKnown == nil then ui.hideKnown = true end
    return ui
end

-- Même icône que le bouton de la minicarte : emblème de la guilde, sinon la caisse de marchandises
function RB.Icon()
    local brand = ns.Brand and ns.Brand()
    return brand and brand.minimap or ns.NEUTRAL_ICON, brand and true or false
end

local function StatusColor(status)
    if status == "now" then return "3fd35c" end
    if status == "soon" then return "ffbf33" end
    if status == "later" then return "f26659" end
    return "b3b3b3"
end

local function Hex(c) return ("%02x%02x%02x"):format(c[1] * 255, c[2] * 255, c[3] * 255) end

---------------------------------------------------------------------------
-- Petits éléments
---------------------------------------------------------------------------
local function TabButton(parent, text)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(28)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    b.bg:SetColorTexture(1, 1, 1, 0.04)
    b.line = b:CreateTexture(nil, "ARTWORK")
    b.line:SetHeight(2)
    b.line:SetPoint("BOTTOMLEFT", 6, 0)
    b.line:SetPoint("BOTTOMRIGHT", -6, 0)
    b.line:SetColorTexture(1, 0.82, 0, 1)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    b.text:SetPoint("CENTER", 0, 1)
    b.text:SetText(text)
    b:SetWidth(math.max(110, b.text:GetStringWidth() + 36))
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 0.82, 0, 0.08)
    function b:SetSelected(on)
        self.line:SetShown(on)
        self.bg:SetColorTexture(1, 1, 1, on and 0.10 or 0.04)
        if on then self.text:SetTextColor(1, 1, 1) else self.text:SetTextColor(1, 0.82, 0) end
    end
    return b
end

-- Menu déroulant des métiers : menu moderne du jeu, sinon un bouton qui ouvre un menu contextuel
local function ProfDropdown(parent, onPick)
    local ok, dd = pcall(CreateFrame, "DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
    if ok and dd and dd.SetupMenu then
        dd:SetWidth(190)
        dd:SetupMenu(function(_, root)
            for _, p in ipairs(Book.MyProfessions()) do
                root:CreateRadio(("|T%s:16:16:0:0|t %s"):format(p.icon or "", p.name), function() return state.prof == p.key end,
                    function() onPick(p.key) end)
            end
        end)
        function dd:Sync() if self.GenerateMenu then self:GenerateMenu() end end
        return dd
    end
    local b = W.Button(parent, "", 190, 22)
    function b:Sync()
        for _, p in ipairs(Book.MyProfessions()) do
            if p.key == state.prof then self:SetText(("|T%s:16:16:0:0|t %s"):format(p.icon or "", p.name)) end
        end
    end
    b:SetScript("OnClick", function(self)
        local profs = Book.MyProfessions()
        if MenuUtil and MenuUtil.CreateContextMenu then
            MenuUtil.CreateContextMenu(self, function(_, root)
                for _, p in ipairs(profs) do
                    root:CreateRadio(p.name, function() return state.prof == p.key end, function() onPick(p.key) end)
                end
            end)
            return
        end
        -- dernier recours : métier suivant
        for i, p in ipairs(profs) do
            if p.key == state.prof then
                local n = profs[i % #profs + 1]
                if n then onPick(n.key) end
                return
            end
        end
        if profs[1] then onPick(profs[1].key) end
    end)
    return b
end

---------------------------------------------------------------------------
-- Fiche (panneau de droite) : lignes de types variés
---------------------------------------------------------------------------
local function Line(kind, t) t.kind = kind return t end

local function NpcLine(id, extra)
    local place = Book.NpcPlace(id)
    local row = ns.RecipeDB.npc[id]
    local lv = ""
    if row and row[6] and row[6] > 0 and extra ~= false then
        lv = row[6] == row[7] and (" " .. (L["(niv. %d)"]):format(row[6])) or (" " .. (L["(niv. %d-%d)"]):format(row[6], row[7]))
    end
    return Line("line", { text = Book.NpcName(id) .. "|cff9d9d9d" .. lv .. "|r", sub = Book.PlaceText(place), place = place,
        label = Book.NpcName(id), icon = place and place.x and "Interface\\Minimap\\Tracking\\None" or nil })
end

local function TrainersFor(k, req, max)
    local out = {}
    local needCap = req or 0
    for _, e in ipairs(Book.TrainerNpcs(k)) do
        local r = Book.RANKS[e.rank]
        if r and r.cap >= needCap then out[#out + 1] = e end
    end
    local here = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    for _, e in ipairs(out) do
        e.place = Book.NpcPlace(e.id)
        e.zoneRank = (e.place and e.place.map == here) and 0 or 1
    end
    table.sort(out, function(a, b)
        if a.zoneRank ~= b.zoneRank then return a.zoneRank < b.zoneRank end
        if a.rank ~= b.rank then return a.rank < b.rank end
        return Book.PlaceText(a.place) < Book.PlaceText(b.place)
    end)
    while #out > (max or 6) do table.remove(out) end
    return out
end

local function DetailLines(e)
    local out = {}
    local k = e.k
    local skill = Book.Skill(k)
    if e.kind == "npc" then
        local r = Book.RANKS[e.rank]
        out[#out + 1] = Line("head", { icon = Data.ProfIcon(k), text = Book.NpcName(e.id),
            sub = (L["Maître de %s · %s, jusqu'à %d"]):format(Data.ProfName(k), Book.RankName(e.rank), r and r.cap or 0) })
        out[#out + 1] = Line("title", { text = L["Où le trouver"] })
        local place = Book.NpcPlace(e.id)
        out[#out + 1] = Line("line", { text = Book.PlaceText(place), sub = place and place.x and L["Cliquer pour placer un repère sur la carte"] or nil,
            place = place, label = Book.NpcName(e.id), icon = "Interface\\Minimap\\Tracking\\None" })
        if r then
            out[#out + 1] = Line("text", { text = (L["Enseigne le rang %s : compétence jusqu'à %d (à partir de %d)."]):format(Book.RankName(e.rank), r.cap, r.from) })
        end
        if e.captured then out[#out + 1] = Line("text", { text = L["|cff9d9d9dMaître vu en jeu par vous ou un membre de la guilde.|r"] }) end
        return out
    end

    local status = e.known and "known" or Book.Status(e.req, skill)
    local reqText = e.req and (L["Nécessite %s (%d)"]):format(Data.ProfName(k), e.req) or (L["Nécessite %s"]):format(Data.ProfName(k))
    local icon = e.icon
    if e.kind == "item" then icon = Data.ItemIcon(e.item) end
    out[#out + 1] = Line("head", { icon = icon, text = e.name or L["Chargement…"], color = e.kind == "item" and { Data.ItemColor(e.item) } or nil,
        sub = ("|cff%s%s|r"):format(StatusColor(status), reqText), item = e.item, spell = (e.kind ~= "item") and e.id or nil })
    local stText
    if e.known then stText = L["|cff9d9d9dDéjà apprise par ce personnage.|r"]
    elseif status == "now" then stText = L["|cff3fd35cDisponible maintenant : votre compétence suffit.|r"]
    elseif status == "soon" then stText = (L["|cffffbf33Bientôt disponible : encore %d point(s) de compétence.|r"]):format(e.req - skill)
    elseif status == "later" then stText = (L["|cfff26659Pas encore disponible : encore %d points de compétence.|r"]):format(e.req - skill)
    else stText = L["|cffb3b3b3Compétence requise inconnue.|r"] end
    out[#out + 1] = Line("text", { text = stText })

    if e.kind == "trainer" then
        if e.cost and e.cost > 0 then
            out[#out + 1] = Line("text", { text = (L[e.costApprox and "Coût chez le maître : environ %s" or "Coût chez le maître : %s"]):format(ns.Money(e.cost)) })
        end
        if e.refSkill then
            out[#out + 1] = Line("text", { text = L["|cff9d9d9dCompétence requise reprise des maîtres classiques, à confirmer sur WoW Forever.|r"] })
        end
        if e.ref then
            out[#out + 1] = Line("text", { text = L["|cff9d9d9dListe de référence : dès qu'un membre de la guilde parle à un maître de ce métier, la liste lue chez lui la remplace.|r"] })
        end
        if e.source then out[#out + 1] = Line("text", { text = e.source }) end
        local ts = TrainersFor(k, e.req, 6)
        out[#out + 1] = Line("title", { text = L["Maîtres qui l'enseignent"] })
        if #ts == 0 then out[#out + 1] = Line("text", { text = L["|cff9d9d9dAucun maître connu pour votre faction. Voir l'onglet « Trouver un maître ».|r"] }) end
        for _, t in ipairs(ts) do
            local l = NpcLine(t.id, false)
            l.text = l.text .. " |cff9d9d9d· " .. Book.RankName(t.rank) .. "|r"
            out[#out + 1] = l
        end
        return out
    end

    if e.kind == "game" then
        out[#out + 1] = Line("title", { text = L["Comment l'obtenir"] })
        out[#out + 1] = Line("text", { text = e.source or L["Le jeu ne précise pas la source de cette recette."] })
        return out
    end

    -- objet de recette : toutes ses sources
    local r = e.row
    if r[3] and r[3] > 0 then
        out[#out + 1] = Line("text", { text = (L["Réputation : %s, %s"]):format(Book.FactionName(r[3]), Book.StandingName(r[4])) })
    end
    if r[5] and r[5] > 0 and not e.fv then out[#out + 1] = Line("text", { text = (L["Prix chez le marchand : %s"]):format(ns.Money(r[5])) }) end
    if e.fv then
        -- marchands relevés sur WoW Forever, avec leur prix
        out[#out + 1] = Line("title", { text = L["Vendu par"] })
        for i = 1, #e.fv, 2 do
            local l = NpcLine(e.fv[i], false)
            if e.fv[i + 1] and e.fv[i + 1] > 0 then l.text = l.text .. " |cff9d9d9d· " .. ns.Money(e.fv[i + 1]) .. "|r" end
            out[#out + 1] = l
        end
    elseif r.v then
        out[#out + 1] = Line("title", { text = L["Vendu par"] })
        local shown = 0
        for i = 1, #r.v, 2 do
            local row = ns.RecipeDB.npc[r.v[i]]
            if row and Book.FactionOK(row[2]) then
                local l = NpcLine(r.v[i], false)
                if r.v[i + 1] == 1 then l.text = l.text .. " |cffffbf33" .. L["(stock limité)"] .. "|r" end
                out[#out + 1] = l
                shown = shown + 1
            end
        end
        if shown == 0 then out[#out + 1] = Line("text", { text = L["|cff9d9d9dSeulement chez des marchands de l'autre faction.|r"] }) end
    end
    if r.d then
        out[#out + 1] = Line("title", { text = L["Butin sur"] })
        for i = 1, #r.d, 2 do
            local l = NpcLine(r.d[i])
            local ch = r.d[i + 1] / 10
            l.text = l.text .. (" |cff9d9d9d· %s%%|r"):format(ch >= 1 and ("%d"):format(ch) or ("%.1f"):format(ch))
            out[#out + 1] = l
        end
    end
    if r.w then
        out[#out + 1] = Line("title", { text = L["Butin aléatoire"] })
        out[#out + 1] = Line("text", { text = (L["Sur les monstres de niveau %d à %d, partout dans le monde (%d créatures)."]):format(r.w[1], r.w[2], r.w[3]) })
    end
    if r.q then
        out[#out + 1] = Line("title", { text = L["Récompense de quête"] })
        for _, qid in ipairs(r.q) do
            local qrow = ns.RecipeDB.quest[qid]
            local giver = qrow and qrow[2] or 0
            if giver > 0 then
                local l = NpcLine(giver, false)
                l.text = Book.QuestName(qid) .. "|cff9d9d9d · " .. Book.NpcName(giver) .. "|r"
                out[#out + 1] = l
            else
                out[#out + 1] = Line("line", { text = Book.QuestName(qid) })
            end
        end
    end
    if r.o then
        out[#out + 1] = Line("title", { text = L["Coffres"] })
        out[#out + 1] = Line("text", { text = table.concat(r.o, ", ") })
    end
    if r.c then
        out[#out + 1] = Line("title", { text = L["Contenu de"] })
        for _, id in ipairs(r.c) do
            out[#out + 1] = Line("line", { text = Data.ItemName(id) or ("#" .. id), itemIcon = id, item = id })
        end
    end
    if not (e.fv or r.v or r.d or r.w or r.q or r.o or r.c) then
        out[#out + 1] = Line("title", { text = L["Comment l'obtenir"] })
        out[#out + 1] = Line("text", { text = L["|cff9d9d9dRecette propre à WoW Forever : sa source n'est pas encore connue (butin, quête ou marchand pas encore relevé).|r"] })
    end
    return out
end

local function LineHeight(d)
    if d.kind == "head" then return 58 end
    if d.kind == "title" then return 26 end
    if d.kind == "line" then return d.sub and 34 or 22 end
    -- texte : hauteur estimée d'après la largeur du panneau
    local width = detail and detail.box:GetWidth() or 300
    local perLine = math.max(20, math.floor((width - 24) / 5.6))
    local text = (d.text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    local chars = select(2, text:gsub("[^\128-\191]", ""))   -- caractères (et non octets UTF-8)
    return 10 + 13 * math.max(1, math.ceil(chars / perLine))
end

---------------------------------------------------------------------------
-- Construction du panneau
---------------------------------------------------------------------------
-- En-tête : dans la fenêtre des métiers, le titre est porté par la fenêtre du jeu (à côté de son portrait),
-- on ne garde que la ligne « métier · compétence », décalée pour laisser la place au portrait.
function RB.HeaderLayout(inProfessions)
    if not panel then return end
    panel.title:ClearAllPoints()
    panel.subtitle:ClearAllPoints()
    if inProfessions then
        panel.title:Hide()
        panel.subtitle:SetPoint("TOPLEFT", 62, -24)
    else
        panel.title:Show()
        panel.title:SetPoint("TOPLEFT", 16, -14)
        panel.subtitle:SetPoint("TOPLEFT", panel.title, "BOTTOMLEFT", 0, -5)
    end
    panel.subtitle:SetPoint("RIGHT", panel.ddLabel, "LEFT", -12, 0)
end

local function Build()
    panel = CreateFrame("Frame", "ComptoirDeGuildeRecettes", UIParent)
    panel:Hide()
    panel:EnableMouse(true)
    panel:SetScript("OnMouseWheel", function() end)

    local bg = panel:CreateTexture(nil, "BACKGROUND", nil, -8)
    bg:SetAllPoints()
    bg:SetColorTexture(0.055, 0.055, 0.065, 0.98)

    -- En-tête : titre, métier et progression, menu des métiers (pas de logo : le portrait de la fenêtre suffit)
    local title = W.Text(panel, "GameFontNormalLarge", L["Le comptoir des recettes"])
    panel.title = title
    panel.subtitle = W.Text(panel, "GameFontHighlightSmall", "")
    panel.subtitle:SetWordWrap(false)

    panel.dd = ProfDropdown(panel, function(k) RB.SetProf(k) end)
    panel.dd:SetPoint("TOPRIGHT", -16, -18)
    local ddLabel = W.Text(panel, "GameFontDisableSmall", L["Métier"], "RIGHT")
    ddLabel:SetPoint("RIGHT", panel.dd, "LEFT", -8, 0)
    panel.ddLabel = ddLabel
    RB.HeaderLayout(false)

    -- Onglets
    panel.tabs = {}
    for i, t in ipairs(TABS) do
        local b = TabButton(panel, L[t.label])
        if i == 1 then b:SetPoint("TOPLEFT", 14, -62) else b:SetPoint("LEFT", panel.tabs[i - 1], "RIGHT", 4, 0) end
        b:SetScript("OnClick", function()
            PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
            state.tab = t.key
            state.sel = nil
            Refresh(true)
        end)
        panel.tabs[i] = b
    end
    local sep = panel:CreateTexture(nil, "ARTWORK")
    sep:SetHeight(1)
    sep:SetPoint("TOPLEFT", panel.tabs[1], "BOTTOMLEFT", -4, 0)
    sep:SetPoint("RIGHT", -14, 0)
    sep:SetColorTexture(1, 0.82, 0, 0.25)

    -- Recherche et « Masquer les acquis »
    local search = CreateFrame("EditBox", nil, panel, "SearchBoxTemplate")
    search:SetSize(240, 20)
    search:SetPoint("TOPLEFT", panel.tabs[1], "BOTTOMLEFT", 6, -10)
    search:SetAutoFocus(false)
    if search.Instructions then search.Instructions:SetText(L["Rechercher…"]) end
    search:HookScript("OnTextChanged", function(self)
        local q = self:GetText() or ""
        if q == state.query then return end
        state.query = q
        ns.Debounce("bookSearch", 0.25, function() Refresh(true) end)
    end)
    panel.search = search

    local hide = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
    hide:SetSize(24, 24)
    hide:SetPoint("TOPRIGHT", -150, -96)
    local hideLabel = W.Text(panel, "GameFontHighlight", L["Masquer les acquis"])
    hideLabel:SetPoint("LEFT", hide, "RIGHT", 2, 0)
    hide:SetScript("OnClick", function(self)
        Settings().hideKnown = self:GetChecked() and true or false
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        Refresh(true)
    end)
    W.SetTooltip(hide, L["Masquer les acquis"], L["Cache les recettes que ce personnage connaît déjà (et, dans « Trouver un maître », les rangs déjà atteints)."])
    panel.hide = hide
    panel.count = W.Text(panel, "GameFontDisableSmall", "", "RIGHT")
    panel.count:SetPoint("RIGHT", hide, "LEFT", -14, 0)
    panel.count:SetPoint("LEFT", search, "RIGHT", 12, 0)
    panel.count:SetWordWrap(false)

    -- Liste (gauche) et fiche (droite)
    local left = W.Pane(panel)
    left:SetPoint("TOPLEFT", 12, -128)
    left:SetPoint("BOTTOMLEFT", 12, 12)
    panel.left = left
    local right = W.Pane(panel)
    right:SetPoint("TOPLEFT", left, "TOPRIGHT", 6, 0)
    right:SetPoint("BOTTOMRIGHT", -12, 12)
    panel.right = right
    panel.empty = W.Empty(left)
    panel.empty:SetPoint("TOPLEFT", 28, -50)
    panel.empty:SetPoint("TOPRIGHT", -28, -50)
    panel.rightEmpty = W.Empty(right)
    panel.rightEmpty:SetPoint("TOPLEFT", 30, -120)
    panel.rightEmpty:SetPoint("TOPRIGHT", -30, -120)

    list = W.List(left, 40, function(row)
        W.RowBase(row)
        row.stripe = row:CreateTexture(nil, "BACKGROUND", nil, -1)
        row.stripe:SetAllPoints()
        row.icon = W.Icon(row, 30)
        row.icon:SetPoint("LEFT", 8, 0)
        row.check = row:CreateTexture(nil, "OVERLAY")
        row.check:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
        row.check:SetSize(16, 16)
        row.check:SetPoint("BOTTOMRIGHT", row.icon, "BOTTOMRIGHT", 4, -3)
        row.name = W.Text(row, "GameFontHighlight")
        row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 8, -1)
        row.name:SetPoint("RIGHT", -60, 0)
        row.name:SetWordWrap(false)
        row.sub = W.Text(row, "GameFontHighlightSmall")
        row.sub:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 8, 1)
        row.sub:SetPoint("RIGHT", -60, 0)
        row.sub:SetWordWrap(false)
        row.sub:SetTextColor(0.62, 0.62, 0.62)
        row.badge = W.Text(row, "GameFontNormal", "", "RIGHT")
        row.badge:SetPoint("RIGHT", -12, 0)
        row.toggle = row:CreateTexture(nil, "ARTWORK")
        row.toggle:SetSize(14, 14)
        row.toggle:SetPoint("LEFT", 8, 0)
        row.group = W.Text(row, "GameFontNormal")
        row.group:SetPoint("LEFT", row.toggle, "RIGHT", 6, 0)
        row.group:SetPoint("RIGHT", -10, 0)
        row.group:SetWordWrap(false)
        row.gline = row:CreateTexture(nil, "ARTWORK")
        row.gline:SetHeight(1)
        row.gline:SetPoint("BOTTOMLEFT", 6, 1)
        row.gline:SetPoint("BOTTOMRIGHT", -6, 1)
        row:SetScript("OnClick", function(self)
            local d = self.data
            if d.kind == "group" then
                state.collapsed[d.key] = not state.collapsed[d.key] or nil
                PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
                Refresh(false)
                return
            end
            -- Maj+clic : lien dans le chat
            if IsModifiedClick and IsModifiedClick("CHATLINK") then
                local link
                if d.kind == "item" then link = select(2, C_Item.GetItemInfo(d.item))
                elseif d.kind ~= "npc" and C_Spell and C_Spell.GetSpellLink then link = C_Spell.GetSpellLink(d.id) end
                if link and ChatEdit_InsertLink then ChatEdit_InsertLink(link) return end
            end
            PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
            state.sel = d.kind .. ":" .. d.id
            state.selData = d
            if panel.narrow then panel.showDetail = true Layout() end
            list:Refresh()
            RefreshDetail()
        end)
        row:SetScript("OnEnter", function(self)
            local d = self.data
            if not d or d.kind == "group" then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if d.kind == "item" then GameTooltip:SetItemByID(d.item)
            elseif d.kind == "npc" then
                GameTooltip:SetText(d.name or "?", 1, 1, 1)
                GameTooltip:AddLine((L["Maître de %s · %s"]):format(Data.ProfName(d.k), Book.RankName(d.rank)), 1, 0.82, 0)
                GameTooltip:AddLine(d.placeText or "", 0.8, 0.8, 0.8)
            else
                local ok = pcall(GameTooltip.SetSpellByID, GameTooltip, d.id)
                if not ok then GameTooltip:SetText(d.name or "?", 1, 1, 1) end
            end
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(L["Clic : voir la fiche · Maj+clic : lien dans le chat"], 0.6, 0.6, 0.6)
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", GameTooltip_Hide)
    end, function(row, d)
        local isGroup = d.kind == "group"
        row.toggle:SetShown(isGroup)
        row.group:SetShown(isGroup)
        row.gline:SetShown(isGroup)
        row.icon:SetShown(not isGroup)
        row.name:SetShown(not isGroup)
        row.sub:SetShown(not isGroup)
        row.badge:SetShown(not isGroup)
        row.check:Hide()
        row.stripe:SetColorTexture(1, 1, 1, 0)
        if isGroup then
            row.sel:Hide()
            row.toggle:SetTexture(d.collapsed and "Interface\\Buttons\\UI-PlusButton-Up" or "Interface\\Buttons\\UI-MinusButton-Up")
            local c = d.color or { 1, 0.82, 0 }
            local star = d.next and ("  |cffffd100" .. L["· votre prochain rang"] .. "|r") or ""
            row.group:SetText(("|cff%s%s|r  |cff9d9d9d(%d)|r%s"):format(Hex(c), d.text, d.count, star))
            row.gline:SetColorTexture(c[1], c[2], c[3], 0.35)
            return
        end
        row.sel:SetShown(state.sel == d.kind .. ":" .. d.id)
        row.icon:SetDesaturated(d.known and true or false)
        if d.kind == "item" then
            row.icon:SetTexture(Data.ItemIcon(d.item))
            row.name:SetText(d.name or L["Chargement…"])
            if d.known then row.name:SetTextColor(0.55, 0.55, 0.55) else row.name:SetTextColor(Data.ItemColor(d.item)) end
        elseif d.kind == "npc" then
            row.icon:SetTexture(Data.ProfIcon(d.k))
            row.name:SetText(d.name)
            row.name:SetTextColor(1, 1, 1)
        else
            row.icon:SetTexture(d.icon or Data.ProfIcon(d.k))
            row.name:SetText(d.name or "?")
            if d.known then row.name:SetTextColor(0.55, 0.55, 0.55) else row.name:SetTextColor(1, 1, 1) end
        end
        row.check:SetShown(d.known and true or false)
        if d.kind == "npc" then
            row.sub:SetText(d.placeText or "")
            row.badge:SetText(Book.RankName(d.rank))
            row.badge:SetTextColor(1, 0.82, 0)
        else
            row.sub:SetText(Book.SourceSummary(d))
            row.badge:SetText(d.req and tostring(d.req) or "?")
            local st = d.known and "known" or d.status
            local hex = StatusColor(st)
            row.badge:SetTextColor(tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255)
        end
    end, function(d) return d.kind == "group" and 28 or 40 end)

    -- Fiche
    detail = W.List(right, 24, function(row)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetPoint("LEFT", 10, 0)
        row.text = W.Text(row, "GameFontHighlight")
        row.sub = W.Text(row, "GameFontHighlightSmall")
        row.sub:SetTextColor(0.65, 0.65, 0.65)
        row.hl = row:CreateTexture(nil, "HIGHLIGHT")
        row.hl:SetAllPoints()
        row.hl:SetColorTexture(1, 0.82, 0, 0.07)
        row.pin = row:CreateTexture(nil, "OVERLAY")
        row.pin:SetTexture("Interface\\Minimap\\POIIcons")
        row.pin:SetSize(16, 16)
        row.pin:SetPoint("RIGHT", -10, 0)
        if row.pin.SetAtlas then pcall(row.pin.SetAtlas, row.pin, "Waypoint-MapPin-Untracked") end
        row:RegisterForClicks("LeftButtonUp")
        row:SetScript("OnClick", function(self)
            local d = self.data
            if d and d.place and d.place.x then Book.Waypoint(d.place, d.label) end
        end)
        row:SetScript("OnEnter", function(self)
            local d = self.data
            if not d then return end
            if d.kind == "head" and d.item then
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT") GameTooltip:SetItemByID(d.item) GameTooltip:Show()
            elseif d.kind == "head" and d.spell then
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                if pcall(GameTooltip.SetSpellByID, GameTooltip, d.spell) then GameTooltip:Show() end
            elseif d.kind == "line" and d.item then
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT") GameTooltip:SetItemByID(d.item) GameTooltip:Show()
            elseif d.place and d.place.x then
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText(d.label or "", 1, 1, 1)
                GameTooltip:AddLine(Book.PlaceText(d.place), 0.8, 0.8, 0.8)
                GameTooltip:AddLine(L["Clic : placer un repère sur la carte"], 0.25, 0.83, 0.36)
                GameTooltip:Show()
            end
        end)
        row:SetScript("OnLeave", GameTooltip_Hide)
    end, function(row, d)
        row.text:ClearAllPoints()
        row.sub:ClearAllPoints()
        row.icon:ClearAllPoints()
        row.text:SetFontObject(d.kind == "head" and "GameFontNormalLarge" or d.kind == "title" and "GameFontNormal" or
            d.kind == "text" and "GameFontHighlightSmall" or "GameFontHighlight")
        row.text:SetWordWrap(d.kind == "text" or d.kind == "head")
        row.text:SetText(d.text or "")
        row.text:SetTextColor(1, 1, 1)
        row.sub:SetText(d.sub or "")
        row.sub:SetShown(d.sub ~= nil)
        row.hl:SetShown(d.place and d.place.x and true or false)
        row.pin:SetShown(d.place and d.place.x and true or false)
        row.icon:SetShown(false)
        row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        if d.kind == "head" then
            row.icon:SetSize(44, 44)
            row.icon:SetPoint("LEFT", 10, 0)
            row.icon:SetTexture(d.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
            row.icon:Show()
            row.text:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 10, -2)
            row.text:SetPoint("RIGHT", -10, 0)
            if d.color then row.text:SetTextColor(d.color[1], d.color[2], d.color[3]) end
            row.sub:SetPoint("TOPLEFT", row.text, "BOTTOMLEFT", 0, -4)
            row.sub:SetPoint("RIGHT", -10, 0)
        elseif d.kind == "title" then
            row.text:SetPoint("BOTTOMLEFT", 10, 4)
            row.text:SetPoint("RIGHT", -10, 0)
            row.text:SetTextColor(1, 0.82, 0)
        elseif d.kind == "text" then
            -- hauteur imposée par la ligne (LineHeight) : le texte passe à la ligne au lieu d'être coupé par « … »
            row.text:SetPoint("TOPLEFT", 12, -4)
            row.text:SetPoint("BOTTOMRIGHT", -12, 2)
            if row.text.SetJustifyV then row.text:SetJustifyV("TOP") end
            if row.text.SetMaxLines then row.text:SetMaxLines(0) end
            row.text:SetTextColor(0.9, 0.9, 0.9)
            row.text:SetWordWrap(true)
            row.text:SetText(d.text or "")
        else
            local x = 14
            if d.itemIcon then
                row.icon:SetSize(18, 18)
                row.icon:SetPoint("LEFT", 12, 0)
                row.icon:SetTexture(Data.ItemIcon(d.itemIcon))
                row.icon:Show()
                x = 36
            end
            if d.sub then
                row.text:SetPoint("TOPLEFT", x, -3)
                row.sub:SetPoint("TOPLEFT", row.text, "BOTTOMLEFT", 0, -2)
                row.sub:SetPoint("RIGHT", -32, 0)
            else
                row.text:SetPoint("LEFT", x, 0)
            end
            row.text:SetPoint("RIGHT", -32, 0)
            row.text:SetWordWrap(false)
            row.sub:SetWordWrap(false)
        end
    end, LineHeight)

    -- Retour à la liste quand le panneau est étroit
    panel.back = W.Button(right, L["← Retour à la liste"], 150, 22)
    panel.back:SetPoint("BOTTOMLEFT", 8, 8)
    panel.back:SetScript("OnClick", function() panel.showDetail = false Layout() end)
    panel.back:Hide()

    panel:SetScript("OnSizeChanged", function() Layout() end)
    panel:SetScript("OnShow", function()
        Book.ForgetKnown()
        RB.ApplyIcon()
        Refresh(true)
    end)
    panel:SetScript("OnHide", function() GameTooltip_Hide() end)
end

-- Largeur : liste et fiche côte à côte ; si la place manque, l'une ou l'autre
Layout = function()
    if not panel then return end
    local width = panel:GetWidth() or 0
    panel.narrow = width > 0 and width < 640
    local left, right = panel.left, panel.right
    left:ClearAllPoints()
    right:ClearAllPoints()
    if panel.narrow then
        local showDetail = panel.showDetail and state.selData ~= nil
        left:SetPoint("TOPLEFT", 12, -128)
        left:SetPoint("BOTTOMRIGHT", -12, 12)
        right:SetPoint("TOPLEFT", 12, -128)
        right:SetPoint("BOTTOMRIGHT", -12, 12)
        left:SetShown(not showDetail)
        right:SetShown(showDetail)
        panel.back:SetShown(showDetail)
        detail.box:SetPoint("BOTTOMRIGHT", -16, 36)
    else
        local lw = math.max(300, math.floor((width - 30) * 0.55))
        left:SetPoint("TOPLEFT", 12, -128)
        left:SetPoint("BOTTOMLEFT", 12, 12)
        left:SetWidth(lw)
        right:SetPoint("TOPLEFT", left, "TOPRIGHT", 6, 0)
        right:SetPoint("BOTTOMRIGHT", -12, 12)
        left:Show()
        right:Show()
        panel.back:Hide()
        detail.box:SetPoint("BOTTOMRIGHT", -16, 4)
    end
    -- le texte « Masquer les acquis » et la recherche se partagent la ligne
    panel.search:SetWidth(math.max(140, math.min(260, width - 420)))
end

function RB.ApplyIcon()
    if not panel then return end
    local tex, round = RB.Icon()
    if RB.sideTab and RB.sideTab.Icon then
        RB.sideTab.Icon:SetTexture(tex)
        if round then RB.sideTab.Icon:SetTexCoord(0, 1, 0, 1) else RB.sideTab.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    end
    if RB.ApplyHeader then RB.ApplyHeader() end
end

local function EmptyText(k, info)
    local name = Data.ProfName(k)
    local q = ns.Trim(state.query) ~= ""
    if q then return L["Aucun résultat pour cette recherche."] end
    if state.tab ~= "find" and Book.GATHER_ONLY[k] then
        return (L["%s n'a pas de recettes à apprendre.\n\nL'onglet « Trouver un maître » indique où progresser."]):format(name)
    end
    if state.tab == "trainer" and (info.total or 0) == 0 then
        return (L["Aucune recette de maître connue pour %s."]):format(name)
    end
    if state.tab == "recipes" and (info.total or 0) == 0 then
        return (L["Aucune recette à trouver connue pour %s."]):format(name)
    end
    if state.tab == "find" then
        return (L["Aucun maître de %s connu pour votre faction."]):format(name)
    end
    if Settings().hideKnown and (info.known or 0) > 0 then
        return L["Tout est appris ! Décochez « Masquer les acquis » pour revoir les recettes connues."]
    end
    return L["Rien à afficher."]
end

RefreshDetail = function()
    if not panel then return end
    local d = state.selData
    if not d then
        detail:SetData({})
        panel.rightEmpty:SetText(L["Choisissez une ligne pour voir comment l'obtenir."])
        panel.rightEmpty:Show()
        return
    end
    panel.rightEmpty:Hide()
    local ok, lines = pcall(DetailLines, d)
    if not ok then ns.Error(lines) lines = {} end
    detail:SetData(lines)
end

Refresh = function(rebuild)
    if not panel or not panel:IsShown() then return end
    local profs = Book.MyProfessions()
    local valid = false
    for _, p in ipairs(profs) do if p.key == state.prof then valid = true end end
    if not valid then state.prof = profs[1] and profs[1].key or nil end
    for i, t in ipairs(TABS) do panel.tabs[i]:SetSelected(state.tab == t.key) end
    panel.hide:SetChecked(Settings().hideKnown)
    if panel.dd.Sync then panel.dd:Sync() end
    local k = state.prof
    if not k then
        panel.subtitle:SetText(L["Aucun métier"])
        list:SetData({})
        panel.count:SetText("")
        panel.empty:SetText(L["Vous n'avez pas encore de métier : apprenez-en un auprès d'un maître pour voir ses recettes ici."])
        panel.empty:Show()
        state.selData = nil
        RefreshDetail()
        return
    end
    local data, info = Book.Build(k, { tab = state.tab, query = state.query, hideKnown = Settings().hideKnown, collapsed = state.collapsed })
    local skill, max = Book.Skill(k)
    panel.subtitle:SetText(("|cffffffff%s|r  ·  %s"):format(Data.ProfName(k), (L["compétence %d / %d"]):format(skill, max)))
    if state.tab == "find" then
        panel.count:SetText((L["%d maître(s)"]):format(info.total or 0))
    else
        panel.count:SetText((L["%d / %d apprises"]):format(info.known or 0, info.total or 0))
    end
    list:SetData(data, not rebuild)
    local has = false
    for _, d in ipairs(data) do if d.kind ~= "group" then has = true break end end
    panel.empty:SetShown(not has and #data == 0)
    if not has and #data == 0 then panel.empty:SetText(EmptyText(k, info)) end
    -- la fiche suit la ligne choisie si elle est encore là
    local still
    for _, d in ipairs(data) do if d.kind ~= "group" and (d.kind .. ":" .. d.id) == state.sel then still = d end end
    if still then state.selData = still
    elseif rebuild then state.selData = nil state.sel = nil end
    Layout()
    RefreshDetail()
end

function RB.SetTab(tab)
    state.tab = tab
    state.sel, state.selData = nil, nil
    Refresh(true)
end

-- Ouvre la fiche d'une ligne (premier résultat si d est absent) : sert aux tests et aux raccourcis
function RB.Select(d)
    if not d and list and list.box and list.box.rows then
        for _, row in ipairs(list.box.rows) do
            if row.data and row.data.kind ~= "group" then d = row.data break end
        end
    end
    if not d then return false end
    state.sel = d.kind .. ":" .. d.id
    state.selData = d
    RefreshDetail()
    return true
end

function RB.SetProf(k)
    state.prof = k
    state.sel, state.selData = nil, nil
    state.collapsed = {}
    Book.RequestItems(k)
    Refresh(true)
end

---------------------------------------------------------------------------
-- Intégration à la fenêtre des métiers du jeu
---------------------------------------------------------------------------
local hidden = {}
local opening = false

local function NativePages()
    local PF = ProfessionsFrame
    local out = {}
    if not PF then return out end
    for _, key in ipairs({ "BookPage", "CraftingPage", "SpecPage", "OrdersPage" }) do
        if PF[key] then out[#out + 1] = PF[key] end
    end
    return out
end

local function SetNativeTabsChecked(on)
    local PF = ProfessionsFrame
    if not PF then return end
    if PF.ProfessionsOverviewTab and PF.ProfessionsOverviewTab.SetChecked and not on then PF.ProfessionsOverviewTab:SetChecked(false) end
    for _, t in ipairs(PF.rightProfessionTabs or {}) do
        if t.SetChecked and not on then t:SetChecked(false) end
    end
end

local function SideTabChecked(on)
    local t = RB.sideTab
    if not t then return end
    if t.SetChecked then pcall(t.SetChecked, t, on) end
    if t.selectedGlow then t.selectedGlow:SetShown(on) end
end

local function RestorePages()
    for page, alpha in pairs(hidden) do page:SetAlpha(alpha) end
    wipe(hidden)
end

-- Portrait et titre de la fenêtre des métiers : le jeu y laisse le dernier métier ouvert (ex. « Cuisine »).
-- Pendant que le comptoir est affiché, on y met le nom et l'icône du comptoir, puis on remet ceux du jeu.
local saved
local heading = false
local function Portrait(PF)
    return PF.PortraitContainer and PF.PortraitContainer.portrait or PF.portrait
end
local function TitleText(PF)
    if PF.GetTitleText then return PF:GetTitleText() end
    return PF.TitleContainer and PF.TitleContainer.TitleText or PF.TitleText
end

local function ApplyHeader()
    local PF = ProfessionsFrame
    if not PF or host ~= "professions" then return end
    local portrait, title = Portrait(PF), TitleText(PF)
    if not saved then
        saved = { tex = portrait and portrait.GetTexture and portrait:GetTexture(), title = title and title.GetText and title:GetText() }
    end
    heading = true
    -- le panneau couvre le bas du portrait (il est au-dessus de tout le reste de la fenêtre) :
    -- on remonte le portrait, puis le cadre (anneau doré) et le bouton de fermeture, juste au-dessus du panneau
    local base = panel and panel:GetFrameLevel() or (PF:GetFrameLevel() + 400)
    for i, key in ipairs({ "PortraitContainer", "NineSlice", "CloseButton" }) do
        local f = PF[key]
        if f and f.SetFrameLevel and f.GetFrameLevel then
            saved.levels = saved.levels or {}
            if saved.levels[key] == nil then saved.levels[key] = f:GetFrameLevel() end
            f:SetFrameLevel(math.min(9999, base + i))
        end
    end
    local tex = RB.Icon()
    if PF.SetPortraitToAsset then pcall(PF.SetPortraitToAsset, PF, tex)
    elseif portrait and portrait.SetTexture then portrait:SetTexture(tex) end
    if PF.SetTitle then pcall(PF.SetTitle, PF, L["Le comptoir des recettes"])
    elseif title and title.SetText then title:SetText(L["Le comptoir des recettes"]) end
    heading = false
end

-- Le jeu remet son portrait ou son titre pendant que le comptoir est ouvert : on note sa valeur
-- (pour la remettre à la fermeture) et on réaffiche ceux du comptoir.
local function OnNativeHeader(field, value)
    if heading or host ~= "professions" or not saved then return end
    saved[field] = value
    ApplyHeader()
end
RB.ApplyHeader = ApplyHeader

local function RestoreHeader()
    local PF = ProfessionsFrame
    local s = saved
    saved = nil
    if not PF or not s then return end
    local portrait, title = Portrait(PF), TitleText(PF)
    for key, level in pairs(s.levels or {}) do
        if PF[key] and PF[key].SetFrameLevel then PF[key]:SetFrameLevel(level) end
    end
    if s.tex then
        if PF.SetPortraitToAsset then pcall(PF.SetPortraitToAsset, PF, s.tex)
        elseif portrait and portrait.SetTexture then portrait:SetTexture(s.tex) end
    end
    if s.title then
        if PF.SetTitle then pcall(PF.SetTitle, PF, s.title)
        elseif title and title.SetText then title:SetText(s.title) end
    end
end

function RB.CloseInProfessions()
    if host ~= "professions" then return end
    host = nil
    RestorePages()
    RestoreHeader()
    SideTabChecked(false)
    if panel then panel:Hide() end
end

local function CurrentProfessionKey()
    local base = C_TradeSkillUI and C_TradeSkillUI.GetBaseProfessionInfo and C_TradeSkillUI.GetBaseProfessionInfo()
    local k = base and base.professionID
    local mine = ns.Scanner and ns.Scanner.MyProfessions() or {}
    if k and mine[k] then return k end
    if base and base.professionName then
        local byName = Book.ProfKeyByName(base.professionName)
        if byName and mine[byName] then return byName end
    end
    return nil
end

function RB.OpenInProfessions()
    local PF = ProfessionsFrame
    if not PF or not ns.db then return false end
    if not panel then Build() end
    opening = true
    if standalone and standalone:IsShown() then standalone:Hide() end
    panel:SetParent(PF)
    panel:ClearAllPoints()
    panel:SetPoint("TOPLEFT", PF, "TOPLEFT", 3, -22)
    panel:SetPoint("BOTTOMRIGHT", PF, "BOTTOMRIGHT", -3, 3)
    panel:SetFrameStrata(PF:GetFrameStrata())
    -- au-dessus de tous les éléments de la fenêtre du jeu (masqués), pour recevoir les clics à leur place
    panel:SetFrameLevel(math.min(9000, PF:GetFrameLevel() + 400))
    for _, page in ipairs(NativePages()) do
        if hidden[page] == nil then hidden[page] = page:GetAlpha() end
        page:SetAlpha(0)
    end
    SetNativeTabsChecked(false)
    SideTabChecked(true)
    host = "professions"
    ApplyHeader()
    RB.HeaderLayout(true)
    state.prof = CurrentProfessionKey() or state.prof
    if state.prof then Book.RequestItems(state.prof) end
    panel.showDetail = false
    if panel:IsShown() then Refresh(true) else panel:Show() end
    opening = false
    return true
end

-- Place notre onglet sous le dernier onglet de métier visible, sur le côté de la fenêtre
-- Option « Comptoir des recettes » (Mes métiers) : décochée, plus d'onglet dans la fenêtre des métiers
-- ni de Maj+clic sur la minicarte. La commande /comptoir recettes l'ouvre quand même.
function RB.Enabled()
    return not (ns.db and ns.db.settings and ns.db.settings.recipeBook == false)
end

local function PositionSideTab()
    local t, PF = RB.sideTab, ProfessionsFrame
    if not t or not PF then return end
    t:SetShown(RB.Enabled())
    if PF.rightProfessionTabs then
        local last = PF.ProfessionsOverviewTab
        local prev
        for _, tab in ipairs(PF.rightProfessionTabs) do
            if tab:IsShown() then prev = last last = tab end
        end
        if last then
            -- même écart qu'entre les onglets du jeu
            local gap = 4
            if prev and prev:GetBottom() and last:GetTop() then
                gap = math.max(0, math.min(24, math.floor(prev:GetBottom() - last:GetTop() + 0.5)))
            end
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -gap)
        end
    elseif PF.TabSystem then
        t:ClearAllPoints()
        t:SetPoint("LEFT", PF.TabSystem, "RIGHT", 14, 0)
    end
end

local function CreateSideTab(PF)
    local tex, round = RB.Icon()
    local tip = L["Le comptoir des recettes"]
    local ok, tab = pcall(CreateFrame, "Frame", "ComptoirDeGuildeRecettesTab", PF, "LargeSideTabButtonTemplate")
    if ok and tab and tab.Icon and PF.rightProfessionTabs then
        tab.Icon:SetTexture(tex)
        if round then tab.Icon:SetTexCoord(0, 1, 0, 1) end
        tab.tooltipText = tip
        if tab.SetFillToInterior then pcall(tab.SetFillToInterior, tab, true) end
        if tab.SetChecked then pcall(tab.SetChecked, tab, false) end
        local handler = function(self, button, upInside)
            if button == "LeftButton" and upInside ~= false then ns.Try(RB.OpenInProfessions) end
        end
        if tab.SetCustomOnMouseUpHandler then
            tab:SetCustomOnMouseUpHandler(handler)
        else
            tab:EnableMouse(true)
            tab:SetScript("OnMouseUp", function(self, button) handler(self, button, self:IsMouseOver()) end)
        end
        if not tab:GetScript("OnEnter") then
            tab:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_RIGHT") GameTooltip:SetText(tip, 1, 1, 1) GameTooltip:Show() end)
            tab:SetScript("OnLeave", GameTooltip_Hide)
        end
        tab:SetFrameLevel(math.min(9500, PF:GetFrameLevel() + 500))
        tab:Show()
        return tab
    end
    if ok and tab then tab:Hide() end
    -- secours : bouton rond avec l'icône
    local b = CreateFrame("Button", "ComptoirDeGuildeRecettesButton", PF)
    b:SetSize(40, 40)
    b.Icon = b:CreateTexture(nil, "ARTWORK")
    b.Icon:SetSize(30, 30)
    b.Icon:SetPoint("CENTER")
    b.Icon:SetTexture(tex)
    if not round then b.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    local border = b:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(66, 66)
    border:SetPoint("TOPLEFT", -2, 2)
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    b.selectedGlow = b:CreateTexture(nil, "OVERLAY", nil, 1)
    b.selectedGlow:SetTexture("Interface\\Buttons\\CheckButtonHilight")
    b.selectedGlow:SetBlendMode("ADD")
    b.selectedGlow:SetAllPoints(b.Icon)
    b.selectedGlow:Hide()
    b:SetFrameLevel(math.min(9500, PF:GetFrameLevel() + 500))
    b:SetScript("OnClick", function() ns.Try(RB.OpenInProfessions) end)
    b:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_RIGHT") GameTooltip:SetText(tip, 1, 1, 1) GameTooltip:Show() end)
    b:SetScript("OnLeave", GameTooltip_Hide)
    return b
end

local installed = false
function RB.InstallProfessions()
    local PF = ProfessionsFrame
    if installed or not PF then return end
    installed = true
    RB.sideTab = CreateSideTab(PF)
    PositionSideTab()
    PF:HookScript("OnShow", function()
        RB.CloseInProfessions()
        PositionSideTab()
        C_Timer.After(0.05, PositionSideTab)
    end)
    PF:HookScript("OnHide", RB.CloseInProfessions)
    if PF.RefreshRightTabs then hooksecurefunc(PF, "RefreshRightTabs", function() PositionSideTab() end) end
    if PF.RightTabSelected then
        hooksecurefunc(PF, "RightTabSelected", function() if not opening then RB.CloseInProfessions() end end)
    end
    if PF.SetTab then hooksecurefunc(PF, "SetTab", function() if not opening then RB.CloseInProfessions() end end) end
    if PF.SetPortraitToAsset then hooksecurefunc(PF, "SetPortraitToAsset", function(_, tex) OnNativeHeader("tex", tex) end) end
    if PF.SetTitle then hooksecurefunc(PF, "SetTitle", function(_, text) OnNativeHeader("title", text) end) end
    -- un clic sur un onglet du jeu referme le comptoir des recettes
    local natives = { PF.ProfessionsOverviewTab }
    for _, t in ipairs(PF.rightProfessionTabs or {}) do natives[#natives + 1] = t end
    for _, t in ipairs(natives) do
        if t and t.HookScript then t:HookScript("OnMouseDown", function() RB.CloseInProfessions() end) end
    end
end
function RB.ApplyEnabled()
    if not RB.Enabled() then
        RB.CloseInProfessions()
        if standalone and standalone:IsShown() then standalone:Hide() end
    end
    PositionSideTab()
end

-- un autre métier ouvert pendant que le comptoir est affiché : on rend la main à la fenêtre du jeu
ns.On("TRADE_SKILL_SHOW", function() if host == "professions" and not opening then RB.CloseInProfessions() end end)

ns.On("ADDON_LOADED", function(name)
    if name == "Blizzard_Professions" then ns.Try(RB.InstallProfessions) end
end)
ns.On("PLAYER_LOGIN", function()
    if ProfessionsFrame then ns.Try(RB.InstallProfessions) end
end)

---------------------------------------------------------------------------
-- Fenêtre autonome (sans la fenêtre des métiers)
---------------------------------------------------------------------------
function RB.OpenStandalone(tab)
    if not ns.db then return end
    if not panel then Build() end
    if not standalone then
        standalone = W.Window("ComptoirDeGuildeRecettesFrame", UIParent, 860, 600, "Le Comptoir de Guilde")
        standalone:SetPoint("CENTER", 0, 30)
        standalone:SetMovable(true)
        standalone:RegisterForDrag("LeftButton")
        standalone:SetScript("OnDragStart", standalone.StartMoving)
        standalone:SetScript("OnDragStop", standalone.StopMovingOrSizing)
        standalone:SetFrameStrata("HIGH")
        tinsert(UISpecialFrames, "ComptoirDeGuildeRecettesFrame")
        standalone:HookScript("OnHide", function() if host == "window" then host = nil panel:Hide() end end)
    end
    RB.CloseInProfessions()
    host = "window"
    RB.HeaderLayout(false)
    panel:SetParent(standalone)
    panel:ClearAllPoints()
    panel:SetPoint("TOPLEFT", standalone, "TOPLEFT", 3, -22)
    panel:SetPoint("BOTTOMRIGHT", standalone, "BOTTOMRIGHT", -3, 3)
    panel:SetFrameStrata(standalone:GetFrameStrata())
    panel:SetFrameLevel(standalone:GetFrameLevel() + 10)
    if tab then state.tab = tab end
    if state.prof then Book.RequestItems(state.prof) end
    standalone:Show()
    if panel:IsShown() then Refresh(true) else panel:Show() end
end

function RB.Toggle()
    if panel and panel:IsShown() then
        if host == "professions" then RB.CloseInProfessions() elseif standalone then standalone:Hide() end
        return
    end
    if ProfessionsFrame and ProfessionsFrame:IsShown() and RB.OpenInProfessions() then return end
    RB.OpenStandalone()
end

ns.Listen("BOOK_CHANGED", function() if panel and panel:IsShown() then Refresh(false) end end)
ns.Listen("ITEMS_LOADED", function() if panel and panel:IsShown() then Book.ForgetKnown() Refresh(false) end end)
ns.Listen("DATA_CHANGED", function() if panel and panel:IsShown() then ns.Debounce("bookData", 1, function() Refresh(false) end) end end)
ns.Listen("GUILD_READY", function() RB.ApplyIcon() end)
