-- Le Comptoir de Guilde : onglet Catalogue (vue Objets et vue Artisans)
local _, ns = ...
local L = ns.L
local W, Data = ns.W, ns.Data

ns.UI.Register("catalog", function(page)
    page.mode = "items"
    page.prof = nil
    page.cat = nil          -- catégorie choisie dans le menu (nil = toutes)
    page.collapsed = {}     -- [métier] = { [catégorie] = true } : groupes repliés
    -- Page d'un artisan (vue Artisans) : ses recettes, rangées par catégorie comme la vue Objets
    page.artisan = nil      -- nom complet de l'artisan ouvert, nil = liste des membres
    page.aprof = nil        -- métier affiché sur sa page
    page.aSel = nil         -- recette choisie sur sa page

    -- Métier et recette « courants » : ceux de la page d'artisan si elle est ouverte
    local function CurProf() if page.artisan then return page.aprof end return page.prof end
    local function SelRid() if page.artisan then return page.aSel end return page.selRid end
    local function SetSel(rid) if page.artisan then page.aSel = rid else page.selRid = rid end end

    ---------------------------------------------------------------------
    -- Barre d'outils : recherche, filtres de métier, bascule de vue
    ---------------------------------------------------------------------
    local search = CreateFrame("EditBox", nil, page, "SearchBoxTemplate")
    search:SetSize(240, 20)
    search:SetPoint("TOPLEFT", 70, -34)
    search:SetAutoFocus(false)
    page.search = search

    local chips = CreateFrame("Frame", nil, page)
    chips:SetSize(300, 24)
    chips:SetPoint("LEFT", search, "RIGHT", 12, 0)
    chips.pool = {}

    local modeItems = W.Button(page, L["Objets"], 84, 22)
    local modeMembers = W.Button(page, L["Artisans"], 84, 22)
    modeMembers:SetPoint("TOPRIGHT", -14, -32)
    modeItems:SetPoint("RIGHT", modeMembers, "LEFT", -4, 0)
    W.SetTooltip(modeItems, L["Objets"], L["Chercher ce que la guilde sait fabriquer."])
    W.SetTooltip(modeMembers, L["Artisans"], L["Parcourir les membres et toutes leurs recettes."])

    ---------------------------------------------------------------------
    -- Panneaux
    ---------------------------------------------------------------------
    local left = W.Pane(page)
    left:SetPoint("TOPLEFT", 10, -64)
    left:SetPoint("BOTTOMLEFT", 10, 8)
    left:SetWidth(300)

    local right = W.Pane(page)
    right:SetPoint("TOPLEFT", left, "TOPRIGHT", 6, 0)
    right:SetPoint("BOTTOMRIGHT", -10, 8)

    W.Logo(right)
    local leftEmpty = W.Empty(left)
    -- Petit compteur discret en bas de la liste (vue Artisans)
    local footer = W.Text(left, "GameFontDisableSmall", "", "CENTER")
    footer:SetPoint("BOTTOMLEFT", 8, 6)
    footer:SetPoint("BOTTOMRIGHT", -8, 6)
    footer:SetWordWrap(false)
    footer:Hide()
    local rightEmpty = W.Empty(right)
    rightEmpty:SetPoint("TOPLEFT", 40, -120)
    rightEmpty:SetPoint("TOPRIGHT", -40, -120)

    local Refresh, RefreshRight, OpenArtisan, CloseArtisan

    ---------------------------------------------------------------------
    -- Liste de gauche (recettes ou membres)
    ---------------------------------------------------------------------
    local list   -- déclarée avant : les fonctions de clic ci-dessous y font référence
    list = W.List(left, 40, function(row)
        W.RowBase(row)
        row.icon = W.Icon(row, 30)
        row.icon:SetPoint("LEFT", 6, 0)
        row.name = W.Text(row, "GameFontHighlight")
        row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 8, -1)
        row.name:SetPoint("RIGHT", -24, 0)
        row.name:SetWordWrap(false)
        row.sub = W.Text(row, "GameFontHighlightSmall")
        row.sub:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 8, 1)
        row.sub:SetPoint("RIGHT", -24, 0)
        row.sub:SetWordWrap(false)
        row.sub:SetTextColor(0.62, 0.62, 0.62)
        row.dot = W.StatusDot(row)
        row.dot:SetPoint("RIGHT", -6, 0)
        -- titre de catégorie (comme dans la fenêtre de métier)
        row.toggle = row:CreateTexture(nil, "ARTWORK")
        row.toggle:SetSize(14, 14)
        row.toggle:SetPoint("LEFT", 6, 0)
        row.catText = W.Text(row, "GameFontNormal")
        row.catText:SetPoint("LEFT", row.toggle, "RIGHT", 6, 0)
        row.catText:SetPoint("RIGHT", -8, 0)
        row.catText:SetWordWrap(false)
        row:SetScript("OnClick", function(self)
            if self.data.kind == "cat" then
                local k = self.data.prof
                page.collapsed[k] = page.collapsed[k] or {}
                page.collapsed[k][self.data.cat] = not page.collapsed[k][self.data.cat] or nil
                PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
                Refresh()
                return
            end
            PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
            if not self.data.rid then OpenArtisan(self.data.name, self.data.matches) return end
            SetSel(self.data.rid)
            list:Refresh()
            RefreshRight()
        end)
        row:SetScript("OnEnter", function(self)
            if self.data.rid then Data.ShowRecipeTooltip(self, self.data.rid) end
        end)
        row:SetScript("OnLeave", GameTooltip_Hide)
    end, function(row, d)
        local isCat = d.kind == "cat"
        row.toggle:SetShown(isCat)
        row.catText:SetShown(isCat)
        row.icon:SetShown(not isCat)
        row.name:SetShown(not isCat)
        row.sub:SetShown(not isCat)
        if isCat then
            row.toggle:SetTexture(d.collapsed and "Interface\\Buttons\\UI-PlusButton-Up" or "Interface\\Buttons\\UI-MinusButton-Up")
            row.catText:SetText(("%s  |cff9d9d9d(%d)|r"):format(d.text, d.count))
            row.dot:Hide()
            row.sel:Hide()
            return
        end
        if d.rid then
            row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            row.icon:SetTexture(Data.RecipeIcon(d.rid, d.prof))
            local name = Data.RecipeName(d.rid)
            if name then
                row.name:SetText(name)
                row.name:SetTextColor(Data.RecipeColor(d.rid))
            else
                row.name:SetText(L["Chargement…"])
                row.name:SetTextColor(0.5, 0.5, 0.5)
            end
            local n = #d.entry.crafters
            local sub = (L["%s · %d artisan%s"]):format(Data.ProfName(d.prof), n, n > 1 and "s" or "")
            if d.online > 0 then sub = sub .. (L[" · |cff%s%d en ligne|r"]):format(W.GREEN, d.online) end
            row.sub:SetText(sub)
            row.dot:Hide()
            row.sel:SetShown(SelRid() == d.rid)
        else
            local p = d.profile
            if CLASS_ICON_TCOORDS and p.c and CLASS_ICON_TCOORDS[p.c] then
                row.icon:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
                row.icon:SetTexCoord(unpack(CLASS_ICON_TCOORDS[p.c]))
            else
                row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                row.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
            end
            row.name:SetText(ns.ColoredName(d.name) .. (d.name == ns.me and L[" |cff9d9d9d(vous)|r"] or ""))
            row.name:SetTextColor(1, 1, 1)
            local parts = {}
            for k, prof in pairs(p.p) do
                if k == Data.LOCK then
                    local sk = Data.HasSkill(prof) and tostring(prof.s) or L["oui"]
                    parts[#parts + 1] = ("%s %s"):format(Data.ProfName(k), sk)
                else
                    parts[#parts + 1] = ("%s %d"):format(Data.ProfName(k), prof.s or 0)
                end
            end
            table.sort(parts)
            local sub = table.concat(parts, " · ")
            -- recherche de recettes : nombre de recettes correspondantes de ce membre
            if d.matches then
                sub = ("|cffffd100%s|r · %s"):format((L["%d recette%s"]):format(d.matches, d.matches > 1 and "s" or ""), sub)
            end
            row.sub:SetText(sub)
            row.dot:Show()
            row.dot:SetOnline(Data.IsOnline(d.name))
            row.sel:Hide()
        end
    end, function(d) return d.kind == "cat" and 24 or 40 end)

    ---------------------------------------------------------------------
    -- Menu des catégories (visible quand un métier est filtré dans la vue Objets)
    ---------------------------------------------------------------------
    -- Retour à la liste des artisans (page d'un artisan)
    local back = W.Button(left, "", 280, 22)
    back:SetPoint("TOPLEFT", 8, -6)
    back:SetPoint("RIGHT", -8, 0)
    back.arrow = back:CreateTexture(nil, "OVERLAY")
    back.arrow:SetTexture("Interface\\Buttons\\UI-SpellbookIcon-PrevPage-Up")
    back.arrow:SetSize(20, 20)
    back.arrow:SetPoint("LEFT", 2, 0)
    back:Hide()
    W.SetTooltip(back, L["Artisans"], L["Revenir à la liste des artisans."])
    back:SetScript("OnClick", function()
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        CloseArtisan()
    end)

    local catBtn = W.Button(left, "", 280, 22)
    catBtn:SetPoint("TOPLEFT", 8, -6)
    catBtn:SetPoint("RIGHT", -8, 0)
    catBtn.arrow = catBtn:CreateTexture(nil, "OVERLAY")
    catBtn.arrow:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")
    catBtn.arrow:SetSize(18, 18)
    catBtn.arrow:SetPoint("RIGHT", -4, 0)
    catBtn:Hide()

    local catMenu = CreateFrame("Frame", nil, page, "InsetFrameTemplate")
    catMenu:SetFrameStrata("DIALOG")
    catMenu:SetPoint("TOPLEFT", catBtn, "BOTTOMLEFT", 0, -2)
    catMenu:SetPoint("TOPRIGHT", catBtn, "BOTTOMRIGHT", 0, -2)
    catMenu:EnableMouse(true)
    catMenu:Hide()
    catMenu.bg = catMenu:CreateTexture(nil, "BACKGROUND", nil, -1)
    catMenu.bg:SetAllPoints()
    catMenu.bg:SetColorTexture(0.05, 0.05, 0.06, 0.97)
    local catList = W.List(catMenu, 20, function(row)
        W.RowBase(row)
        row.text = W.Text(row, "GameFontHighlightSmall")
        row.text:SetPoint("LEFT", 8, 0)
        row.text:SetPoint("RIGHT", -6, 0)
        row.text:SetWordWrap(false)
        row:SetScript("OnClick", function(self)
            page.cat = self.data.id
            catMenu:Hide()
            PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
            Refresh()
        end)
    end, function(row, d)
        row.text:SetText(d.name)
        row.sel:SetShown(page.cat == d.id)
    end)
    catBtn:SetScript("OnClick", function()
        if catMenu:IsShown() then catMenu:Hide() return end
        local items = { { id = nil, name = L["Toutes les catégories"] } }
        local k = CurProf()
        -- sur la page d'un artisan, seulement les catégories où il a des recettes
        local present
        if page.artisan then
            present = {}
            local c = Data.Index().cats[k]
            for _, it in ipairs(Data.SearchRecipes("", k, page.artisan)) do
                present[(c and c.of[it.rid]) or 0] = true
            end
        end
        for _, c in ipairs(Data.CategoryList(k)) do
            if not present or present[c.id] then items[#items + 1] = c end
        end
        catMenu:SetHeight(math.min(#items * 20 + 10, 320))
        catList:SetData(items)
        catMenu:Show()
    end)
    page:HookScript("OnHide", function() catMenu:Hide() end)

    -- Action d'une ligne d'artisan : commander une recette, ou chuchoter au voleur pour un coffre
    function page.Act(rid, name)
        if Data.IsLock(rid) then
            local target = ns.MailName(name)
            if ChatFrame_SendTell then ChatFrame_SendTell(target)
            elseif ChatFrameUtil and ChatFrameUtil.SendTell then ChatFrameUtil.SendTell(target) end
        else
            ns.Composer.Open(rid, name)
        end
    end

    ---------------------------------------------------------------------
    -- Fiche recette (vue Objets)
    ---------------------------------------------------------------------
    local rv = CreateFrame("Frame", nil, right)
    rv:SetAllPoints()
    rv.iconBtn = CreateFrame("Button", nil, rv)
    rv.iconBtn:SetSize(42, 42)
    rv.iconBtn:SetPoint("TOPLEFT", 14, -14)
    rv.icon = W.Icon(rv.iconBtn, 42)
    rv.icon:SetPoint("CENTER")
    rv.iconBtn:SetScript("OnEnter", function(self) if SelRid() then Data.ShowRecipeTooltip(self, SelRid()) end end)
    rv.iconBtn:SetScript("OnLeave", GameTooltip_Hide)
    rv.name = W.Text(rv, "GameFontNormalLarge")
    rv.name:SetPoint("TOPLEFT", rv.iconBtn, "TOPRIGHT", 10, -2)
    rv.name:SetPoint("RIGHT", -14, 0)
    rv.sub = W.Text(rv, "GameFontHighlightSmall")
    rv.sub:SetPoint("TOPLEFT", rv.name, "BOTTOMLEFT", 0, -4)
    rv.sub:SetTextColor(0.7, 0.7, 0.7)

    rv.reagHeader = W.Header(rv, L["Composants"])
    rv.reagHeader:SetPoint("TOPLEFT", 14, -70)
    rv.reagRows = {}
    for i = 1, 10 do
        local r = CreateFrame("Button", nil, rv)
        r:SetSize(10, 20)
        r:SetPoint("TOPLEFT", 18, -88 - (i - 1) * 20)
        r:SetPoint("RIGHT", -14, 0)
        r.icon = W.Icon(r, 16)
        r.icon:SetPoint("LEFT")
        r.name = W.Text(r, "GameFontHighlightSmall")
        r.name:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
        r.have = W.Text(r, "GameFontHighlightSmall", "", "RIGHT")
        r.have:SetPoint("RIGHT")
        r:SetScript("OnEnter", function(self)
            if not self.itemID then return end   -- ligne de texte (conseil, « Aucun composant ») : pas d'infobulle
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetItemByID(self.itemID)
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", GameTooltip_Hide)
        rv.reagRows[i] = r
    end

    rv.crafterHeader = W.Header(rv, L["Artisans"])
    rv.crafterArea = CreateFrame("Frame", nil, rv)
    rv.crafterArea:SetPoint("BOTTOMRIGHT", -4, 4)

    rv.crafters = W.List(rv.crafterArea, 38, function(row)
        W.RowBase(row)
        row.name = W.Text(row, "GameFontHighlight")
        row.name:SetPoint("TOPLEFT", 10, -4)
        row.sub = W.Text(row, "GameFontHighlightSmall")
        row.sub:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -2)
        row.sub:SetTextColor(0.62, 0.62, 0.62)
        row.btn = W.Button(row, L["Commander"], 104, 22)
        row.btn:SetPoint("RIGHT", -6, 0)
        row.you = W.Text(row, "GameFontDisableSmall", L["Vous"], "RIGHT")
        row.you:SetPoint("RIGHT", -14, 0)
        row.btn:SetScript("OnClick", function(self)
            local d = self:GetParent().data
            page.Act(d.rid, d.name)
        end)
        row:SetScript("OnClick", function(self)
            if self.data.name ~= ns.me then page.Act(self.data.rid, self.data.name) end
        end)
    end, function(row, d)
        row.name:SetText(ns.ColoredName(d.name))
        row.sub:SetText(("%s · %s %s"):format(Data.StatusText(d.name), Data.ProfName(d.prof), Data.SkillText(d)))
        local me = d.name == ns.me
        row.btn:SetText(Data.IsLock(d.rid) and L["Chuchoter"] or L["Commander"])
        row.btn:SetShown(not me)
        row.you:SetShown(me)
    end)

    -- first : artisan à placer en tête de la liste (page d'un artisan)
    local function ShowRecipe(rid, light, first)
        local e = Data.Index().byRecipe[rid]
        if not e then return false end
        rv.icon:SetTexture(Data.RecipeIcon(rid, e.prof))
        rv.name:SetText(Data.RecipeName(rid) or L["Chargement…"])
        rv.name:SetTextColor(Data.RecipeColor(rid))
        local r = Data.Recipe(rid)
        local lock = Data.IsLock(rid)
        local gather = Data.IsGather(rid) and r
        local produced = lock and L["voleurs de la guilde"]
            or (gather and (L["récolte · compétence %d requise"]):format(gather.gather or 1))
            or ((r and r.o and r.o > 0) and (L["produit %d"]):format(r.q or 1) or L["enchantement ou sort"])
        rv.sub:SetText(("%s · %s"):format(Data.ProfName(e.prof), produced))
        rv.reagHeader:SetText((lock or gather) and L["Comment faire"] or L["Composants"])

        local reag = Data.Reagents(rid)
        for i, row in ipairs(rv.reagRows) do
            local it = reag[i]
            if it then
                local have = Data.Count(it[1])
                row.itemID = it[1]
                row.icon:SetTexture(Data.ItemIcon(it[1]))
                row.name:SetText((L["%d x %s"]):format(it[2], Data.ItemName(it[1]) or "…"))
                row.have:SetText((L["|cff%s%d en sacs|r"]):format(have >= it[2] and W.GREEN or W.GREY, have))
                row:Show()
            else
                row:Hide()
            end
        end
        local shown = math.min(#reag, #rv.reagRows)
        if lock or gather then
            local tips = lock and {
                L["Comparez sa compétence à celle que demande votre coffre."],
                L["Chuchotez-lui pour convenir d'un moment."],
                L["En échange, placez le coffre dans « Ne sera pas échangé »."],
            } or {
                L["Choisissez un récolteur et la quantité voulue."],
                L["Ajoutez un paiement si vous le souhaitez."],
                L["Il vous envoie les objets par courrier."],
            }
            for i, t in ipairs(tips) do
                local row = rv.reagRows[i]
                row:Show()
                row.icon:SetTexture(nil)
                row.itemID = nil
                row.name:SetText(t)
                row.have:SetText("")
            end
            shown = #tips
        elseif shown == 0 then
            rv.reagRows[1]:Show()
            rv.reagRows[1].icon:SetTexture(nil)
            rv.reagRows[1].itemID = nil
            rv.reagRows[1].name:SetText(r and L["Aucun composant."] or L["Détails en cours de récupération auprès de la guilde…"])
            rv.reagRows[1].have:SetText("")
            shown = 1
        end
        rv.crafterHeader:SetPoint("TOPLEFT", 14, -88 - shown * 20 - 14)
        rv.crafterHeader:SetText(((lock and L["Voleurs (%d)"]) or (gather and L["Récolteurs (%d)"]) or L["Artisans (%d)"]):format(#e.crafters))
        rv.crafterArea:SetPoint("TOPLEFT", rv.crafterHeader, "BOTTOMLEFT", -10, -6)
        if light then rv.crafters:Refresh() return true end
        local items = {}
        for _, c in ipairs(Data.SortedCrafters(e)) do
            local it = { rid = rid, name = c.name, skill = c.skill, max = c.max, prof = c.prof }
            if first and c.name == first then table.insert(items, 1, it) else items[#items + 1] = it end
        end
        rv.crafters:SetData(items)
        return true
    end

    ---------------------------------------------------------------------
    -- Page d'un artisan : ouverture et retour à la liste
    ---------------------------------------------------------------------
    -- Le métier à afficher : le filtre en cours s'il l'a, sinon celui où la recherche
    -- trouve des recettes, sinon son premier métier.
    local function PickProf(name, query)
        local profs = Data.MemberProfs(name)
        if #profs == 0 then return nil end
        if page.prof then
            for _, p in ipairs(profs) do if p.key == page.prof then return p.key end end
        end
        if ns.Trim(query or "") ~= "" then
            for _, p in ipairs(profs) do
                if #Data.SearchRecipes(query, p.key, name) > 0 then return p.key end
            end
        end
        return profs[1].key
    end

    function OpenArtisan(name, matches)
        page.listQuery = search:GetText()
        page.listProf = page.prof
        -- la recherche suit si elle portait sur des recettes (« cape »), sinon (nom du membre) on la vide
        local query = (matches and matches > 0) and page.listQuery or ""
        page.artisan = name
        page.aprof = PickProf(name, query)
        page.aSel = nil
        page.cat = nil
        catMenu:Hide()
        search:SetText(query)
        Refresh()
    end

    function CloseArtisan()
        if not page.artisan then return end
        page.artisan, page.aprof, page.aSel = nil, nil, nil
        page.prof = page.listProf
        page.cat = nil
        catMenu:Hide()
        search:SetText(page.listQuery or "")
        Refresh()
    end

    ---------------------------------------------------------------------
    -- Rafraîchissement
    ---------------------------------------------------------------------
    function RefreshRight()
        rv:Hide()
        rightEmpty:Hide()
        local rid = SelRid()
        if page.mode == "items" or page.artisan then
            if rid and ShowRecipe(rid, false, page.artisan) then rv:Show() return end
        end
        if page.artisan then
            rightEmpty:SetText((L["Choisissez une recette de %s à gauche pour voir ses composants et la lui commander."]):format(ns.Short(page.artisan)))
        elseif page.mode == "items" then
            rightEmpty:SetText(L["Choisissez une recette à gauche pour voir ses composants et les artisans qui la connaissent.\n\n|cff7f7f7fAstuce : la recherche ignore les accents, « epee » trouve « Épée ».|r"])
        else
            rightEmpty:SetText(L["Choisissez un artisan à gauche pour parcourir ses recettes par catégorie.\n\n|cff7f7f7fAstuce : choisissez un métier puis cherchez une recette, « cape » par exemple : seuls les artisans qui la connaissent restent affichés.|r"])
        end
        rightEmpty:Show()
    end

    local function RefreshChips()
        for _, c in ipairs(chips.pool) do c:Hide() end
        -- page d'un artisan : seulement ses métiers, et l'un d'eux est toujours choisi
        local profs = page.artisan and Data.MemberProfs(page.artisan) or Data.ProfList()
        local cur = CurProf()
        for i, p in ipairs(profs) do
            local c = chips.pool[i]
            if not c then
                c = CreateFrame("Button", nil, chips)
                c:SetSize(24, 24)
                c.icon = W.Icon(c, 22)
                c.icon:SetPoint("CENTER")
                c.glow = c:CreateTexture(nil, "OVERLAY")
                c.glow:SetTexture("Interface\\Buttons\\CheckButtonHilight")
                c.glow:SetBlendMode("ADD")
                c.glow:SetAllPoints()
                c:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
                c:SetScript("OnClick", function(self)
                    if page.artisan then
                        if page.aprof == self.key then return end
                        page.aprof = self.key
                        page.aSel = nil
                    elseif page.prof == self.key then page.prof = nil else page.prof = self.key end
                    page.cat = nil
                    catMenu:Hide()
                    Refresh()
                end)
                c:SetScript("OnEnter", function(self)
                    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
                    GameTooltip:SetText(self.label, 1, 1, 1)
                    local hint = page.artisan and L["Cliquez pour afficher les recettes de ce métier."]
                        or (page.prof == self.key and L["Cliquez pour retirer le filtre."] or L["Cliquez pour n'afficher que ce métier."])
                    GameTooltip:AddLine(hint, nil, nil, nil, true)
                    GameTooltip:Show()
                end)
                c:SetScript("OnLeave", GameTooltip_Hide)
                chips.pool[i] = c
            end
            c.key, c.label = p.key, p.name
            c.icon:SetTexture(Data.ProfIcon(p.key))
            local active = cur == p.key
            c.glow:SetShown(active)
            c.icon:SetDesaturated(cur ~= nil and not active)
            c:SetPoint("LEFT", (i - 1) * 27, 0)
            c:Show()
        end
    end

    local function RefreshModeButtons()
        local items = page.mode == "items"
        if items then modeItems:LockHighlight() modeMembers:UnlockHighlight()
        else modeMembers:LockHighlight() modeItems:UnlockHighlight() end
        modeItems:SetNormalFontObject(items and GameFontHighlight or GameFontNormal)
        modeMembers:SetNormalFontObject(items and GameFontNormal or GameFontHighlight)
        if search.Instructions then
            search.Instructions:SetText(items and L["Objet, recette ou membre"]
                or page.artisan and (L["Recette de %s"]):format(ns.Short(page.artisan))
                or L["Membre, métier ou recette"])
        end
    end

    -- Garde la sélection si elle fait partie des résultats ; un seul résultat est choisi d'office
    local function KeepSelection(items, cur, key)
        if #items == 1 then return items[1][key] end
        if cur then
            for _, it in ipairs(items) do if it[key] == cur then return cur end end
        end
        return nil
    end

    function Refresh()
        -- page d'un artisan qui n'est plus dans la guilde ou n'a plus de métier : retour à la liste
        if page.artisan then
            local p = ns.G and ns.G.profiles[page.artisan]
            if not p or type(p.p) ~= "table" or not next(p.p) or not Data.InGuild(page.artisan) then
                page.artisan, page.aprof, page.aSel = nil, nil, nil
                page.prof = page.listProf
            elseif not p.p[page.aprof] then
                page.aprof = PickProf(page.artisan, "")
                page.aSel = nil
            end
        end
        RefreshChips()
        RefreshModeButtons()
        local q = search:GetText()
        local items
        local k = CurProf()
        local recipes = page.mode == "items" or page.artisan ~= nil
        local hasCats = recipes and k and Data.Index().cats[k] ~= nil or false
        local top = 4
        back:SetShown(page.artisan ~= nil)
        if page.artisan then
            back:SetText((L["Artisans  ·  %s"]):format(ns.ColoredName(page.artisan)))
            top = top + 26
        end
        catBtn:SetShown(hasCats)
        if hasCats then
            catBtn:SetPoint("TOPLEFT", 8, -(top + 2))
            top = top + 28
        else
            catMenu:Hide()
        end
        list.box:SetPoint("TOPLEFT", 4, -top)
        if recipes then
            items = Data.SearchRecipes(q, k, page.artisan)
            -- La fiche affichée doit appartenir aux résultats : sinon elle restait figée
            -- (ex. Crochetage, seul résultat de son filtre, restait affiché sur les autres métiers)
            SetSel(KeepSelection(items, SelRid(), "rid"))
            if hasCats then
                if page.cat ~= nil then
                    local exists = false
                    for _, c in ipairs(Data.CategoryList(k)) do if c.id == page.cat then exists = true end end
                    if not exists then page.cat = nil end
                end
                catBtn:SetText((L["Catégorie : %s"]):format(page.cat == nil and L["Toutes les catégories"] or Data.CategoryName(k, page.cat)))
                -- en recherche, on déplie tout pour ne rien cacher
                local collapsed = (ns.Trim(q) == "") and page.collapsed[k] or nil
                items = Data.GroupByCategory(items, k, collapsed, page.cat)
            end
        else
            items = Data.SearchMembers(q, page.prof)
        end
        list:SetData(items, true)
        leftEmpty:SetShown(#items == 0)
        -- Pied de liste discret : compteur d'artisans, ou état de l'artisan ouvert
        local showFooter = (page.mode == "members" and #items > 0) or page.artisan ~= nil
        footer:SetShown(showFooter)
        list.box:SetPoint("BOTTOMRIGHT", -16, showFooter and 22 or 4)
        if page.artisan then
            local p = ns.G.profiles[page.artisan]
            footer:SetText((L["%s · profil mis à jour %s"]):format(Data.StatusText(page.artisan), ns.Ago(p and p.v)))
        elseif showFooter then
            local online = 0
            for _, m in ipairs(items) do
                if m.name ~= ns.me and Data.IsOnline(m.name) then online = online + 1 end
            end
            local filtered = ns.Trim(q) ~= "" or page.prof ~= nil
            local total = filtered and #Data.SearchMembers("", nil) or #items
            if filtered and total ~= #items then
                footer:SetText((L["%d artisans sur %d · %d en ligne"]):format(#items, total, online))
            else
                footer:SetText((L["%d artisan%s · %d en ligne"]):format(#items, #items > 1 and "s" or "", online))
            end
        end
        if #items == 0 then
            if #Data.Index().list == 0 then
                leftEmpty:SetText(L["Aucun métier publié pour l'instant.\n\nChaque membre doit avoir l'addon et ouvrir une fois la fenêtre de ses métiers. Les recettes arrivent ensuite toutes seules."])
            elseif page.artisan then
                leftEmpty:SetText((L["Aucune recette de %s pour « %s ».\n\nEssayez un autre mot ou un autre de ses métiers."]):format(ns.Short(page.artisan), ns.Trim(q)))
            else
                leftEmpty:SetText((L["Aucun résultat pour « %s ».\n\nEssayez un autre mot%s."]):format(ns.Trim(q), page.prof and L[" ou retirez le filtre de métier"] or ""))
            end
        end
        RefreshRight()
    end

    local function SetMode(m)
        -- quitter la page d'un artisan : on retrouve la liste comme on l'avait laissée
        if page.artisan then
            page.artisan, page.aprof, page.aSel = nil, nil, nil
            page.prof = page.listProf
            page.cat = nil
            search:SetText(page.listQuery or "")
        end
        page.mode = m
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        Refresh()
    end
    modeItems:SetScript("OnClick", function() SetMode("items") end)
    modeMembers:SetScript("OnClick", function() SetMode("members") end)
    search:HookScript("OnTextChanged", function() ns.Debounce("catalogSearch", 0.15, Refresh) end)
    search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)

    -- Mise à jour légère : textes des lignes visibles, sans reconstruire les listes
    function page:Repaint()
        list:Refresh()
        if rv:IsShown() and SelRid() then ShowRecipe(SelRid(), true, page.artisan) end
    end

    page:SetScript("OnShow", function() search:SetFocus() end)
    page.Refresh = Refresh
    page.OpenArtisan = function(name, matches) OpenArtisan(name, matches) end
    page.CloseArtisan = function() CloseArtisan() end
end)
