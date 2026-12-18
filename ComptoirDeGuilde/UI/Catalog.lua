-- Le Comptoir de Guilde : onglet Catalogue (vue Objets et vue Artisans)
local _, ns = ...
local L = ns.L
local W, Data = ns.W, ns.Data

ns.UI.Register("catalog", function(page)
    page.mode = "items"
    page.prof = nil
    page.cat = nil          -- catégorie choisie dans le menu (nil = toutes)
    page.collapsed = {}     -- [métier] = { [catégorie] = true } : groupes repliés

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

    local Refresh, RefreshRight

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
            if self.data.rid then page.selRid = self.data.rid else page.selMember = self.data.name end
            PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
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
            row.sel:SetShown(page.selRid == d.rid)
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
                parts[#parts + 1] = ("%s %d"):format(Data.ProfName(k), prof.s or 0)
            end
            table.sort(parts)
            row.sub:SetText(table.concat(parts, " · "))
            row.dot:Show()
            row.dot:SetOnline(Data.IsOnline(d.name))
            row.sel:SetShown(page.selMember == d.name)
        end
    end, function(d) return d.kind == "cat" and 24 or 40 end)

    ---------------------------------------------------------------------
    -- Menu des catégories (visible quand un métier est filtré dans la vue Objets)
    ---------------------------------------------------------------------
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
        for _, c in ipairs(Data.CategoryList(page.prof)) do items[#items + 1] = c end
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
    rv.iconBtn:SetScript("OnEnter", function(self) if page.selRid then Data.ShowRecipeTooltip(self, page.selRid) end end)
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

    local function ShowRecipe(rid, light)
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
            items[#items + 1] = { rid = rid, name = c.name, skill = c.skill, max = c.max, prof = c.prof, e = c.e }
        end
        rv.crafters:SetData(items)
        return true
    end

    ---------------------------------------------------------------------
    -- Fiche membre (vue Artisans)
    ---------------------------------------------------------------------
    local mv = CreateFrame("Frame", nil, right)
    mv:SetAllPoints()
    mv.name = W.Text(mv, "GameFontNormalLarge")
    mv.name:SetPoint("TOPLEFT", 16, -16)
    mv.status = W.Text(mv, "GameFontHighlightSmall")
    mv.status:SetPoint("TOPLEFT", mv.name, "BOTTOMLEFT", 0, -4)
    mv.listArea = CreateFrame("Frame", nil, mv)
    mv.listArea:SetPoint("TOPLEFT", 4, -54)
    mv.listArea:SetPoint("BOTTOMRIGHT", -4, 4)
    mv.list = W.List(mv.listArea, 26, function(row)
        W.RowBase(row)
        row.icon = W.Icon(row, 18)
        row.icon:SetPoint("LEFT", 10, 0)
        row.text = W.Text(row, "GameFontHighlight")
        row.text:SetPoint("LEFT", row.icon, "RIGHT", 8, 0)
        row.text:SetPoint("RIGHT", -110, 0)
        row.text:SetWordWrap(false)
        row.head = W.Text(row, "GameFontNormal")
        row.head:SetPoint("BOTTOMLEFT", 6, 4)
        row.btn = W.Button(row, L["Commander"], 96, 20)
        row.btn:SetPoint("RIGHT", -6, 0)
        row.btn:SetScript("OnClick", function(self)
            local d = self:GetParent().data
            page.Act(d.rid, d.crafter)
        end)
        row:SetScript("OnEnter", function(self)
            if self.data.kind == "recipe" then Data.ShowRecipeTooltip(self, self.data.rid) end
        end)
        row:SetScript("OnLeave", GameTooltip_Hide)
        row:SetScript("OnClick", function(self)
            local d = self.data
            if d.kind == "recipe" and d.crafter ~= ns.me then page.Act(d.rid, d.crafter) end
        end)
    end, function(row, d)
        local isHead = d.kind == "header" or d.kind == "sub"
        row:SetEnabled(not isHead)
        row.head:SetShown(isHead)
        row.icon:SetShown(not isHead)
        row.text:SetShown(not isHead)
        row.btn:SetShown(not isHead and d.crafter ~= ns.me)
        if isHead then
            row.head:SetFontObject(d.kind == "sub" and GameFontNormalSmall or GameFontNormal)
            row.head:SetText(d.kind == "sub" and ("|cffc8b27a" .. d.text .. "|r") or d.text)
            row.head:ClearAllPoints()
            row.head:SetPoint("BOTTOMLEFT", d.kind == "sub" and 14 or 6, 4)
        else
            row.btn:SetText(Data.IsLock(d.rid) and L["Chuchoter"] or L["Commander"])
            row.icon:SetTexture(Data.RecipeIcon(d.rid, d.prof))
            local name = Data.RecipeName(d.rid)
            row.text:SetText(name or L["Chargement…"])
            if name then row.text:SetTextColor(Data.RecipeColor(d.rid)) else row.text:SetTextColor(0.5, 0.5, 0.5) end
        end
    end)

    local function ShowMember(name, light)
        local p = ns.G.profiles[name]
        if not p then return false end
        mv.name:SetText(ns.ColoredName(name))
        mv.status:SetText(Data.StatusText(name) .. (L["  |cff9d9d9d· profil mis à jour %s|r"]):format(ns.Ago(p.v)))
        if light then mv.list:Refresh() else mv.list:SetData(Data.MemberRecipes(name, search:GetText(), page.prof)) end
        return true
    end

    ---------------------------------------------------------------------
    -- Rafraîchissement
    ---------------------------------------------------------------------
    function RefreshRight()
        rv:Hide()
        mv:Hide()
        rightEmpty:Hide()
        if page.mode == "items" then
            if page.selRid and ShowRecipe(page.selRid) then rv:Show() return end
            rightEmpty:SetText(L["Choisissez une recette à gauche pour voir ses composants et les artisans qui la connaissent.\n\n|cff7f7f7fAstuce : la recherche ignore les accents, « epee » trouve « Épée ».|r"])
        else
            if page.selMember and ShowMember(page.selMember) then mv:Show() return end
            rightEmpty:SetText(L["Choisissez un membre à gauche pour voir toutes ses recettes."])
        end
        rightEmpty:Show()
    end

    local function RefreshChips()
        for _, c in ipairs(chips.pool) do c:Hide() end
        local profs = Data.ProfList()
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
                    if page.prof == self.key then page.prof = nil else page.prof = self.key end
                    page.cat = nil
                    catMenu:Hide()
                    Refresh()
                end)
                c:SetScript("OnEnter", function(self)
                    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
                    GameTooltip:SetText(self.label, 1, 1, 1)
                    GameTooltip:AddLine(page.prof == self.key and L["Cliquez pour retirer le filtre."] or L["Cliquez pour n'afficher que ce métier."], nil, nil, nil, true)
                    GameTooltip:Show()
                end)
                c:SetScript("OnLeave", GameTooltip_Hide)
                chips.pool[i] = c
            end
            c.key, c.label = p.key, p.name
            c.icon:SetTexture(Data.ProfIcon(p.key))
            local active = page.prof == p.key
            c.glow:SetShown(active)
            c.icon:SetDesaturated(page.prof ~= nil and not active)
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
            search.Instructions:SetText(items and L["Objet, recette ou membre"] or L["Membre ou métier"])
        end
    end

    function Refresh()
        RefreshChips()
        RefreshModeButtons()
        local q = search:GetText()
        local items
        local hasCats = page.mode == "items" and page.prof and Data.Index().cats[page.prof] ~= nil
        catBtn:SetShown(hasCats and true or false)
        if not hasCats then catMenu:Hide() end
        list.box:SetPoint("TOPLEFT", 4, hasCats and -32 or -4)
        if page.mode == "items" then
            items = Data.SearchRecipes(q, page.prof)
            -- La fiche affichée doit appartenir aux résultats : sinon elle restait figée
            -- (ex. Crochetage, seul résultat de son filtre, restait affiché sur les autres métiers)
            if #items == 1 then page.selRid = items[1].rid
            elseif page.selRid then
                local found = false
                for _, it in ipairs(items) do if it.rid == page.selRid then found = true break end end
                if not found then page.selRid = nil end
            end
            if hasCats then
                if page.cat ~= nil then
                    local exists = false
                    for _, c in ipairs(Data.CategoryList(page.prof)) do if c.id == page.cat then exists = true end end
                    if not exists then page.cat = nil end
                end
                catBtn:SetText((L["Catégorie : %s"]):format(page.cat == nil and L["Toutes les catégories"] or Data.CategoryName(page.prof, page.cat)))
                -- en recherche, on déplie tout pour ne rien cacher
                local collapsed = (ns.Trim(q) == "") and page.collapsed[page.prof] or nil
                items = Data.GroupByCategory(items, page.prof, collapsed, page.cat)
            end
        else
            items = Data.SearchMembers(q, page.prof)
            if #items == 1 then page.selMember = items[1].name
            elseif page.selMember then
                local found = false
                for _, it in ipairs(items) do if it.name == page.selMember then found = true break end end
                if not found then page.selMember = nil end
            end
        end
        list:SetData(items, true)
        leftEmpty:SetShown(#items == 0)
        -- Compteur d'artisans : visible seulement dans la vue Artisans, la liste remonte pour lui laisser la place
        local showFooter = page.mode == "members" and #items > 0
        footer:SetShown(showFooter)
        list.box:SetPoint("BOTTOMRIGHT", -16, showFooter and 22 or 4)
        if showFooter then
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
            else
                leftEmpty:SetText((L["Aucun résultat pour « %s ».\n\nEssayez un autre mot%s."]):format(ns.Trim(q), page.prof and L[" ou retirez le filtre de métier"] or ""))
            end
        end
        RefreshRight()
    end

    local function SetMode(m)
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
        if rv:IsShown() and page.selRid then ShowRecipe(page.selRid, true)
        elseif mv:IsShown() and page.selMember then ShowMember(page.selMember, true) end
    end

    page:SetScript("OnShow", function() search:SetFocus() end)
    page.Refresh = Refresh
end)
