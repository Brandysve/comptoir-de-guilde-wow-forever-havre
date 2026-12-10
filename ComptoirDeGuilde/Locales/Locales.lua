-- Le Comptoir de Guilde : système de traduction
-- Le français est la langue de référence : L["texte français"] renvoie la traduction
-- si elle existe pour la langue du client, sinon le texte français lui-même.
local _, ns = ...
ns.LOCALE = GetLocale and GetLocale() or "frFR"
ns.L = setmetatable({}, { __index = function(_, k) return k end })
