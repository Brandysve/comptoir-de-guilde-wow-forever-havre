-- Le Comptoir de Guilde : panneau accroché à la boîte aux lettres
local _, ns = ...
local L = ns.L
local W, Data, Orders = ns.W, ns.Data, ns.Orders

local P = {}
ns.MailPanel = P

local f
local MAXROWS = 9
local READY = "Interface\\RaidFrame\\ReadyCheck-Ready"
local NOTREADY = "Interface\\RaidFrame\\ReadyCheck-NotReady"
local WAITING = "Interface\\RaidFrame\\ReadyCheck-Waiting"

local function Build()
    f = W.Window("ComptoirDeGuildeMailPanel", MailFrame or UIParent, 300, 440, "Le Comptoir de Guilde")
    f:Hide()

    -- Vue « liste » : ce qu'il y a à faire ici
    f.listView = CreateFrame("Frame", nil, f)
    f.listView:SetPoint("TOPLEFT", 0, -26)
    f.listView:SetPoint("BOTTOMRIGHT")
    f.rows = {}
    for i = 1, MAXROWS do
        local r = CreateFrame("Frame", nil, f.listView)
        r:SetHeight(38)
        r:SetPoint("LEFT", 12, 0)
        r:SetPoint("RIGHT", -12, 0)
        r.head = W.Text(r, "GameFontNormal")
        r.head:SetPoint("BOTTOMLEFT", 2, 4)
        r.icon = W.Icon(r, 28)
        r.icon:SetPoint("LEFT", 2, 0)
        r.name = W.Text(r, "GameFontHighlightSmall")
        r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 8, 0)
        r.name:SetPoint("RIGHT", -86, 0)
        r.name:SetWordWrap(false)
        r.sub = W.Text(r, "GameFontHighlightSmall")
        r.sub:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 8, 0)
        r.sub:SetPoint("RIGHT", -86, 0)
        r.sub:SetWordWrap(false)
        r.sub:SetTextColor(0.62, 0.62, 0.62)
        r.btn = W.Button(r, L["Préparer"], 80, 22)
        r.btn:SetPoint("RIGHT")
        f.rows[i] = r
    end
    f.more = W.Text(f.listView, "GameFontDisableSmall")
    f.more:SetPoint("BOTTOMLEFT", 14, 14)

    -- Vue « préparation » : liste de contrôle et envoi
    local jv = CreateFrame("Frame", nil, f)
    jv:SetPoint("TOPLEFT", 0, -26)
    jv:SetPoint("BOTTOMRIGHT")
    f.jobView = jv
    jv.title = W.Text(jv, "GameFontNormalLarge")
    jv.title:SetPoint("TOPLEFT", 16, -12)
    jv.icon = W.Icon(jv, 36)
    jv.icon:SetPoint("TOPLEFT", 16, -40)
    jv.name = W.Text(jv, "GameFontHighlight")
    jv.name:SetPoint("TOPLEFT", jv.icon, "TOPRIGHT", 10, -2)
    jv.name:SetPoint("RIGHT", -14, 0)
    jv.sub = W.Text(jv, "GameFontHighlightSmall")
    jv.sub:SetPoint("TOPLEFT", jv.name, "BOTTOMLEFT", 0, -3)
    jv.checks = {}
    for i = 1, 5 do
        local c = CreateFrame("Frame", nil, jv)
        c:SetHeight(22)
        c:SetPoint("TOPLEFT", 16, -94 - (i - 1) * 24)
        c:SetPoint("RIGHT", -14, 0)
        c.tex = c:CreateTexture(nil, "ARTWORK")
        c.tex:SetSize(16, 16)
        c.tex:SetPoint("LEFT")
        c.text = W.Text(c, "GameFontHighlight")
        c.text:SetPoint("LEFT", c.tex, "RIGHT", 8, 0)
        c.text:SetPoint("RIGHT")
        c.text:SetWordWrap(false)
        jv.checks[i] = c
    end
    jv.note = W.Text(jv, "GameFontDisableSmall")
    jv.note:SetPoint("TOPLEFT", 18, -222)
    jv.note:SetPoint("RIGHT", -14, 0)
    jv.note:SetSpacing(2)
    jv.send = W.Button(jv, L["Envoyer la commande"], 240, 30)
    jv.send:SetPoint("BOTTOM", 0, 52)
    jv.send:SetScript("OnClick", function() ns.Mail.Send() end)
    jv.cancel = W.Button(jv, L["Annuler"], 120, 22)
    jv.cancel:SetPoint("BOTTOM", 0, 22)
    jv.cancel:SetScript("OnClick", function() ns.Mail.Cancel() end)
end

local function SetCheck(c, state, text)
    if not text then c:Hide() return end
    c.tex:SetTexture(state == true and READY or (state == "wait" and WAITING or NOTREADY))
    c.text:SetText(text)
    c:Show()
end

local function RefreshJob(job)
    local jv = f.jobView
    local o = job.kind == "order" and Orders.FindDraft(job.id) or (ns.G and ns.G.orders[job.id])
    jv.title:SetText((job.kind == "order" and L["Commande #%s"] or L["Livraison #%s"]):format(job.id))
    if o then
        jv.icon:SetTexture(Data.RecipeIcon(o.r))
        jv.name:SetText(Orders.ItemLabel(o))
        jv.name:SetTextColor(Data.RecipeColor(o.r))
    end
    jv.sub:SetText(((job.kind == "order") and L["pour %s"] or L["à livrer à %s"]):format(ns.ColoredName(job.to)))

    local busy = job.busy
    local nItems = #job.picks
    SetCheck(jv.checks[1], busy and "wait" or job.toOK, L["Destinataire : "] .. ns.Short(job.to))
    if nItems > 0 then
        SetCheck(jv.checks[2], busy and "wait" or job.itemsOK,
            (job.kind == "order" and L["Composants joints (%d pièce%s)"] or L["Objets fabriqués joints (%d pièce%s)"]):format(nItems, nItems > 1 and "s" or ""))
    else
        SetCheck(jv.checks[2], true, L["Aucun composant à joindre"])
    end
    SetCheck(jv.checks[3], (job.money or 0) > 0 and (busy and "wait" or (job.moneyOK ~= false)) or nil,
        (job.money or 0) > 0 and (L["Argent : "] .. ns.Money(job.money)) or nil)
    SetCheck(jv.checks[4], job.bodyOK ~= false, job.bodyOK == false and L["Message : à écrire à la main"] or L["Objet et message rédigés"])
    SetCheck(jv.checks[5], true, job.parts > 1 and (L["Courrier %d sur %d"]):format(job.part, job.parts) or nil)

    local notes = {}
    if busy then notes[#notes + 1] = L["Préparation du courrier en cours…"] end
    if not busy and job.itemsOK == false then notes[#notes + 1] = L["|cffff5a5aLes pièces jointes ne correspondent pas à la commande. Annulez puis recommencez.|r"] end
    if not busy and job.toOK == false then notes[#notes + 1] = L["|cffff5a5aLe destinataire a été modifié.|r"] end
    if (job.money or 0) > 0 then notes[#notes + 1] = L["Le jeu vous demandera de confirmer l'envoi d'argent."] end
    notes[#notes + 1] = L["Vous pouvez vérifier le courrier dans l'onglet Envoyer avant de l'expédier."]
    jv.note:SetText(table.concat(notes, "\n"))
    jv.send:SetText(job.kind == "order" and L["Envoyer la commande"] or L["Envoyer la livraison"])
    jv.send:SetEnabled(job.ready and true or false)
end

local function ListItems()
    local items = {}
    local drafts = {}
    for _, d in ipairs(ns.MyDrafts()) do drafts[#drafts + 1] = d end
    if #drafts > 0 then
        items[#items + 1] = { head = L["À envoyer"] }
        for _, d in ipairs(drafts) do
            local cont = (d.sentParts or 0) > 0
            items[#items + 1] = {
                icon = Data.RecipeIcon(d.r), name = Orders.ItemLabel(d),
                sub = (cont and L["suite de la commande pour %s"] or L["pour %s"]):format(ns.ColoredName(d.t)),
                action = function()
                    local ok, err = ns.Mail.PrepareDraft(d)
                    if not ok then ns.Print(err) end
                end,
            }
        end
    end
    if ns.G then
        local deliveries = {}
        for _, o in pairs(ns.G.orders) do
            if o.t == ns.me and o.s == "accepted" then
                local r = Data.Recipe(o.r)
                if r and r.o and r.o > 0 then deliveries[#deliveries + 1] = o end
            end
        end
        if #deliveries > 0 then
            items[#items + 1] = { head = L["À livrer"] }
            for _, o in ipairs(deliveries) do
                local r = Data.Recipe(o.r)
                local need = (o.q or 1) * (r.q or 1)
                local have = Data.Count(r.o)
                items[#items + 1] = {
                    icon = Data.RecipeIcon(o.r), name = Orders.ItemLabel(o),
                    sub = (L["pour %s · %s"]):format(ns.ColoredName(o.f),
                        have >= need and (L["|cff3fd35cprêt (%d en sacs)|r"]):format(have) or (L["|cff9d9d9d%d / %d en sacs|r"]):format(have, need)),
                    enabled = have >= need,
                    action = function()
                        local ok, err = ns.Mail.PrepareDelivery(o)
                        if not ok then ns.Print(err) end
                    end,
                }
            end
        end
    end
    if #ns.Mail.inbox > 0 then
        items[#items + 1] = { head = L["Dans votre boîte"] }
        for _, m in ipairs(ns.Mail.inbox) do
            local o = m.order
            items[#items + 1] = {
                icon = Data.RecipeIcon(o.r), name = Orders.ItemLabel(o),
                sub = m.delivery and (L["livraison de %s"]):format(ns.ColoredName(o.t)) or (L["composants de %s"]):format(ns.ColoredName(o.f)),
            }
        end
    end
    return items
end

function P.Refresh()
    if not ns.Mail.atMailbox or not ns.G then
        if f then f:Hide() end
        return
    end
    local job = ns.Mail.job
    local items = not job and ListItems() or nil
    if not job and #items == 0 then
        if f then f:Hide() end
        return
    end
    if not f then Build() end
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", MailFrame, "TOPRIGHT", 4, 0)
    f:SetHeight(math.max(MailFrame:GetHeight(), 400))
    f:Show()

    f.jobView:SetShown(job ~= nil)
    f.listView:SetShown(job == nil)
    if job then RefreshJob(job) return end

    local y = -8
    for i, r in ipairs(f.rows) do
        local it = items[i]
        if it then
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", f.listView, "TOPLEFT", 12, y)
            r:SetPoint("RIGHT", f.listView, "RIGHT", -12, 0)
            local isHead = it.head ~= nil
            r:SetHeight(isHead and 26 or 38)
            y = y - (isHead and 26 or 40)
            r.head:SetShown(isHead)
            r.icon:SetShown(not isHead)
            r.name:SetShown(not isHead)
            r.sub:SetShown(not isHead)
            r.btn:SetShown(not isHead and it.action ~= nil)
            if isHead then
                r.head:SetText(it.head)
            else
                r.icon:SetTexture(it.icon)
                r.name:SetText(it.name)
                r.sub:SetText(it.sub)
                r.btn:SetEnabled(it.enabled ~= false)
                r.btn:SetScript("OnClick", it.action)
            end
            r:Show()
        else
            r:Hide()
        end
    end
    local extra = #items - MAXROWS
    f.more:SetText(extra > 0 and (L["%d autre%s élément%s dans la fenêtre du Comptoir."]):format(extra, extra > 1 and "s" or "", extra > 1 and "s" or "") or "")
end

ns.Listen("MAIL_STATE", P.Refresh)
ns.Listen("ORDERS_CHANGED", P.Refresh)
ns.Listen("ITEMS_LOADED", P.Refresh)
ns.On("BAG_UPDATE_DELAYED", function()
    if ns.Mail.atMailbox then ns.Debounce("mailPanelBags", 0.3, P.Refresh) end
end)
