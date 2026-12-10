-- Le Comptoir de Guilde : onglets « Mes commandes » (client) et « À fabriquer » (artisan)
local _, ns = ...
local L = ns.L
local W, Data, Orders = ns.W, ns.Data, ns.Orders

local STEPS = { "sent", "accepted", "delivered", "done" }

local function ItemLines(o)
    local out = {}
    for _, it in ipairs(ns.UnpackReagents(o.a)) do
        out[#out + 1] = ("|T%s:14:14:0:0:64:64:5:59:5:59|t %d x %s"):format(Data.ItemIcon(it[1]), it[2], Data.ItemName(it[1]) or "…")
    end
    return out
end

local function BuildOrdersPage(page, role)
    local isClient = role == "f"

    local title = W.Text(page, "GameFontHighlightLarge", isClient and L["Mes commandes"] or L["Commandes à fabriquer"])
    title:SetPoint("TOPLEFT", 70, -36)
    local hint = W.Text(page, "GameFontDisableSmall", isClient
        and L["Les commandes que vous avez passées et vos brouillons."]
        or L["Les commandes que la guilde vous a passées."])
    hint:SetPoint("LEFT", title, "RIGHT", 12, -1)

    local left = W.Pane(page)
    left:SetPoint("TOPLEFT", 10, -64)
    left:SetPoint("BOTTOMLEFT", 10, 8)
    left:SetWidth(300)
    local right = W.Pane(page)
    right:SetPoint("TOPLEFT", left, "TOPRIGHT", 6, 0)
    right:SetPoint("BOTTOMRIGHT", -10, 8)
    W.Logo(right)
    local leftEmpty = W.Empty(left)
    local rightEmpty = W.Empty(right)
    rightEmpty:SetPoint("TOPLEFT", 40, -120)
    rightEmpty:SetPoint("TOPRIGHT", -40, -120)

    local Refresh, ShowDetail

    ---------------------------------------------------------------------
    -- Liste
    ---------------------------------------------------------------------
    local list   -- déclarée avant : les fonctions de clic ci-dessous y font référence
    list = W.List(left, 42, function(row)
        W.RowBase(row)
        row.icon = W.Icon(row, 30)
        row.icon:SetPoint("LEFT", 6, 0)
        row.name = W.Text(row, "GameFontHighlight")
        row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 8, -1)
        row.name:SetPoint("RIGHT", -6, 0)
        row.name:SetWordWrap(false)
        row.sub = W.Text(row, "GameFontHighlightSmall")
        row.sub:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 8, 1)
        row.sub:SetPoint("RIGHT", -6, 0)
        row.sub:SetWordWrap(false)
        row.head = W.Text(row, "GameFontNormal")
        row.head:SetPoint("BOTTOMLEFT", 8, 6)
        row.new = W.Text(row, "GameFontNormalSmall", L["Nouveau"], "RIGHT")
        row.new:SetPoint("TOPRIGHT", -8, -5)
        row:SetScript("OnClick", function(self)
            page.sel = self.data.o.id
            PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
            list:Refresh()
            ShowDetail()
        end)
    end, function(row, d)
        local isHead = d.kind == "header"
        row:SetEnabled(not isHead)
        row.head:SetShown(isHead)
        row.icon:SetShown(not isHead)
        row.name:SetShown(not isHead)
        row.sub:SetShown(not isHead)
        if isHead then
            row.head:SetText(d.text)
            row.sel:Hide()
            row.new:Hide()
            return
        end
        local o = d.o
        local unseen = Orders.IsUnseen(o)
        row.new:SetShown(unseen)
        row.name:SetPoint("RIGHT", unseen and -64 or -6, 0)
        row.icon:SetTexture(Data.RecipeIcon(o.r))
        row.name:SetText(Orders.ItemLabel(o))
        row.name:SetTextColor(Data.RecipeColor(o.r))
        local who = isClient and (L["pour "] .. ns.ColoredName(o.t)) or (L["de "] .. ns.ColoredName(o.f))
        local extra = ""
        if not isClient and o.mailIn and (o.s == "sent" or o.s == "accepted") then extra = L[" · |cff3fd35ccourrier reçu|r"] end
        row.sub:SetText(("%s · %s · %s%s"):format(who, Orders.StatusText(o), ns.Ago(o.u), extra))
        row.sel:SetShown(page.sel == o.id)
    end)

    ---------------------------------------------------------------------
    -- Détail
    ---------------------------------------------------------------------
    local dv = CreateFrame("Frame", nil, right)
    dv:SetAllPoints()
    local iconBtn = CreateFrame("Button", nil, dv)
    iconBtn:SetSize(42, 42)
    iconBtn:SetPoint("TOPLEFT", 14, -14)
    dv.icon = W.Icon(iconBtn, 42)
    dv.icon:SetPoint("CENTER")
    iconBtn:SetScript("OnEnter", function(self) if dv.o then Data.ShowRecipeTooltip(self, dv.o.r) end end)
    iconBtn:SetScript("OnLeave", GameTooltip_Hide)
    dv.name = W.Text(dv, "GameFontNormalLarge")
    dv.name:SetPoint("TOPLEFT", iconBtn, "TOPRIGHT", 10, -2)
    dv.name:SetPoint("RIGHT", -14, 0)
    dv.sub = W.Text(dv, "GameFontHighlightSmall")
    dv.sub:SetPoint("TOPLEFT", dv.name, "BOTTOMLEFT", 0, -4)
    dv.sub:SetTextColor(0.65, 0.65, 0.65)

    -- Étapes : Envoyée › Acceptée › Livrée › Terminée
    dv.steps = {}
    local prev
    for i, key in ipairs(STEPS) do
        local s = W.Text(dv, "GameFontNormal", Orders.STATUS[key].label)
        if prev then s:SetPoint("LEFT", prev, "RIGHT", 22, 0) else s:SetPoint("TOPLEFT", 16, -74) end
        if i > 1 then
            s.arrow = W.Text(dv, "GameFontDisable", "›")
            s.arrow:SetPoint("RIGHT", s, "LEFT", -8, 0)
        end
        dv.steps[i] = s
        prev = s
    end
    dv.bigStatus = W.Text(dv, "GameFontNormal")
    dv.bigStatus:SetPoint("TOPLEFT", 16, -74)

    dv.info = W.Text(dv, "GameFontHighlight")
    dv.info:SetPoint("TOPLEFT", 16, -104)
    dv.info:SetPoint("RIGHT", -16, 0)
    dv.info:SetSpacing(5)

    dv.next = W.Text(dv, "GameFontNormal")
    dv.next:SetPoint("BOTTOMLEFT", 16, 46)
    dv.next:SetPoint("RIGHT", -16, 0)
    dv.next:SetSpacing(2)

    dv.primary = W.Button(dv, "", 180, 26)
    dv.primary:SetPoint("BOTTOMRIGHT", -12, 12)
    dv.secondary = W.Button(dv, "", 150, 26)
    dv.secondary:SetPoint("RIGHT", dv.primary, "LEFT", -6, 0)

    local function SetAction(btn, text, fn, enabled)
        if not text then btn:Hide() return end
        btn:SetText(text)
        btn:SetEnabled(enabled ~= false)
        btn:SetScript("OnClick", fn)
        btn:Show()
    end

    local function Steps(o)
        local st = o.s == "draft" and "draft" or Orders.Effective(o)
        local idx = 0
        for i, k in ipairs(STEPS) do if k == st then idx = i end end
        local showSteps = idx > 0
        for i, s in ipairs(dv.steps) do
            s:SetShown(showSteps)
            if s.arrow then s.arrow:SetShown(showSteps) end
            if i < idx then s:SetTextColor(0.85, 0.85, 0.85)
            elseif i == idx then s:SetTextColor(1, 0.82, 0)
            else s:SetTextColor(0.4, 0.4, 0.4) end
        end
        dv.bigStatus:SetShown(not showSteps)
        if not showSteps then
            local text = Orders.StatusText(o)
            if st == "draft" then text = text .. L["  |cff9d9d9dpas encore envoyée|r"] end
            dv.bigStatus:SetText(text)
        end
    end

    function ShowDetail()
        local o = page.sel and Orders.Get(page.sel)
        if not o or o[role] ~= ns.me then
            dv:Hide()
            rightEmpty:SetText(isClient
                and L["Choisissez une commande pour suivre son avancement.\n\n|cff7f7f7fPour commander, passez par l'onglet Catalogue.|r"]
                or L["Choisissez une commande pour voir ce qu'on vous demande."])
            rightEmpty:Show()
            return
        end
        rightEmpty:Hide()
        dv:Show()
        dv.o = o
        Orders.MarkSeen(o)   -- afficher la commande, c'est l'avoir consultée
        dv.icon:SetTexture(Data.RecipeIcon(o.r))
        dv.name:SetText(Orders.ItemLabel(o))
        dv.name:SetTextColor(Data.RecipeColor(o.r))
        dv.sub:SetText((L["Commande #%s · %s %s"]):format(o.id, o.s == "draft" and L["créée"] or L["passée"], ns.Ago(o.c)))
        Steps(o)

        local other = isClient and o.t or o.f
        local lines = {
            (L["%s : %s · %s"]):format(isClient and L["Artisan"] or L["Client"], ns.ColoredName(other), Data.StatusText(other)),
        }
        local items = ItemLines(o)
        if #items > 0 then
            lines[#lines + 1] = L["|cffffd100Composants joints|r"]
            for _, l in ipairs(items) do lines[#lines + 1] = "   " .. l end
        else
            lines[#lines + 1] = L["|cffffd100Composants joints|r  |cff9d9d9daucun, l'artisan fournit tout|r"]
        end
        if (o.m or 0) > 0 then lines[#lines + 1] = L["|cffffd100Argent joint|r  "] .. ns.Money(o.m) end
        if o.n and o.n ~= "" then lines[#lines + 1] = L["|cffffd100Note|r  « "] .. o.n .. L[" »"] end
        if not isClient and o.mailIn and (o.s == "sent" or o.s == "accepted") then
            lines[#lines + 1] = (L["|cff%sLe courrier de commande est arrivé dans votre boîte aux lettres.|r"]):format(W.GREEN)
        end
        local draft = Orders.FindDraft(o.id)
        if isClient and draft and (draft.sentParts or 0) > 0 and draft.left and draft.left ~= "" then
            lines[#lines + 1] = (L["|cffffd100Il reste un courrier à envoyer pour compléter cette commande.|r"])
        end
        dv.info:SetText(table.concat(lines, "\n"))

        local atBox = ns.Mail.atMailbox
        local name = ns.ColoredName(other)
        local primary, secondary, nextText = {}, {}, ""
        if isClient then
            if o.s == "draft" or (draft and draft.left and draft.left ~= "") then
                local d = draft or o
                nextText = atBox and L["Préparez le courrier puis vérifiez-le avant de l'envoyer."]
                    or L["Rendez-vous à une boîte aux lettres pour envoyer cette commande."]
                primary = { L["Préparer le courrier"], function()
                    local ok, err = ns.Mail.PrepareDraft(d)
                    if not ok then ns.Print(err) end
                end, atBox }
                if o.s == "draft" then
                    secondary = { L["Supprimer"], function()
                        W.Confirm(L["Supprimer ce brouillon de commande ?"], L["Supprimer"], function() ns.Orders.DeleteDraft(o.id) end)
                    end }
                end
            elseif o.s == "sent" then
                nextText = (L["En attente de la réponse de %s."]):format(name)
                secondary = { L["Annuler la commande"], function()
                    W.Confirm((L["Annuler la commande auprès de %s ?\nIl devra vous renvoyer le courrier."]):format(ns.Short(other)), L["Annuler la commande"],
                        function() Orders.SetStatus(o, "cancelled") end)
                end }
            elseif o.s == "accepted" then
                nextText = (L["%s s'occupe de votre commande."]):format(name)
            elseif Orders.Effective(o) == "delivered" then
                nextText = L["Votre commande vous attend à la boîte aux lettres."]
                primary = { L["J'ai bien reçu"], function() Orders.SetStatus(o, "done") end }
            elseif o.s == "declined" then
                nextText = (L["%s ne peut pas la faire : il vous renvoie vos composants."]):format(name)
            end
        else
            local r = Data.Recipe(o.r)
            local producesItem = r and r.o and r.o > 0
            if o.s == "sent" then
                nextText = (L["Acceptez pour prévenir %s que vous vous en occupez."]):format(name)
                primary = { L["Accepter"], function() Orders.SetStatus(o, "accepted") end }
                secondary = { L["Refuser"], function()
                    W.Confirm((L["Refuser la commande de %s ?\nPensez à lui renvoyer le courrier depuis votre boîte aux lettres."]):format(ns.Short(other)), L["Refuser"],
                        function() Orders.SetStatus(o, "declined") end)
                end }
            elseif o.s == "accepted" then
                if producesItem then
                    nextText = atBox and L["Préparez la livraison : l'objet fabriqué sera joint au courrier."]
                        or L["Fabriquez l'objet puis rendez-vous à une boîte aux lettres pour le livrer."]
                    primary = { L["Préparer la livraison"], function()
                        local ok, err = ns.Mail.PrepareDelivery(o)
                        if not ok then ns.Print(err) end
                    end, atBox }
                else
                    nextText = L["Cette recette ne produit pas d'objet : faites-la en échange direct, puis marquez-la comme livrée."]
                    primary = { L["Marquer comme livrée"], function() Orders.SetStatus(o, "delivered") end }
                end
                secondary = { L["Refuser"], function()
                    W.Confirm(L["Refuser cette commande déjà acceptée ?"], L["Refuser"], function() Orders.SetStatus(o, "declined") end)
                end }
            elseif o.s == "delivered" then
                nextText = (L["En attente de la confirmation de %s."]):format(name)
            elseif o.s == "cancelled" then
                nextText = (L["%s a annulé : renvoyez-lui le courrier depuis votre boîte aux lettres."]):format(name)
            end
        end
        dv.next:SetText(nextText)
        SetAction(dv.primary, primary[1], primary[2], primary[3])
        SetAction(dv.secondary, secondary[1], secondary[2], secondary[3])
        if not primary[1] and secondary[1] then
            dv.secondary:ClearAllPoints()
            dv.secondary:SetPoint("BOTTOMRIGHT", -12, 12)
        else
            dv.secondary:ClearAllPoints()
            dv.secondary:SetPoint("RIGHT", dv.primary, "LEFT", -6, 0)
        end
    end

    function Refresh()
        local all = Orders.Mine(role)
        local items, active, past = {}, {}, {}
        for _, o in ipairs(all) do
            if Orders.IsFinal(o) then past[#past + 1] = o else active[#active + 1] = o end
        end
        if #active > 0 then
            items[#items + 1] = { kind = "header", text = (L["En cours (%d)"]):format(#active) }
            for _, o in ipairs(active) do items[#items + 1] = { o = o } end
        end
        if #past > 0 then
            items[#items + 1] = { kind = "header", text = L["Historique"] }
            for _, o in ipairs(past) do items[#items + 1] = { o = o } end
        end
        if not page.sel and active[1] then page.sel = active[1].id end
        list:SetData(items, true)
        leftEmpty:SetShown(#items == 0)
        leftEmpty:SetText(isClient
            and L["Aucune commande pour l'instant.\n\nCherchez un objet dans le Catalogue puis cliquez sur « Commander »."]
            or L["Personne ne vous a encore passé commande.\n\nPubliez vos métiers en ouvrant leur fenêtre une fois : la guilde verra ce que vous savez faire."])
        ShowDetail()
    end

    function page:Repaint()
        list:Refresh()
        ShowDetail()
    end

    function page:SelectID(id)
        page.sel = id
        Refresh()
    end
    page.Refresh = Refresh
end

ns.UI.Register("placed", function(page) BuildOrdersPage(page, "f") end)
ns.UI.Register("incoming", function(page) BuildOrdersPage(page, "t") end)
