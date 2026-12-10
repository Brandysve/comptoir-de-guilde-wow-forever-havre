-- Le Comptoir de Guilde : fenêtre du journal technique (/comptoir journal)
local _, ns = ...
local L = ns.L
local W = ns.W

local J = {}
ns.Journal = J

local f
local LEVEL = { erreur = "ERREUR", info = "info", tech = "tech" }

local function Text()
    local lines = {}
    for _, e in ipairs(ns.db.log) do
        lines[#lines + 1] = ("[%s] %-6s %s"):format(date("%d/%m %H:%M:%S", e.t), LEVEL[e.l] or e.l, e.m)
    end
    if #lines == 0 then return L["Le journal est vide."] end
    return table.concat(lines, "\n")
end

local function Refresh()
    if not f or not f:IsShown() then return end
    f.current = Text()
    f.edit:SetText(f.current)
    f.verbose:SetChecked(ns.db.settings.verbose and true or false)
    f.count:SetText((L["%d ligne%s · v%s"]):format(#ns.db.log, #ns.db.log > 1 and "s" or "", ns.VERSION))
    C_Timer.After(0, function() if f.scroll.SetVerticalScroll then f.scroll:SetVerticalScroll(f.scroll:GetVerticalScrollRange()) end end)
end

local function Build()
    f = W.Window("ComptoirDeGuildeJournal", UIParent, 620, 440, L["Journal du Comptoir"])
    f:SetPoint("CENTER", 0, 60)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    tinsert(UISpecialFrames, "ComptoirDeGuildeJournal")

    local hint = W.Text(f, "GameFontDisableSmall",
        L["Erreurs et informations techniques, sans passer par le chat. Pour signaler un problème : « Tout sélectionner », puis Ctrl+C."])
    hint:SetPoint("TOPLEFT", 16, -32)
    hint:SetPoint("RIGHT", -16, 0)

    local pane = W.Pane(f)
    pane:SetPoint("TOPLEFT", 10, -54)
    pane:SetPoint("BOTTOMRIGHT", -10, 44)

    f.scroll = CreateFrame("ScrollFrame", nil, pane, "UIPanelScrollFrameTemplate")
    f.scroll:SetPoint("TOPLEFT", 8, -8)
    f.scroll:SetPoint("BOTTOMRIGHT", -28, 8)
    f.edit = CreateFrame("EditBox", nil, f.scroll)
    f.edit:SetMultiLine(true)
    f.edit:SetAutoFocus(false)
    f.edit:SetFontObject(ChatFontSmall or ChatFontNormal or GameFontHighlightSmall)
    f.edit:SetWidth(540)
    f.edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    -- lecture seule : toute frappe est annulée
    f.edit:SetScript("OnTextChanged", function(self, user) if user then self:SetText(f.current or "") end end)
    f.scroll:SetScrollChild(f.edit)

    local selectAll = W.Button(f, L["Tout sélectionner"], 150, 24)
    selectAll:SetPoint("BOTTOMLEFT", 12, 12)
    selectAll:SetScript("OnClick", function()
        f.edit:SetFocus()
        f.edit:HighlightText()
    end)
    local clear = W.Button(f, L["Effacer"], 100, 24)
    clear:SetPoint("LEFT", selectAll, "RIGHT", 6, 0)
    clear:SetScript("OnClick", function()
        W.Confirm(L["Effacer le journal du Comptoir ?"], L["Effacer"], function()
            wipe(ns.db.log)
            Refresh()
        end)
    end)

    f.verbose = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
    f.verbose:SetSize(24, 24)
    f.verbose:SetPoint("LEFT", clear, "RIGHT", 14, 0)
    local vLabel = W.Text(f, "GameFontHighlightSmall", L["Erreurs aussi dans mon chat"])
    vLabel:SetPoint("LEFT", f.verbose, "RIGHT", 2, 0)
    f.verbose:SetScript("OnClick", function(self)
        ns.db.settings.verbose = self:GetChecked() and true or false
    end)

    f.count = W.Text(f, "GameFontDisableSmall", "", "RIGHT")
    f.count:SetPoint("BOTTOMRIGHT", -16, 18)

    f:HookScript("OnShow", Refresh)
end

function J.Show()
    if not f then Build() end
    f:Show()
    Refresh()
end

function J.Toggle()
    if f and f:IsShown() then f:Hide() else J.Show() end
end

ns.Listen("LOG_CHANGED", function() ns.Debounce("journal", 0.5, Refresh) end)
