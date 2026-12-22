-- Le Comptoir de Guilde : bouton de la minicarte (déplaçable autour de la carte, compteur de commandes)
local ADDON, ns = ...
local L = ns.L

local btn
local M = {}
ns.Minimap = M

local function Place()
    local angle = math.rad(ns.db.ui.minimap.angle or 200)
    local r = (Minimap:GetWidth() / 2) + 10
    btn:ClearAllPoints()
    btn:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * r, math.sin(angle) * r)
end

local function UpdateBadge()
    if not btn then return end
    local n = ns.Orders.IncomingActive()
    btn.badge:SetShown(n > 0)
    btn.badgeText:SetShown(n > 0)
    btn.badgeText:SetText(n > 9 and "9+" or tostring(n))
    -- lueur qui pulse tant qu'il reste une nouveauté non consultée
    local unseen = ns.Orders.UnseenCount()
    if unseen > 0 then
        btn.glow:Show()
        if not btn.pulse:IsPlaying() then btn.pulse:Play() end
    else
        btn.pulse:Stop()
        btn.glow:Hide()
    end
end

local function Build()
    btn = CreateFrame("Button", "ComptoirDeGuildeMinimapButton", Minimap)
    btn:SetSize(31, 31)
    btn:SetFrameStrata("MEDIUM")
    btn:SetFrameLevel(8)
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:RegisterForDrag("LeftButton")
    btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    bg:SetSize(20, 20)
    bg:SetPoint("TOPLEFT", 7, -5)
    -- Icône : l'emblème de la guilde s'il en a un, sinon une caisse de marchandises (neutre).
    -- Découpée en rond sous l'anneau doré.
    local icon = btn:CreateTexture(nil, "ARTWORK")
    btn.icon = icon
    icon:SetSize(20, 20)
    icon:SetPoint("TOPLEFT", 6, -5)
    -- Masque rond : objet MaskTexture, qu'on peut retirer le temps de changer les coordonnées
    -- (le jeu refuse SetTexCoord sur une texture masquée)
    if btn.CreateMaskTexture and icon.AddMaskTexture then
        local mask = btn:CreateMaskTexture()
        mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(icon)
        btn.mask = mask
    end
    M.ApplyBrand()
    local border = btn:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")

    btn.glow = btn:CreateTexture(nil, "OVERLAY", nil, 1)
    btn.glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    btn.glow:SetBlendMode("ADD")
    btn.glow:SetVertexColor(1, 0.8, 0.25)
    btn.glow:SetSize(50, 50)
    btn.glow:SetPoint("CENTER", icon, "CENTER", 0, 0)
    btn.glow:Hide()
    btn.pulse = btn.glow:CreateAnimationGroup()
    btn.pulse:SetLooping("BOUNCE")
    local fade = btn.pulse:CreateAnimation("Alpha")
    fade:SetFromAlpha(0.15)
    fade:SetToAlpha(1)
    fade:SetDuration(1.1)
    fade:SetSmoothing("IN_OUT")

    btn.badge = btn:CreateTexture(nil, "OVERLAY", nil, 2)
    btn.badge:SetTexture("Interface\\Common\\Indicator-Red")
    btn.badge:SetSize(16, 16)
    btn.badge:SetPoint("TOPRIGHT", 2, 2)
    btn.badgeText = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    btn.badgeText:SetPoint("CENTER", btn.badge, "CENTER", 0, 0)
    btn.badgeText:SetDrawLayer("OVERLAY", 3)

    btn:SetScript("OnClick", function(_, mouse)
        if mouse == "RightButton" then ns.UI.Show("incoming") return end
        if IsShiftKeyDown() and ns.RecipeBookUI and ns.RecipeBookUI.Enabled() then ns.RecipeBookUI.Toggle() return end
        -- s'il y a du nouveau, le clic y mène directement
        if ns.Orders.UnseenCount("t") > 0 then ns.UI.Show("incoming")
        elseif ns.Orders.UnseenCount("f") > 0 then ns.UI.Show("placed")
        else ns.UI.Toggle() end
    end)
    btn:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            ns.db.ui.minimap.angle = math.deg(math.atan2(cy / scale - my, cx / scale - mx))
            Place()
        end)
    end)
    btn:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    btn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("Le Comptoir de Guilde", 1, 1, 1)
        local n = ns.Orders.IncomingActive()
        if n > 0 then GameTooltip:AddLine((L["%d commande%s à fabriquer"]):format(n, n > 1 and "s" or ""), 1, 0.82, 0) end
        local u = ns.Orders.UnseenCount()
        if u > 0 then GameTooltip:AddLine((L["%d nouveauté%s à consulter"]):format(u, u > 1 and "s" or ""), 0.25, 0.83, 0.36) end
        GameTooltip:AddLine(L["Clic gauche : ouvrir le Comptoir"], 0.8, 0.8, 0.8)
        GameTooltip:AddLine(L["Clic droit : commandes à fabriquer"], 0.8, 0.8, 0.8)
        if not ns.RecipeBookUI or ns.RecipeBookUI.Enabled() then GameTooltip:AddLine(L["Maj+clic : le comptoir des recettes"], 0.8, 0.8, 0.8) end
        GameTooltip:AddLine(L["Glisser : déplacer le bouton"], 0.8, 0.8, 0.8)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", GameTooltip_Hide)
    Place()
    UpdateBadge()
end

-- Affiche ou masque le bouton selon l'option (/comptoir minicarte ou Mes métiers)
-- Icône : emblème de la guilde, ou caisse neutre (pas d'emblème, ou emblème masqué)
function M.ApplyBrand()
    if not btn or not btn.icon then return end
    local brand = ns.Brand()
    local icon = btn.icon
    if btn.mask then icon:RemoveMaskTexture(btn.mask) end
    icon:SetTexture(brand and brand.minimap or ns.NEUTRAL_ICON)
    if brand then icon:SetTexCoord(0, 1, 0, 1) else icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    if btn.mask then icon:AddMaskTexture(btn.mask) end
end

function M.Update()
    if ns.db.ui.minimap.hide then
        if btn then btn:Hide() end
    else
        if not btn then Build() end
        btn:Show()
    end
end

ns.Listen("GUILD_READY", function() M.Update() M.ApplyBrand() end)
ns.Listen("ORDERS_CHANGED", UpdateBadge)
ns.Listen("SEEN_CHANGED", UpdateBadge)
ns.Listen("ME_RESOLVED", UpdateBadge)
