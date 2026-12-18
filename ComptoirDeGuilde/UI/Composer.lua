-- Le Comptoir de Guilde : panneau « Nouvelle commande »
local _, ns = ...
local L = ns.L
local W, Data = ns.W, ns.Data

local C = {}
ns.Composer = C

local f
local state = {}
local ROWS = 8

local function Need(per) return per * (state.qty or 1) end

local function Slots(itemID, count)
    local picks = Data.Allocate(Data.BagStacks(itemID), count)
    return picks and #picks or 0
end

local function Refresh()
    if not f or not f:IsShown() or not state.rid then return end
    local rid, crafter = state.rid, state.crafter

    f.icon:SetTexture(Data.RecipeIcon(rid))
    f.name:SetText(Data.RecipeName(rid) or L["Chargement…"])
    f.name:SetTextColor(Data.RecipeColor(rid))
    f.sub:SetText((L["Artisan : %s · %s"]):format(ns.ColoredName(crafter), Data.StatusText(crafter)))

    local reag = Data.Reagents(rid)
    local missing, slots, anyChecked = false, 0, false
    for i = 1, ROWS do
        local row, it = f.rows[i], reag[i]
        if it then
            local itemID = it[1]
            local need, have = Need(it[2]), Data.Count(itemID)
            if state.checks[itemID] == nil then state.checks[itemID] = have >= need end
            local on = state.checks[itemID]
            row.itemID, row.need = itemID, need
            row.check:SetChecked(on)
            row.icon:SetTexture(Data.ItemIcon(itemID))
            row.icon:SetDesaturated(not on)
            row.name:SetText((L["%d x %s"]):format(need, Data.ItemName(itemID) or "…"))
            if on then
                anyChecked = true
                row.name:SetTextColor(1, 1, 1)
                if have >= need then
                    row.right:SetText((L["|cff%s%d en sacs|r"]):format(W.GREEN, have))
                    slots = slots + Slots(itemID, need)
                else
                    row.right:SetText((L["|cff%sil en manque %d|r"]):format(W.RED, need - have))
                    missing = true
                end
            else
                row.name:SetTextColor(0.55, 0.55, 0.55)
                row.right:SetText(L["|cff9d9d9dfourni par l'artisan|r"])
            end
            row:Show()
        else
            row:Hide()
        end
    end
    if #reag == 0 then
        if Data.IsGather(rid) then
            f.hint:SetText(L["Récolte : le récolteur vous enverra les objets par courrier."])
        else
            f.hint:SetText(Data.Recipe(rid) and L["Cette recette ne demande aucun composant."] or L["Détails de la recette en cours de récupération…"])
        end
    else
        f.hint:SetText(L["Décochez ce que l'artisan fournit lui-même."])
    end

    local money = f.money:GetCopper()
    local mails = math.max(1, math.ceil(slots / (ATTACHMENTS_MAX_SEND or 12)))
    if missing then
        f.summary:SetText((L["|cff%sIl vous manque des composants. Décochez-les si l'artisan les fournit, ou complétez vos sacs.|r"]):format(W.RED))
    elseif not anyChecked and money == 0 then
        f.summary:SetText(L["Aucun composant ni argent joint : l'artisan fournira tout. Pensez à vous mettre d'accord avec lui."])
    else
        local parts = {}
        if slots > 0 then parts[#parts + 1] = (L["%d pièce%s jointe%s"]):format(slots, slots > 1 and "s" or "", slots > 1 and "s" or "") end
        if money > 0 then parts[#parts + 1] = ns.Money(money) end
        local txt = table.concat(parts, " + ")
        if mails > 1 then txt = txt .. (L[" · |cffffd100%d courriers|r (12 pièces jointes maximum par courrier)"]):format(mails) end
        f.summary:SetText(txt)
    end
    if money > GetMoney() then
        f.summary:SetText((L["|cff%sVous n'avez pas assez d'argent sur vous.|r"]):format(W.RED))
        missing = true
    end

    local atBox = ns.Mail.atMailbox
    if atBox then
        f.go:SetText(L["Préparer le courrier"])
        f.go:SetEnabled(not missing)
        f.goHint:SetText(L["Vous vérifierez le courrier avant de l'envoyer."])
    else
        f.go:SetText(L["Enregistrer la commande"])
        f.go:SetEnabled(true)
        f.goHint:SetText(L["Vous l'enverrez depuis n'importe quelle boîte aux lettres."])
    end
end
C.Refresh = Refresh

local function Submit()
    local items = {}
    for _, it in ipairs(Data.Reagents(state.rid)) do
        if state.checks[it[1]] then items[#items + 1] = { it[1], Need(it[2]) } end
    end
    local note = ns.Trim(f.note:GetText())
    local d = ns.Orders.NewDraft(state.rid, state.crafter, state.qty, f.money:GetCopper(), note, items)
    C.Hide()
    if ns.Mail.atMailbox then
        local ok, err = ns.Mail.PrepareDraft(d)
        if not ok then ns.Print(err) end
    else
        ns.UI.Show("placed")
        if ns.UI.pages.placed and ns.UI.pages.placed.SelectID then ns.UI.pages.placed:SelectID(d.id) end
        ns.Print((L["Commande enregistrée pour %s. Ouvrez une boîte aux lettres pour l'envoyer."]):format(ns.ColoredName(d.t)))
    end
end

local function Build()
    f = W.Window("ComptoirDeGuildeComposer", UIParent, 350, 566, L["Nouvelle commande"])
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    tinsert(UISpecialFrames, "ComptoirDeGuildeComposer")

    local iconBtn = CreateFrame("Button", nil, f)
    iconBtn:SetSize(40, 40)
    iconBtn:SetPoint("TOPLEFT", 16, -32)
    f.icon = W.Icon(iconBtn, 40)
    f.icon:SetPoint("CENTER")
    iconBtn:SetScript("OnEnter", function(self) Data.ShowRecipeTooltip(self, state.rid) end)
    iconBtn:SetScript("OnLeave", GameTooltip_Hide)
    f.name = W.Text(f, "GameFontNormalLarge")
    f.name:SetPoint("TOPLEFT", iconBtn, "TOPRIGHT", 10, -2)
    f.name:SetPoint("RIGHT", -16, 0)
    f.sub = W.Text(f, "GameFontHighlightSmall")
    f.sub:SetPoint("TOPLEFT", f.name, "BOTTOMLEFT", 0, -4)
    f.sub:SetPoint("RIGHT", -16, 0)

    local qLabel = W.Text(f, "GameFontNormal", L["Quantité"])
    qLabel:SetPoint("TOPLEFT", 18, -90)
    f.qty = W.Stepper(f, 1, 200, function(v) state.qty = v Refresh() end)
    f.qty:SetPoint("LEFT", qLabel, "RIGHT", 16, 0)

    local h1 = W.Header(f, L["Composants à joindre"])
    h1:SetPoint("TOPLEFT", 18, -124)
    f.rows = {}
    for i = 1, ROWS do
        local r = CreateFrame("Button", nil, f)
        r:SetHeight(24)
        r:SetPoint("TOPLEFT", 14, -142 - (i - 1) * 24)
        r:SetPoint("RIGHT", -16, 0)
        r.check = CreateFrame("CheckButton", nil, r, "UICheckButtonTemplate")
        r.check:SetSize(24, 24)
        r.check:SetPoint("LEFT")
        r.icon = W.Icon(r, 18)
        r.icon:SetPoint("LEFT", r.check, "RIGHT", 2, 0)
        r.name = W.Text(r, "GameFontHighlightSmall")
        r.name:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
        r.name:SetPoint("RIGHT", -110, 0)
        r.name:SetWordWrap(false)
        r.right = W.Text(r, "GameFontHighlightSmall", "", "RIGHT")
        r.right:SetPoint("RIGHT")
        local function toggle()
            state.checks[r.itemID] = not state.checks[r.itemID]
            PlaySound(state.checks[r.itemID] and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
            Refresh()
        end
        r.check:SetScript("OnClick", toggle)
        r:SetScript("OnClick", toggle)
        r:SetScript("OnEnter", function(self)
            if not self.itemID then return end   -- ligne de texte (conseil, « Aucun composant ») : pas d'infobulle
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetItemByID(self.itemID)
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", GameTooltip_Hide)
        f.rows[i] = r
    end
    f.hint = W.Text(f, "GameFontDisableSmall")
    f.hint:SetPoint("TOPLEFT", 20, -142 - ROWS * 24 - 4)
    f.hint:SetPoint("RIGHT", -16, 0)

    local h2 = W.Header(f, L["Argent à joindre"])
    h2:SetPoint("TOPLEFT", 18, -364)
    f.money = W.MoneyInput(f, function() Refresh() end)
    f.money:SetPoint("TOPLEFT", 14, -382)
    local moneyHint = W.Text(f, "GameFontDisableSmall", L["Paiement ou pourboire, facultatif."])
    moneyHint:SetPoint("LEFT", f.money, "RIGHT", -10, 0)
    moneyHint:SetPoint("RIGHT", -16, 0)

    local h3 = W.Header(f, L["Note pour l'artisan"])
    h3:SetPoint("TOPLEFT", 18, -414)
    f.note = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
    f.note:SetHeight(20)
    f.note:SetPoint("TOPLEFT", 24, -432)
    f.note:SetPoint("RIGHT", -20, 0)
    f.note:SetAutoFocus(false)
    f.note:SetMaxLetters(120)
    f.note:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    f.note.Instructions = W.Text(f.note, "GameFontDisableSmall", L["Facultatif, par exemple « pas pressé »"])
    f.note.Instructions:SetPoint("LEFT", 2, 0)
    f.note:HookScript("OnTextChanged", function(self) self.Instructions:SetShown(self:GetText() == "") end)

    f.summary = W.Text(f, "GameFontHighlightSmall")
    f.summary:SetPoint("TOPLEFT", 18, -466)
    f.summary:SetPoint("RIGHT", -16, 0)
    f.summary:SetSpacing(2)

    f.go = W.Button(f, L["Préparer le courrier"], 220, 26)
    f.go:SetPoint("BOTTOM", 0, 34)
    f.go:SetScript("OnClick", Submit)
    f.goHint = W.Text(f, "GameFontDisableSmall", "", "CENTER")
    f.goHint:SetPoint("BOTTOM", 0, 16)

    f:HookScript("OnHide", function() state.rid = nil end)
end

function C.Open(rid, crafter)
    if not f then Build() end
    -- récolte : on commande plutôt par pile (20 par défaut)
    local qty = Data.IsGather(rid) and 20 or 1
    state = { rid = rid, crafter = crafter, qty = qty, checks = {} }
    f.qty:SetValue(qty, true)
    f.money:SetCopper(0)
    f.note:SetText("")
    f:ClearAllPoints()
    local main = ns.UI.frame
    if main and main:IsShown() then
        f:SetPoint("TOPLEFT", main, "TOPRIGHT", 6, 0)
    else
        f:SetPoint("CENTER", 200, 40)
    end
    f:Show()
    PlaySound(SOUNDKIT.IG_CHARACTER_INFO_OPEN)
    Refresh()
end

function C.Hide()
    if f then f:Hide() end
end

ns.Listen("ITEMS_LOADED", Refresh)
ns.Listen("MAIL_STATE", Refresh)
ns.Listen("DATA_CHANGED", Refresh)
ns.On("BAG_UPDATE_DELAYED", function() ns.Debounce("composerBags", 0.3, Refresh) end)
ns.On("PLAYER_MONEY", Refresh)
