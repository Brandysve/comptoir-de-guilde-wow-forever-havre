-- Le Comptoir de Guilde : sérialisation compacte et découpage en messages d'addon
-- Aucun appel à l'API du jeu ici : ce fichier est testé hors jeu.
local _, ns = ...

local Ser = {}
ns.Ser = Ser

-- Caractères réservés : ^ (séparateur de jetons), ~ (échappement), | (codes de chat du jeu),
-- retours à la ligne et caractère nul.
local ESC = { ["~"] = "~t", ["^"] = "~c", ["|"] = "~p", ["\n"] = "~n", ["\r"] = "~r", ["\0"] = "~z" }
local UNESC = { t = "~", c = "^", p = "|", n = "\n", r = "\r", z = "\0" }

local function esc(s) return (s:gsub("[~^|\n\r%z]", ESC)) end
local function unesc(s) return (s:gsub("~(.)", UNESC)) end

local function write(v, out)
    local t = type(v)
    if t == "string" then
        out[#out + 1] = "^S" .. esc(v)
    elseif t == "number" then
        if v == math.floor(v) and v > -1e15 and v < 1e15 then
            out[#out + 1] = "^N" .. string.format("%.0f", v)
        else
            out[#out + 1] = "^D" .. tostring(v)
        end
    elseif t == "boolean" then
        out[#out + 1] = v and "^Y" or "^F"
    elseif t == "table" then
        out[#out + 1] = "^T"
        for k, val in pairs(v) do
            local kt, vt = type(k), type(val)
            if (kt == "string" or kt == "number") and vt ~= "function" and vt ~= "userdata" then
                write(k, out)
                write(val, out)
            end
        end
        out[#out + 1] = "^E"
    end
end

function Ser.Encode(v)
    local out = {}
    write(v, out)
    return table.concat(out)
end

-- Renvoie la valeur décodée, ou nil si le texte est invalide
function Ser.Decode(s)
    if type(s) ~= "string" then return nil end
    local stack, cur, key, root = {}, nil, nil, nil
    local hasKey = false
    local function put(v)
        if not cur then root = v return true end
        if not hasKey then key, hasKey = v, true
        else
            if key ~= nil then cur[key] = v end
            key, hasKey = nil, false
        end
        return true
    end
    for tag, body in s:gmatch("%^(%u)([^%^]*)") do
        if tag == "S" then put(unesc(body))
        elseif tag == "N" or tag == "D" then
            local n = tonumber(body)
            if not n then return nil end
            put(n)
        elseif tag == "Y" then put(true)
        elseif tag == "F" then put(false)
        elseif tag == "T" then
            local t = {}
            if cur then
                stack[#stack + 1] = { cur, key, hasKey }
                -- la table devient la valeur de la clé courante : on la rattache à la fermeture
            else
                root = t
            end
            cur, key, hasKey = t, nil, false
        elseif tag == "E" then
            if not cur then return nil end
            local done = cur
            local top = table.remove(stack)
            if top then
                cur, key, hasKey = top[1], top[2], top[3]
                put(done)
            else
                cur = nil
            end
        else
            return nil
        end
    end
    if cur ~= nil or #stack > 0 then return nil end
    return root
end

---------------------------------------------------------------------------
-- Découpage : un message d'addon fait 255 octets maximum.
-- Premier caractère : A = message complet, B = début, C = suite, D = fin.
-- On ne coupe jamais au milieu d'un caractère UTF-8.
---------------------------------------------------------------------------
Ser.CHUNK = 250

function Ser.Split(data, size)
    size = size or Ser.CHUNK
    local body = size - 1
    if #data <= body then return { "A" .. data } end
    local parts, pos, len = {}, 1, #data
    while pos <= len do
        local last = math.min(pos + body - 1, len)
        if last < len then
            -- reculer tant que le caractère suivant est un octet de continuation UTF-8
            while last > pos do
                local nb = data:byte(last + 1)
                if nb and nb >= 128 and nb < 192 then last = last - 1 else break end
            end
        end
        parts[#parts + 1] = data:sub(pos, last)
        pos = last + 1
    end
    for i = 1, #parts do
        local flag = (i == 1) and "B" or (i == #parts and "D" or "C")
        parts[i] = flag .. parts[i]
    end
    return parts
end

-- Réassemblage par expéditeur. Renvoie le message complet, ou nil s'il en manque.
function Ser.NewAssembler()
    local buffers = {}
    return function(sender, chunk)
        local flag, body = chunk:sub(1, 1), chunk:sub(2)
        if flag == "A" then
            buffers[sender] = nil
            return body
        elseif flag == "B" then
            buffers[sender] = { body }
        elseif flag == "C" then
            local b = buffers[sender]
            if b then b[#b + 1] = body end
        elseif flag == "D" then
            local b = buffers[sender]
            buffers[sender] = nil
            if b then
                b[#b + 1] = body
                return table.concat(b)
            end
        end
        return nil
    end
end
