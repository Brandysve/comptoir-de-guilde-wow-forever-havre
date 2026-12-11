-- Le Comptoir de Guilde : petits composants d'interface (style natif Blizzard)
local ADDON, ns = ...
local L = ns.L

local W = {}
ns.W = W

W.GREEN = "3fd35c"
W.RED = "ff5a5a"
W.GREY = "9d9d9d"

function W.Text(parent, font, text, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
    fs:SetText(text or "")
    fs:SetJustifyH(justify or "LEFT")
    fs:SetWordWrap(true)
    return fs
end

function W.Button(parent, text, w, h)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(w or 120, h or 22)
    b:SetText(text or "")
    return b
end

function W.Pane(parent)
    return CreateFrame("Frame", nil, parent, "InsetFrameTemplate")
end

function W.Icon(parent, size, layer)
    local t = parent:CreateTexture(nil, layer or "ARTWORK")
    t:SetSize(size, size)
    t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    return t
end

-- Bandeau de section : texte doré + filet discret
function W.Header(parent, text)
    local fs = W.Text(parent, "GameFontNormal", text)
    local line = parent:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(1, 0.82, 0, 0.18)
    line:SetHeight(1)
    line:SetPoint("LEFT", fs, "RIGHT", 8, 0)
    line:SetPoint("RIGHT", parent, "RIGHT", -12, 0)
    fs.line = line
    return fs
end

-- Message centré pour les listes vides
function W.Empty(parent)
    local fs = W.Text(parent, "GameFontDisable", "", "CENTER")
    fs:SetPoint("TOPLEFT", 24, -40)
    fs:SetPoint("TOPRIGHT", -24, -40)
    fs:SetSpacing(3)
    return fs
end

function W.SetTooltip(frame, title, text)
    frame:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(title, 1, 1, 1)
        if text then GameTooltip:AddLine(text, nil, nil, nil, true) end
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", GameTooltip_Hide)
end

-- Ligne de liste : surbrillance au survol + état sélectionné
function W.RowBase(row)
    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    row.sel = row:CreateTexture(nil, "BACKGROUND")
    row.sel:SetAllPoints()
    row.sel:SetColorTexture(1, 0.82, 0, 0.13)
    row.sel:Hide()
    row:RegisterForClicks("LeftButtonUp")
end

-- Liste défilante (ScrollBox moderne). build(row) une fois par ligne, update(row, data) à chaque affichage.
-- extentFn(data) facultatif : hauteur propre à chaque ligne (titres de catégorie plus bas que les recettes)
function W.List(parent, extent, build, update, extentFn)
    local rows = {}
    local box = CreateFrame("Frame", nil, parent, "WowScrollBoxList")
    local bar = CreateFrame("EventFrame", nil, parent, "MinimalScrollBar")
    box:SetPoint("TOPLEFT", 4, -4)
    box:SetPoint("BOTTOMRIGHT", -16, 4)
    bar:SetPoint("TOPLEFT", box, "TOPRIGHT", 2, -2)
    bar:SetPoint("BOTTOMLEFT", box, "BOTTOMRIGHT", 2, 2)
    local view = CreateScrollBoxListLinearView()
    if extentFn and view.SetElementExtentCalculator then
        view:SetElementExtentCalculator(function(_, data) return extentFn(data) or extent end)
    else
        view:SetElementExtent(extent)
    end
    view:SetElementInitializer("Button", function(row, data)
        if not row.built then
            row.built = true
            ns.Try(build, row)
            -- les erreurs dans les clics sont affichées dans le chat au lieu d'être silencieuses
            for _, f in ipairs({ row, row.btn }) do
                local h = f.GetScript and f:GetScript("OnClick")
                if h then f:SetScript("OnClick", function(...) ns.Try(h, ...) end) end
            end
            rows[#rows + 1] = row
        end
        row.data = data
        ns.Try(update, row, data)
    end)
    ScrollUtil.InitScrollBoxListWithScrollBar(box, bar, view)
    if ScrollUtil.AddManagedScrollBarVisibilityBehavior then
        ScrollUtil.AddManagedScrollBarVisibilityBehavior(box, bar)
    end
    local list = { box = box, bar = bar }
    function list:SetData(items, keepPosition)
        local retain = ScrollBoxConstants and (keepPosition and ScrollBoxConstants.RetainScrollPosition or ScrollBoxConstants.DiscardScrollPosition)
        box:SetDataProvider(CreateDataProvider(items), retain)
    end
    -- Met à jour les lignes affichées. On garde nous-mêmes la liste des lignes créées
    -- plutôt que de dépendre de ScrollBox:ForEachFrame, absent ou différent sur certains clients.
    function list:Refresh()
        for _, row in ipairs(rows) do
            if row.data and row:IsShown() then ns.Try(update, row, row.data) end
        end
    end
    return list
end

-- Champ numérique avec boutons − et +
function W.Stepper(parent, min, max, onChange)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(110, 24)
    local minus = W.Button(f, "-", 26, 22)
    minus:SetPoint("LEFT")
    local box = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
    box:SetSize(40, 20)
    box:SetPoint("LEFT", minus, "RIGHT", 10, 0)
    box:SetAutoFocus(false)
    box:SetNumeric(true)
    box:SetMaxLetters(3)
    box:SetJustifyH("CENTER")
    local plus = W.Button(f, "+", 26, 22)
    plus:SetPoint("LEFT", box, "RIGHT", 6, 0)
    f.value = min
    function f:SetValue(v, silent)
        v = math.max(min, math.min(max, math.floor(tonumber(v) or min)))
        f.value = v
        box:SetText(tostring(v))
        minus:SetEnabled(v > min)
        plus:SetEnabled(v < max)
        if not silent and onChange then onChange(v) end
    end
    minus:SetScript("OnClick", function() f:SetValue(f.value - 1) end)
    plus:SetScript("OnClick", function() f:SetValue(f.value + 1) end)
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    box:SetScript("OnEditFocusLost", function(self) f:SetValue(self:GetText()) end)
    box:SetScript("OnTextChanged", function(self, user)
        if user then
            local v = tonumber(self:GetText())
            if v and v >= min and v <= max and v ~= f.value then
                f.value = v
                minus:SetEnabled(v > min)
                plus:SetEnabled(v < max)
                if onChange then onChange(v) end
            end
        end
    end)
    f:SetValue(min, true)
    return f
end

-- Saisie d'argent : po / pa / pc
function W.MoneyInput(parent, onChange)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(190, 22)
    local boxes = {}
    local specs = { { "po", 60, 6 }, { "pa", 32, 2 }, { "pc", 32, 2 } }
    local prev
    for i, s in ipairs(specs) do
        local b = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
        b:SetSize(s[2], 20)
        b:SetAutoFocus(false)
        b:SetNumeric(true)
        b:SetMaxLetters(s[3])
        b:SetJustifyH("RIGHT")
        if prev then b:SetPoint("LEFT", prev.label, "RIGHT", 12, 0) else b:SetPoint("LEFT", 6, 0) end
        b.label = W.Text(f, "GameFontHighlightSmall", s[1])
        b.label:SetPoint("LEFT", b, "RIGHT", 4, 0)
        b:SetScript("OnTextChanged", function(_, user) if user and onChange then onChange(f:GetCopper()) end end)
        b:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
        b:SetScript("OnTabPressed", function() local n = boxes[i % 3 + 1] n:SetFocus() end)
        boxes[i] = b
        prev = b
    end
    function f:GetCopper()
        local g = tonumber(boxes[1]:GetText()) or 0
        local s = tonumber(boxes[2]:GetText()) or 0
        local c = tonumber(boxes[3]:GetText()) or 0
        return g * 10000 + math.min(s, 99) * 100 + math.min(c, 99)
    end
    function f:SetCopper(v)
        v = v or 0
        boxes[1]:SetText(v >= 10000 and tostring(math.floor(v / 10000)) or "")
        local s = math.floor(v / 100) % 100
        boxes[2]:SetText(s > 0 and tostring(s) or "")
        boxes[3]:SetText(v % 100 > 0 and tostring(v % 100) or "")
    end
    return f
end

-- Petit point d'état (en ligne / hors ligne)
function W.StatusDot(parent)
    local t = parent:CreateTexture(nil, "OVERLAY")
    t:SetSize(14, 14)
    function t:SetOnline(on)
        t:SetTexture(on and "Interface\\FriendsFrame\\StatusIcon-Online" or "Interface\\FriendsFrame\\StatusIcon-Offline")
        t:SetDesaturated(not on)
        t:SetAlpha(on and 1 or 0.5)
    end
    return t
end

-- Fenêtre de base du jeu (cadre, titre, bouton fermer), avec ou sans portrait
function W.Window(name, parent, w, h, title, portrait)
    local f = CreateFrame("Frame", name, parent or UIParent, "ButtonFrameTemplate")
    f:SetSize(w, h)
    if f.SetTitle then f:SetTitle(title)
    elseif f.TitleText then f.TitleText:SetText(title)
    elseif f.TitleContainer and f.TitleContainer.TitleText then f.TitleContainer.TitleText:SetText(title) end
    if portrait then
        if f.SetPortraitToAsset then f:SetPortraitToAsset(portrait)
        elseif f.PortraitContainer and f.PortraitContainer.portrait then f.PortraitContainer.portrait:SetTexture(portrait) end
    elseif ButtonFrameTemplate_HidePortrait then
        ButtonFrameTemplate_HidePortrait(f)
    end
    if ButtonFrameTemplate_HideButtonBar then ButtonFrameTemplate_HideButtonBar(f) end
    if f.Inset then f.Inset:Hide() end
    f:EnableMouse(true)
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    return f
end

-- Confirmation générique : W.Confirm("Texte ?", L["Oui"], function() ... end)
StaticPopupDialogs["ATELIER_CONFIRM"] = {
    text = "%s",
    button1 = YES or L["Oui"],
    button2 = NO or L["Non"],
    OnAccept = function(_, data) if data and data.fn then data.fn() end end,
    timeout = 0, whileDead = true, hideOnEscape = true, showAlert = false,
}

function W.Confirm(text, accept, fn)
    StaticPopupDialogs["ATELIER_CONFIRM"].button1 = accept or YES or L["Oui"]
    StaticPopup_Show("ATELIER_CONFIRM", text, nil, { fn = fn })
end

-- Emblème de la guilde en filigrane, derrière le contenu d'un panneau.
-- Affiché seulement si la guilde a un emblème (voir ns.Brand), sinon rien.
local logos = {}
function W.Logo(pane, alpha)
    local t = pane:CreateTexture(nil, "BORDER")
    t:SetSize(400, 200)
    t:SetPoint("CENTER", pane, "CENTER", 0, -40)
    t:SetAlpha(alpha or 0.07)
    logos[#logos + 1] = t
    W.ApplyBrand()
    return t
end

function W.ApplyBrand()
    local brand = ns.Brand and ns.Brand()
    for _, t in ipairs(logos) do
        if brand then t:SetTexture(brand.logo) t:Show() else t:Hide() end
    end
end
ns.Listen("GUILD_READY", function() W.ApplyBrand() end)
