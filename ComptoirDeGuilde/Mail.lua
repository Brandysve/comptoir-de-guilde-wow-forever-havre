-- Le Comptoir de Guilde : préparation des courriers (commande et livraison) et lecture de la boîte
local _, ns = ...
local L = ns.L

local Mail = {}
ns.Mail = Mail

Mail.atMailbox = false
Mail.job = nil          -- courrier en cours de préparation
Mail.inbox = {}         -- courriers du Comptoir repérés dans la boîte de réception
local MAXATT = ATTACHMENTS_MAX_SEND or 12
local deliveryLeft = {} -- [orderID] = composants restant à livrer (livraison en plusieurs courriers)

local function State() ns.Changed("MAIL_STATE") end

---------------------------------------------------------------------------
-- Champs de la fenêtre de courrier (noms vérifiés défensivement)
---------------------------------------------------------------------------
local function OpenSendTab()
    local ok = MailFrameTab_OnClick and pcall(MailFrameTab_OnClick, nil, 2)
    if not ok and MailFrameTab2 then MailFrameTab2:Click() end
end

local function SetBody(text)
    if SendMailBodyEditBox and SendMailBodyEditBox.SetText then
        SendMailBodyEditBox:SetText(text) return true
    end
    if MailEditBox then
        if MailEditBox.SetText then MailEditBox:SetText(text) return true end
        if MailEditBox.GetEditBox then MailEditBox:GetEditBox():SetText(text) return true end
    end
    return false
end

local function SetMoney(copper)
    if not SendMailMoney or not MoneyInputFrame_SetCopper then return copper == 0 end
    MoneyInputFrame_SetCopper(SendMailMoney, copper or 0)
    if (copper or 0) > 0 then
        if SendMailSendMoneyButton then SendMailSendMoneyButton:SetChecked(true) end
        if SendMailCODButton then SendMailCODButton:SetChecked(false) end
    end
    return true
end

local function ClearAttachments()
    for i = 1, MAXATT do
        if HasSendMailItem(i) then ClickSendMailItemButton(i, true) end
    end
end

-- Quantités actuellement jointes, par objet
local function AttachedCounts()
    local out, slots = {}, 0
    for i = 1, MAXATT do
        if HasSendMailItem(i) then
            local _, itemID, _, count = GetSendMailItem(i)
            if itemID then
                out[itemID] = (out[itemID] or 0) + (count or 1)
                slots = slots + 1
            end
        end
    end
    return out, slots
end

---------------------------------------------------------------------------
-- Plan : quelles piles joindre dans ce courrier
---------------------------------------------------------------------------
-- items : { {itemID, count}, ... } → courriers (listes de prises) ou nil + message
local function Plan(items)
    local all = {}
    for _, it in ipairs(items) do
        local itemID, count = it[1], it[2]
        if count > 0 then
            local picks = ns.Data.Allocate(ns.Data.BagStacks(itemID), count)
            if not picks then
                local have = ns.Data.Count(itemID)
                local name = ns.Data.ItemName(itemID) or (L["objet "] .. itemID)
                return nil, (L["Il vous manque %d %s dans vos sacs."]):format(count - have, name)
            end
            for _, p in ipairs(picks) do
                p.itemID = itemID
                all[#all + 1] = p
            end
        end
    end
    return ns.Data.SplitMails(all, MAXATT)
end

local function Subtract(items, attached)
    local out = {}
    for _, it in ipairs(items) do
        local left = it[2] - (attached[it[1]] or 0)
        if left > 0 then out[#out + 1] = { it[1], left } end
    end
    return out
end

---------------------------------------------------------------------------
-- Remplissage du courrier
---------------------------------------------------------------------------
local function Fill(job)
    OpenSendTab()
    ClearAttachments()
    SetMoney(0)
    if SendMailNameEditBox then SendMailNameEditBox:SetText(ns.MailName(job.to)) end
    if SendMailSubjectEditBox then
        SendMailSubjectEditBox:SetText(job.subject)
        SendMailSubjectEditBox:SetCursorPosition(0)
    end
    if SendMailNameEditBox then SendMailNameEditBox:SetCursorPosition(0) end
    job.bodyOK = SetBody(job.body)
    job.busy = true
    State()

    local i = 0
    local function step()
        if Mail.job ~= job or not Mail.atMailbox then return end
        i = i + 1
        local p = job.picks[i]
        if not p then
            job.moneyOK = SetMoney(job.money or 0)
            if SendMailFrame_Update then pcall(SendMailFrame_Update) end
            job.busy = false
            Mail.Check()
            return
        end
        ClearCursor()
        if p.split then
            C_Container.SplitContainerItem(p.bag, p.slot, p.count)
        else
            C_Container.PickupContainerItem(p.bag, p.slot)
        end
        ClickSendMailItemButton(i)
        if CursorHasItem() then ClearCursor() end
        C_Timer.After(0.2, step)
    end
    C_Timer.After(0.1, step)
end

-- Vérifie que le courrier contient ce qui est prévu (liste de contrôle du panneau)
function Mail.Check()
    local job = Mail.job
    if not job then return end
    local counts = AttachedCounts()
    local expected = {}
    for _, p in ipairs(job.picks) do expected[p.itemID] = (expected[p.itemID] or 0) + p.count end
    local ok = true
    for id, n in pairs(expected) do
        if (counts[id] or 0) ~= n then ok = false end
    end
    job.itemsOK = ok
    job.attached = counts
    local name = SendMailNameEditBox and ns.Trim(SendMailNameEditBox:GetText() or "")
    job.toOK = name and name ~= "" and ns.FullName(name) == ns.FullName(ns.MailName(job.to))
    job.ready = job.itemsOK and job.toOK and not job.busy
    State()
end

local function Start(job)
    if not Mail.atMailbox then return false, L["Rendez-vous à une boîte aux lettres."] end
    if Mail.job and Mail.job.busy then return false, L["Un courrier est déjà en préparation."] end
    if InCombatLockdown() then return false, L["Impossible en combat."] end
    Mail.job = job
    Fill(job)
    return true
end

-- Courrier de commande (client)
function Mail.PrepareDraft(d)
    local items = ns.UnpackReagents(d.left or d.a)
    local mails, err = Plan(items)
    if not mails then return false, err end
    local part = (d.sentParts or 0) + 1
    local parts = (d.sentParts or 0) + #mails
    return Start({
        kind = "order", id = d.id, to = d.t, items = items,
        picks = mails[1], part = part, parts = parts,
        money = (part == 1) and (d.m or 0) or 0,
        subject = ns.Orders.Subject(d), body = ns.Orders.Body(d, part, parts),
    })
end

-- Courrier de livraison (artisan)
function Mail.PrepareDelivery(o)
    local r = ns.Data.Recipe(o.r)
    if not r or not r.o or r.o == 0 then return false, L["Cette recette ne produit pas d'objet à envoyer."] end
    local items = deliveryLeft[o.id] or { { r.o, (o.q or 1) * (r.q or 1) } }
    local mails, err = Plan(items)
    if not mails then return false, err end
    return Start({
        kind = "delivery", id = o.id, to = o.f, items = items,
        picks = mails[1], part = 1, parts = #mails, money = 0,
        subject = ns.Orders.Subject(o, true),
        body = (L["Voici votre commande #%s : %s.\n\nBon jeu !"]):format(o.id, ns.Orders.ItemLabel(o)),
    })
end

function Mail.Cancel()
    if Mail.job and Mail.atMailbox and not Mail.job.busy then
        ClearAttachments()
        SetMoney(0)
    end
    Mail.job = nil
    State()
end

-- Envoi : déclenché par un clic du joueur sur le bouton du panneau
function Mail.Send()
    local job = Mail.job
    if not job or not job.ready then return end
    job.sentAt = GetTime()
    if SendMailMailButton and SendMailMailButton:IsEnabled() then
        SendMailMailButton:Click()
    else
        ns.Print(L["Le bouton Envoyer du jeu n'est pas disponible : vérifiez le destinataire."])
    end
end

local function OnSent(job)
    if job.kind == "order" then
        local d = ns.Orders.FindDraft(job.id)
        if not d then return end
        d.sentParts = (d.sentParts or 0) + 1
        d.left = ns.PackReagents(Subtract(job.items, job.attached or {}))
        if d.sentParts == 1 then
            ns.Orders.CreateFromDraft(d, d.left ~= "")
        elseif d.left == "" then
            ns.Orders.DeleteDraft(d.id)
        end
        if d.left ~= "" then
            ns.Notify((L["Courrier %d envoyé. Il reste des composants à envoyer pour la commande #%s."]):format(d.sentParts, d.id))
        else
            ns.Notify((L["Commande #%s envoyée à %s."]):format(d.id, ns.ColoredName(d.t)))
        end
    elseif job.kind == "delivery" then
        local o = ns.G.orders[job.id]
        local left = Subtract(job.items, job.attached or {})
        if #left > 0 then
            deliveryLeft[job.id] = left
            ns.Notify(L["Courrier envoyé. Il reste des objets à livrer pour cette commande."])
        else
            deliveryLeft[job.id] = nil
            if o then ns.Orders.SetStatus(o, "delivered") end
            ns.Notify((L["Livraison #%s envoyée à %s."]):format(job.id, ns.ColoredName(job.to)))
        end
    end
end

ns.On("MAIL_SEND_SUCCESS", function()
    local job = Mail.job
    if job and job.sentAt and GetTime() - job.sentAt < 60 then
        Mail.job = nil
        OnSent(job)
        State()
    end
end)

ns.On("MAIL_FAILED", function()
    if Mail.job then Mail.job.sentAt = nil end
    State()
end)

ns.On("MAIL_SEND_INFO_UPDATE", function()
    if Mail.job and not Mail.job.busy then ns.Debounce("mailcheck", 0.2, Mail.Check) end
end)

---------------------------------------------------------------------------
-- Boîte aux lettres ouverte / fermée, lecture de la boîte de réception
---------------------------------------------------------------------------
ns.On("MAIL_SHOW", function()
    Mail.atMailbox = true
    State()
end)

ns.On("MAIL_CLOSED", function()
    Mail.atMailbox = false
    Mail.job = nil
    State()
end)

ns.On("MAIL_INBOX_UPDATE", function()
    if not ns.G then return end
    wipe(Mail.inbox)
    for i = 1, GetInboxNumItems() do
        local _, _, sender, subject = GetInboxHeaderInfo(i)
        local id = ns.Orders.ParseSubject(subject)
        local o = id and ns.G.orders[id]
        if o then
            -- Indépendant de la langue : le client ne reçoit que la livraison,
            -- l'artisan ne reçoit que le courrier de commande.
            local delivery = (o.f == ns.me)
            if o.t == ns.me and not delivery then o.mailIn = true end
            Mail.inbox[#Mail.inbox + 1] = { id = id, order = o, delivery = delivery, sender = sender }
        end
    end
    State()
    ns.Changed("ORDERS_CHANGED")
end)
