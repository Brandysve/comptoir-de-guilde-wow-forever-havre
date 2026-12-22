#!/usr/bin/env python3
"""Génère ComptoirDeGuilde/ForeverData.lua : recettes propres à WoW Forever pour le Comptoir des recettes.

Source : LibProfessionDB / ProfessionDB (auteur Pimptasty, licence GPLv3 depuis la v1.10.3),
dossier Data/Forever/_core. Ses données Forever viennent des tables du client Forever (wago.tools),
des maîtres et marchands relevés en jeu (TOGTools Profession Capture), et, à défaut, de valeurs
classiques signalées comme empruntées (lib:LoadBorrowed). On n'embarque que des faits (identifiants,
compétences, prix), pas les fichiers de la bibliothèque.

Contenu généré :
  - F.teach[métier] = { sort, compétence, coût, drapeaux, … } : recettes apprises chez un maître
    (source « maître », ou aucune autre source connue ; ni données d'office, ni « jamais implantées »).
    Drapeaux : 1 = compétence empruntée au classique (à confirmer), 2 = coût repris du classique (approximatif).
  - F.item[objet] = { métier, compétence, sort, v = { pnj, prix (pc), … } } : objets de recette de Forever,
    avec les marchands relevés en jeu sur Forever.
  - F.craft[sort] = objet fabriqué (icône de la recette).
  - F.npc[pnj] = nom anglais des marchands de Forever absents de RecipeData.lua.

Utilisation (depuis la racine du dépôt, après build_recipe_db.py qui fournit les coûts classiques) :
  python3 tools/recettes/build_forever_data.py <dossier ProfessionDB> ComptoirDeGuilde/RecipeData.lua ComptoirDeGuilde/ForeverData.lua
"""
import os
import re
import sys

PROFS = {171: "Alchemy", 164: "Blacksmithing", 185: "Cooking", 333: "Enchanting", 202: "Engineering",
         129: "Firstaid", 165: "Leatherworking", 186: "Mining", 197: "Tailoring"}

TOKEN = re.compile(r'\s*(?:(--[^\n]*)|("(?:\\.|[^"\\])*")|(-?\d+(?:\.\d+)?)|([A-Za-z_][A-Za-z_0-9]*)|(.))', re.S)


def tokens(src):
    for m in TOKEN.finditer(src):
        com, s, num, ident, ch = m.groups()
        if com:
            continue
        if s is not None:
            yield ("s", bytes(s[1:-1], "utf-8").decode("unicode_escape"))
        elif num is not None:
            yield ("n", float(num) if "." in num else int(num))
        elif ident is not None:
            yield ("i", ident)
        elif ch and not ch.isspace():
            yield ("p", ch)


class Parser:
    """Littéraux Lua (tables, chaînes, nombres, true/false/nil) : de quoi lire des fichiers de données."""

    def __init__(self, toks):
        self.t = list(toks)
        self.i = 0

    def peek(self, k=0):
        return self.t[self.i + k] if self.i + k < len(self.t) else (None, None)

    def take(self, kind=None, val=None):
        tok = self.peek()
        if (kind and tok[0] != kind) or (val is not None and tok[1] != val):
            raise ValueError("attendu %s %s, trouvé %s" % (kind, val, tok))
        self.i += 1
        return tok

    def value(self):
        kind, v = self.peek()
        if kind == "p" and v == "{":
            return self.table()
        if kind in ("s", "n"):
            self.i += 1
            return v
        if kind == "i" and v in ("true", "false", "nil"):
            self.i += 1
            return {"true": True, "false": False, "nil": None}[v]
        raise ValueError("valeur inattendue %s" % ((kind, v),))

    def table(self):
        self.take("p", "{")
        out, n = {}, 1
        while self.peek() != ("p", "}"):
            if self.peek() == ("p", "["):
                self.take("p", "[")
                key = self.value()
                self.take("p", "]")
                self.take("p", "=")
                out[key] = self.value()
            elif self.peek()[0] == "i" and self.peek(1) == ("p", "="):
                key = self.take("i")[1]
                self.take("p", "=")
                out[key] = self.value()
            else:
                out[n] = self.value()
                n += 1
            if self.peek() in (("p", ","), ("p", ";")):
                self.i += 1
        self.take("p", "}")
        return out


def calls(path, name):
    """Arguments de chaque appel lib:<name>(…) du fichier."""
    src = open(path, encoding="utf-8").read()
    out = []
    for m in re.finditer(r"lib:%s\(" % name, src):
        p = Parser(tokens(src[m.end():]))
        args = [p.value()]
        while p.peek() == ("p", ","):
            p.i += 1
            args.append(p.value())
        out.append(args)
    return out


def as_list(t):
    return [t[i] for i in sorted(k for k in t if isinstance(k, int))] if isinstance(t, dict) else []


def lua_str(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def classic(recipe_data):
    """Ce que RecipeData.lua connaît déjà : coûts classiques des maîtres, objets de recette, PNJ."""
    src = open(recipe_data, encoding="utf-8").read()
    cost = {}
    m = re.search(r"^D\.teach = \{\n(.*?)^\}", src, re.M | re.S)
    if m:
        for line in m.group(1).splitlines():
            nums = [int(x) for x in re.findall(r"-?\d+", line.split("=", 1)[1])]
            for i in range(0, len(nums) - 2, 3):
                cost[nums[i]] = nums[i + 2]
    npcs = set(int(x) for x in re.findall(r"^\[(\d+)\]=\{\"", src.split("D.quest")[0], re.M))
    return cost, npcs


def main(pdb, recipe_data, out):
    core = os.path.join(pdb, "Data", "Forever", "_core")
    cost, known_npcs = classic(recipe_data)

    borrowed_skill = set()
    for prof in PROFS.values():
        for args in calls(os.path.join(core, prof + ".lua"), "LoadBorrowed"):
            if args[0] == "requiredSkill":
                borrowed_skill |= set(as_list(args[2]))
    hidden = set()
    for args in calls(os.path.join(core, "HiddenRecipes.lua"), "LoadHiddenRecipes"):
        hidden |= set(k for k, v in args[0].items() if v)
    auto = {}
    for args in calls(os.path.join(core, "AcquireMethods.lua"), "LoadAcquireMethods"):
        auto.update(args[0])
    items = {}
    for args in calls(os.path.join(core, "RecipeItems.lua"), "LoadRecipeItems"):
        items.update({k: v for k, v in args[0].items() if isinstance(v, int)})
    sources = {}
    for args in calls(os.path.join(core, "Sources.lua"), "LoadSources"):
        sources.update(args[0])
    vend, prices, names = {}, {}, {}
    vs = os.path.join(core, "VendorSources.lua")
    for args in calls(vs, "LoadSources"):
        for sid, s in args[0].items():
            vend[sid] = as_list(s.get("v", {}))
    for args in calls(vs, "LoadVendorCosts"):
        for sid, per in args[0].items():
            for npc, parts in per.items():
                g = sum(p.get("g", 0) for p in as_list(parts) if isinstance(p, dict))
                prices[(sid, npc)] = g
    for f in ("SourceNames.lua", "VendorSources.lua"):
        for args in calls(os.path.join(core, f), "LoadSourceNames"):
            names.update(args[0])

    teach, fitem, used, craft = {}, {}, set(), {}
    for k, prof in PROFS.items():
        recs = {}
        for args in calls(os.path.join(core, prof + ".lua"), "LoadCore"):
            recs.update(args[1])
        lst = []
        for sid, r in recs.items():
            if r.get("craftedItemId"):
                craft[sid] = r["craftedItemId"]
            if sid in hidden:
                continue
            req = r.get("requiredSkill")
            item = r.get("itemId") or items.get(sid)
            src = sources.get(sid)
            if item:
                v = []
                for npc in vend.get(sid, []):
                    v.append((npc, prices.get((sid, npc), 0)))
                    if npc not in known_npcs:
                        used.add(npc)
                fitem[item] = (k, req or 0, sid, v)
            # Chez un maître : la source le dit, ou rien d'autre ne l'apprend (ni objet, ni quête, ni butin).
            # Forever a ajouté des objets de recette pour certaines recettes de maître : les deux coexistent.
            trainer = bool(src and "t" in src) or (not item and not src)
            if not trainer or not req or auto.get(sid) == 1:
                continue   # pas un maître, compétence inconnue, ou donnée d'office avec le métier
            flags = 0
            if sid in borrowed_skill:
                flags |= 1
            c = cost.get(sid, 0)
            if c:
                flags |= 2
            lst.append((sid, req or 0, c, flags))
        teach[k] = sorted(lst, key=lambda x: (x[1], x[0]))

    w = []
    w.append("-- Le Comptoir de Guilde : recettes propres à WoW Forever (fichier généré, ne pas modifier)")
    w.append("-- Source : LibProfessionDB / ProfessionDB de Pimptasty (GPLv3), données Data/Forever,")
    w.append("-- par tools/recettes/build_forever_data.py. Les valeurs empruntées au classique sont signalées.")
    w.append("local _, ns = ...")
    w.append("local F = {}")
    w.append("ns.ForeverDB = F")
    w.append("")
    w.append("-- Recettes des maîtres : [métier] = { sort, compétence, coût (pc, 0 : inconnu), drapeaux, … }")
    w.append("--   drapeaux : 1 = compétence reprise du classique (à confirmer), 2 = coût repris du classique (approximatif)")
    w.append("F.teach = {")
    for k in sorted(teach):
        w.append("[%d]={%s}," % (k, ",".join("%d,%d,%d,%d" % e for e in teach[k])))
    w.append("}")
    w.append("")
    w.append("-- Objets de recette : [objet] = { métier, compétence, sort appris, v = { marchand vu sur Forever, prix (pc), … } }")
    w.append("F.item = {")
    for item in sorted(fitem):
        k, req, sid, v = fitem[item]
        part = "%d,%d,%d" % (k, req, sid)
        if v:
            part += ",v={%s}" % ",".join("%d,%d" % x for x in v)
        w.append("[%d]={%s}," % (item, part))
    w.append("}")
    w.append("")
    w.append("-- Objet fabriqué par chaque recette : [sort] = objet (pour afficher la vraie icône de la recette)")
    w.append("F.craft = {")
    items_sorted = sorted(craft.items())
    for i in range(0, len(items_sorted), 12):
        w.append(",".join("[%d]=%d" % x for x in items_sorted[i:i + 12]) + ",")
    w.append("}")
    w.append("")
    w.append("-- Marchands de Forever absents de RecipeData.lua : [pnj] = nom anglais (le jeu traduit s'il le peut)")
    w.append("F.npc = {")
    for npc in sorted(used):
        if npc in names:
            w.append("[%d]=%s," % (npc, lua_str(names[npc])))
    w.append("}")
    open(out, "w", encoding="utf-8", newline="\n").write("\n".join(w) + "\n")
    print("maîtres", {k: len(v) for k, v in teach.items()}, "objets", len(fitem),
          "avec marchand", sum(1 for v in fitem.values() if v[3]), "pnj", len(used))


if __name__ == "__main__":
    main(*sys.argv[1:4])
