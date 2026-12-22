-- Le Comptoir de Guilde : onglet « Mes métiers » (ce que la guilde voit de moi, état de la synchro)
local _, ns = ...
local L = ns.L
local W, Data = ns.W, ns.Data

ns.UI.Register("profs", function(page)
    local title = W.Text(page, "GameFontHighlightLarge", L["Mes métiers"])
    title:SetPoint("TOPLEFT", 70, -36)
    local hint = W.Text(page, "GameFontDisableSmall", L["Ce que la guilde voit de ce personnage."])
    hint:SetPoint("LEFT", title, "RIGHT", 12, -1)

    local pane = W.Pane(page)
    pane:SetPoint("TOPLEFT", 10, -64)
    pane:SetPoint("BOTTOMRIGHT", -10, 8)

    local cards = {}
    for i = 1, 6 do   -- jusqu'à 2 métiers + Cuisine, Pêche, Secourisme et Crochetage
        local c = CreateFrame("Frame", nil, pane)
        c:SetHeight(54)
        c:SetPoint("TOPLEFT", 16, -14 - (i - 1) * 60)
        c:SetPoint("RIGHT", -16, 0)
        c.bg = c:CreateTexture(nil, "BACKGROUND")
        c.bg:SetAllPoints()
        c.bg:SetColorTexture(1, 1, 1, 0.03)
        c.icon = W.Icon(c, 38)
        c.icon:SetPoint("LEFT", 10, 0)
        c.name = W.Text(c, "GameFontNormalLarge")
        c.name:SetPoint("TOPLEFT", c.icon, "TOPRIGHT", 12, -2)
        c.skill = W.Text(c, "GameFontHighlight")
        c.skill:SetPoint("LEFT", c.name, "RIGHT", 10, 0)
        c.state = W.Text(c, "GameFontHighlightSmall")
        c.state:SetPoint("TOPLEFT", c.name, "BOTTOMLEFT", 0, -6)
        c.state:SetPoint("RIGHT", -12, 0)
        cards[i] = c
    end

    local empty = W.Empty(pane)

    local sync = W.Text(pane, "GameFontHighlightSmall")
    sync:SetPoint("BOTTOMLEFT", 16, 18)
    sync:SetPoint("RIGHT", -270, 0)
    sync:SetSpacing(3)
    local notify = CreateFrame("CheckButton", nil, pane, "UICheckButtonTemplate")
    notify:SetSize(24, 24)
    notify:SetPoint("BOTTOMLEFT", 12, 66)
    local notifyLabel = W.Text(pane, "GameFontHighlightSmall", L["Notifications dans le chat"])
    notifyLabel:SetPoint("LEFT", notify, "RIGHT", 2, 0)
    notify:SetScript("OnClick", function(self) ns.db.settings.notify = self:GetChecked() and true or false end)
    W.SetTooltip(notify, L["Notifications dans le chat"],
        L["Nouvelle commande, commande acceptée, livrée… Le bouton de la minicarte prévient aussi, même sans le chat."])

    local mini = CreateFrame("CheckButton", nil, pane, "UICheckButtonTemplate")
    mini:SetSize(24, 24)
    mini:SetPoint("BOTTOMLEFT", 250, 66)
    local miniLabel = W.Text(pane, "GameFontHighlightSmall", L["Bouton de la minicarte"])
    miniLabel:SetPoint("LEFT", mini, "RIGHT", 2, 0)
    mini:SetScript("OnClick", function(self)
        ns.db.ui.minimap.hide = not self:GetChecked()
        ns.Minimap.Update()
    end)
    W.SetTooltip(mini, L["Bouton de la minicarte"], L["Le Comptoir reste accessible par /comptoir et par le menu des addons de la minicarte."])

    -- Emblème de la guilde (filigrane et icône de minicarte) : seulement pour une guilde qui en a un
    local brand = CreateFrame("CheckButton", nil, pane, "UICheckButtonTemplate")
    brand:SetSize(24, 24)
    brand:SetPoint("BOTTOMLEFT", 470, 66)
    local brandLabel = W.Text(pane, "GameFontHighlightSmall", L["Emblème de la guilde"])
    brandLabel:SetPoint("LEFT", brand, "RIGHT", 2, 0)
    brand:SetScript("OnClick", function(self)
        ns.db.settings.brand = self:GetChecked() and true or false
        W.ApplyBrand()
        if ns.Minimap and ns.Minimap.ApplyBrand then ns.Minimap.ApplyBrand() end
    end)
    W.SetTooltip(brand, L["Emblème de la guilde"], L["Affiche l'emblème de votre guilde en filigrane dans les fiches et sur le bouton de la minicarte."])

    -- Comptoir des recettes : onglet dans la fenêtre des métiers du jeu (K)
    local recipes = CreateFrame("CheckButton", nil, pane, "UICheckButtonTemplate")
    recipes:SetSize(24, 24)
    recipes:SetPoint("BOTTOMLEFT", 640, 66)
    local recipesLabel = W.Text(pane, "GameFontHighlightSmall", L["Comptoir des recettes"])
    recipesLabel:SetPoint("LEFT", recipes, "RIGHT", 2, 0)
    W.SetTooltip(recipes, L["Comptoir des recettes"], L["Décochez pour retirer l'onglet du comptoir des recettes de la fenêtre des métiers du jeu (K), et son bouton ici. Vos visites aux maîtres restent partagées avec la guilde."])

    local journal = W.Button(pane, L["Journal"], 100, 24)
    local resync = W.Button(pane, L["Resynchroniser"], 150, 24)
    journal:SetPoint("RIGHT", resync, "LEFT", -6, 0)
    journal:SetScript("OnClick", function() ns.Journal.Toggle() end)
    local book = W.Button(pane, L["Le comptoir des recettes"], 190, 24)
    book:SetPoint("RIGHT", journal, "LEFT", -6, 0)
    book:SetScript("OnClick", function() if ns.RecipeBookUI then ns.RecipeBookUI.OpenStandalone() end end)
    recipes:SetScript("OnClick", function(self)
        ns.db.settings.recipeBook = self:GetChecked() and true or false
        book:SetShown(ns.db.settings.recipeBook)
        if ns.RecipeBookUI then ns.RecipeBookUI.ApplyEnabled() end
    end)
    W.SetTooltip(book, L["Le comptoir des recettes"], L["Les recettes qu'il vous reste à apprendre dans vos métiers, et comment les obtenir. Aussi dans la fenêtre des métiers du jeu (touche K)."])
    W.SetTooltip(journal, L["Journal"], L["Erreurs et informations techniques de l'addon, à copier pour signaler un problème."])
    resync:SetPoint("BOTTOMRIGHT", -14, 14)
    W.SetTooltip(resync, L["Resynchroniser"], L["Republie vos métiers et demande aux membres en ligne les données qui vous manquent."])
    resync:SetScript("OnClick", function()
        ns.Sync.Hello(true)
        resync:Disable()
        C_Timer.After(15, function() resync:Enable() end)
        ns.Info(L["Synchronisation lancée depuis Mes métiers."])
    end)

    function page:Refresh()
        notify:SetChecked(ns.db.settings.notify ~= false)
        mini:SetChecked(not ns.db.ui.minimap.hide)
        local hasBrand = ns.BrandAvailable()
        brand:SetShown(hasBrand)
        brandLabel:SetShown(hasBrand)
        brand:SetChecked(ns.db.settings.brand ~= false)
        recipes:SetChecked(ns.db.settings.recipeBook ~= false)
        book:SetShown(ns.db.settings.recipeBook ~= false)
        local mine = ns.Scanner.MyProfessions()
        ns.Scanner.ScanLockpicking()   -- relit la compétence (ne publie que si elle a changé)
        local lp = ns.Scanner.Lockpicking()
        if lp then
            mine[Data.LOCK] = { name = L["Crochetage"], icon = Data.ProfIcon(Data.LOCK), skill = lp.skill, max = lp.max, lock = lp }
        end
        local prof = ns.G and ns.G.profiles[ns.me]
        local scans = ns.MyChar().scans
        local keys = {}
        for k in pairs(mine) do keys[#keys + 1] = k end
        table.sort(keys, function(a, b)
            return ((Data.PROF[a] and Data.PROF[a].order) or 99) < ((Data.PROF[b] and Data.PROF[b].order) or 99)
        end)
        for i, c in ipairs(cards) do
            local k = keys[i]
            if k then
                local inf = mine[k]
                local pub = prof and prof.p[k]
                c.icon:SetTexture(inf.icon or Data.ProfIcon(k))
                c.name:SetText(inf.name)
                if inf.lock and not inf.skill then
                    c.skill:SetText("|cff9d9d9d" .. L["Sait crocheter"] .. "|r")
                else
                    c.skill:SetText(("|cff9d9d9d%d / %d|r"):format(inf.skill or 0, inf.max or 0))
                end
                if inf.lock then
                    c.state:SetText(pub and (L["|cff%sVisible par la guilde|r pour l'ouverture des coffres%s."]):format(W.GREEN,
                        inf.skill and "" or L[" (niveau non fourni par le jeu)"])
                        or L["Sera publié à la prochaine synchronisation."])
                elseif pub and Data.GATHER[k] then
                    local n = #Data.GatherRids(k, inf.skill)
                    c.state:SetText((L["|cff%sVisible par la guilde|r : %d ressources que vous pouvez récolter à votre niveau."]):format(W.GREEN, n))
                elseif pub then
                    local n = #ns.UnpackIDs(pub.r)
                    c.state:SetText((L["|cff%s%d recettes publiées|r · mises à jour %s. Rouvrez le métier après avoir appris une recette."]):format(W.GREEN, n, ns.Ago(scans[k] or prof.v)))
                else
                    c.state:SetText(L["|cffffd100Pas encore publié.|r Ouvrez une fois la fenêtre de ce métier : vos recettes seront envoyées à la guilde."])
                end
                c:Show()
            else
                c:Hide()
            end
        end
        empty:SetShown(#keys == 0)
        empty:SetText(L["Ce personnage n'a pas de métier.\n\nVous pouvez quand même consulter le Catalogue et passer commande."])

        local artisans, active = 0, 0
        if ns.G then
            for name, p in pairs(ns.G.profiles) do
                if Data.InGuild(name) and type(p.p) == "table" and next(p.p) then artisans = artisans + 1 end
            end
            for _, o in pairs(ns.G.orders) do
                if not ns.Orders.IsFinal(o) then active = active + 1 end
            end
        end
        local pending = ns.Comm.Pending()
        sync:SetText((L["Données de guilde : %d %s, %d commande%s en cours.\nDernière synchronisation %s%s"]):format(
            artisans, artisans > 1 and L["artisans connus"] or L["artisan connu"], active, active > 1 and "s" or "",
            ns.Ago(ns.G and ns.G.lastSync), pending > 0 and (L[" · %d message%s en attente d'envoi"]):format(pending, pending > 1 and "s" or "") or ".")
            .. (ns.newerVersion and L["\n|cffffd100Une version plus récente du Comptoir circule dans la guilde.|r"] or ""))
    end
end)
