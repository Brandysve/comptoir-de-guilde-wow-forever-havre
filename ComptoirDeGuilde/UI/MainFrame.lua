-- Le Comptoir de Guilde : fenêtre principale et onglets
local _, ns = ...
local L = ns.L
local W = ns.W

local UI = {}
ns.UI = UI

local TABS = {
    { key = "catalog", label = L["Catalogue"] },
    { key = "placed", label = L["Mes commandes"] },
    { key = "incoming", label = L["À fabriquer"] },
    { key = "profs", label = L["Mes métiers"] },
}

UI.builders = {}
UI.pages = {}
UI.current = 1

function UI.Register(key, builder) UI.builders[key] = builder end

local frame

local DOT = "|TInterface\\COMMON\\Indicator-Yellow:14:14:0:0|t"

-- Onglets : compteur des commandes à fabriquer, point jaune s'il y a du nouveau
local function UpdateTabLabels()
    if not frame then return end
    local n = ns.Orders.IncomingActive()
    local newIn, newOut = ns.Orders.UnseenCount("t"), ns.Orders.UnseenCount("f")
    local t3 = L["À fabriquer"] .. (n > 0 and (" |cffffffff(" .. n .. ")|r") or "") .. (newIn > 0 and (" " .. DOT) or "")
    local t2 = L["Mes commandes"] .. (newOut > 0 and (" " .. DOT) or "")
    frame.Tabs[3]:SetText(t3)
    frame.Tabs[2]:SetText(t2)
    if PanelTemplates_TabResize then
        PanelTemplates_TabResize(frame.Tabs[2], 0)
        PanelTemplates_TabResize(frame.Tabs[3], 0)
    end
end

function UI.Select(index)
    UI.current = index
    PanelTemplates_SetTab(frame, index)
    for i, t in ipairs(TABS) do
        local page = UI.pages[t.key]
        if page then page:SetShown(i == index) end
    end
    local page = UI.pages[TABS[index].key]
    if page and page.Refresh then ns.Try(page.Refresh, page) end
end

local function Build()
    frame = W.Window("ComptoirDeGuildeFrame", UIParent, 820, 540, "Le Comptoir de Guilde", "Interface\\Icons\\Trade_BlackSmithing")
    frame:SetPoint("CENTER", 0, 40)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame:Hide()
    tinsert(UISpecialFrames, "ComptoirDeGuildeFrame")
    UI.frame = frame

    frame.Tabs = {}
    for i, t in ipairs(TABS) do
        local tab = CreateFrame("Button", "ComptoirDeGuildeFrameTab" .. i, frame, "PanelTabButtonTemplate")
        tab:SetID(i)
        tab:SetText(t.label)
        if i == 1 then tab:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 12, 2)
        else tab:SetPoint("LEFT", frame.Tabs[i - 1], "RIGHT", 3, 0) end
        tab:SetScript("OnClick", function()
            PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
            UI.Select(i)
        end)
        frame.Tabs[i] = tab
        if PanelTemplates_TabResize then PanelTemplates_TabResize(tab, 0) end
    end
    PanelTemplates_SetNumTabs(frame, #TABS)

    local version = W.Text(frame, "GameFontDisableSmall", "v" .. ns.VERSION, "RIGHT")
    version:SetPoint("TOPRIGHT", frame, "BOTTOMRIGHT", -12, -4)
    version:SetAlpha(0.7)

    for _, t in ipairs(TABS) do
        local page = CreateFrame("Frame", nil, frame)
        page:SetAllPoints()
        page:Hide()
        ns.Try(UI.builders[t.key], page)
        UI.pages[t.key] = page
    end

    frame:HookScript("OnShow", function()
        PlaySound(SOUNDKIT.IG_CHARACTER_INFO_OPEN)
        ns.Data.RequestRoster()
        UpdateTabLabels()
        UI.Select(UI.current)
    end)
    frame:HookScript("OnHide", function()
        PlaySound(SOUNDKIT.IG_CHARACTER_INFO_CLOSE)
        if ns.Composer then ns.Composer.Hide() end
    end)
end

-- light : simple mise à jour des lignes visibles (noms d'objets chargés, statut en ligne…),
-- sans reconstruire les listes. Reconstruire une liste pendant un clic fait perdre ce clic.
local function RefreshVisible(light)
    if frame and frame:IsShown() then
        local page = UI.pages[TABS[UI.current].key]
        if not page then return end
        if light and page.Repaint then ns.Try(page.Repaint, page)
        elseif page.Refresh then ns.Try(page.Refresh, page) end
    end
end

function UI.Show(tabKey)
    if not ns.G then
        ns.Print(L["Vous devez faire partie d'une guilde pour utiliser le Comptoir."])
        return
    end
    if not frame then Build() end
    if tabKey then
        for i, t in ipairs(TABS) do if t.key == tabKey then UI.current = i end end
    end
    if frame:IsShown() then UI.Select(UI.current) else frame:Show() end
end

function UI.Toggle()
    if frame and frame:IsShown() then frame:Hide() else UI.Show() end
end

ns.Listen("DATA_CHANGED", function() ns.Debounce("uiData", 1, function() RefreshVisible(false) end) end)
ns.Listen("ROSTER_CHANGED", function() RefreshVisible(true) end)
ns.Listen("ITEMS_LOADED", function() RefreshVisible(true) end)
ns.Listen("MAIL_STATE", function() RefreshVisible(true) end)
ns.Listen("ORDERS_CHANGED", function()
    UpdateTabLabels()
    RefreshVisible(UI.current == 1)
end)
ns.Listen("SEEN_CHANGED", function()
    UpdateTabLabels()
    RefreshVisible(true)
end)
