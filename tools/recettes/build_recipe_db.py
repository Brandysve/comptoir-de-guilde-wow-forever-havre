#!/usr/bin/env python3
"""Génère ComptoirDeGuilde/RecipeData.lua (Comptoir des recettes) depuis la base du monde classique
de CMaNGOS (https://github.com/cmangos/classic-db, licence GPLv3).

Contenu généré :
  - objets de recette (patrons, plans, formules…) : métier, compétence requise, réputation,
    et leurs sources (marchands, butin de monstres, quêtes, coffres, contenants) ;
  - maîtres de métier (PNJ, rang le plus haut qu'ils enseignent, position) ;
  - PNJ cités : nom anglais (le jeu traduit à l'exécution si possible), faction, carte et position monde.

Utilisation (depuis la racine du dépôt) :
  python3 tools/recettes/parse_sql.py <ClassicDB.sql> <tables.pkl>
  python3 tools/recettes/build_recipe_db.py <tables.pkl> ComptoirDeGuilde/RecipeData.lua

Liste de référence des maîtres (D.teach) : les lignes npc_trainer de CMaNGOS donnent le sort
d'*apprentissage* ; tools/recettes/apprentissage.tsv (tiré de spell_template de vmangos) donne le sort
de fabrication qu'il apprend. WoW Forever a modifié certains maîtres : en jeu, la liste lue chez un
vrai maître remplace cette référence.
"""
import os
import collections
import pickle
import sys

PROFS = {171, 164, 333, 202, 165, 197, 186, 185, 129, 182, 393, 356}
CRAFT = {171, 164, 333, 202, 165, 197, 185, 129, 356}

# Faction des PNJ (FactionTemplate) : A = Alliance, H = Horde, sinon neutre (visible des deux).
ALLIANCE = {11, 12, 55, 57, 64, 79, 80, 84, 210, 534, 694, 875, 894, 1078, 1054, 1094, 1514, 1577, 1600}
HORDE = {29, 65, 68, 71, 83, 85, 104, 105, 106, 118, 125, 126, 412, 714, 1074, 1174, 1494, 1515, 1595, 1598}

# Recettes jamais obtenables (objets de test, retirés du jeu)
BAD_WORDS = ("deprecated", "test ", "(test", "[ph]", "old ", " old", "unused", "monster -", "qa ")

WORLD_DROP = 12   # au-delà de N créatures, c'est un butin aléatoire du monde


def lua_str(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def main(pkl, out):
    d = pickle.load(open(pkl, "rb"))
    ct = {c["Entry"]: c for c in d["creature_template"]}
    items = {i["entry"]: i for i in d["item_template"]}

    # Positions : première apparition de chaque créature (carte, x, y monde)
    spawns = collections.defaultdict(list)
    for c in d["creature"]:
        spawns[c["id"]].append((c["map"], c["position_x"], c["position_y"]))

    def where(e):
        s = spawns.get(e)
        if not s:
            return None
        # carte la plus fréquente, puis l'apparition la plus proche du centre du groupe
        m = collections.Counter(p[0] for p in s).most_common(1)[0][0]
        pts = [p for p in s if p[0] == m]
        cx = sorted(p[1] for p in pts)[len(pts) // 2]
        cy = sorted(p[2] for p in pts)[len(pts) // 2]
        best = min(pts, key=lambda p: (p[1] - cx) ** 2 + (p[2] - cy) ** 2)
        return (m, round(best[1]), round(best[2]))

    def faction(e):
        f = ct[e]["Faction"]
        return "A" if f in ALLIANCE else "H" if f in HORDE else ""

    used_npcs = set()

    # --- Recettes : objets de classe 9 ---
    recipes = {}
    for e, it in items.items():
        if it["class"] != 9 or it["RequiredSkill"] not in CRAFT:
            continue
        n = it["name"].lower()
        if any(w in n for w in BAD_WORDS):
            continue
        recipes[e] = {"k": it["RequiredSkill"], "s": it["RequiredSkillRank"] or 1, "q": it["Quality"],
                      "rf": it["RequiredReputationFaction"], "rr": it["RequiredReputationRank"], "p": it["BuyPrice"] or 0,
                      "V": [], "D": [], "Q": [], "O": [], "C": []}

    # Marchands (liste propre au PNJ et modèles de vente)
    vt = collections.defaultdict(list)
    for r in d["npc_vendor_template"]:
        vt[r["entry"]].append(r)
    vendor_rows = [(r["entry"], r) for r in d["npc_vendor"]]
    for e, c in ct.items():
        for r in vt.get(c["VendorTemplateId"], []):
            vendor_rows.append((e, r))
    for e, r in vendor_rows:
        if r["item"] in recipes and e in ct and spawns.get(e):
            lst = recipes[r["item"]]["V"]
            if not any(v[0] == e for v in lst):
                lst.append((e, 1 if (r["maxcount"] or 0) > 0 else 0))
                used_npcs.add(e)

    # Butin : tables de référence (récursives) puis créatures
    ref = collections.defaultdict(list)
    for r in d["reference_loot_template"]:
        ref[r["entry"]].append(r)

    def expand(rows, mult, depth=0):
        """Rend {objet: chance %} pour une liste de lignes de butin."""
        out = collections.defaultdict(float)
        groups = collections.defaultdict(list)
        for r in rows:
            groups[r["groupid"]].append(r)
        for g, lst in groups.items():
            explicit = sum(abs(r["ChanceOrQuestChance"]) for r in lst if r["ChanceOrQuestChance"])
            zero = [r for r in lst if not r["ChanceOrQuestChance"]]
            share = max(0.0, 100.0 - explicit) / len(zero) if (g and zero) else 100.0
            for r in lst:
                ch = abs(r["ChanceOrQuestChance"]) or share
                p = mult * ch / 100.0
                if r["mincountOrRef"] < 0 and depth < 4:
                    for it2, c2 in expand(ref.get(-r["mincountOrRef"], []), p, depth + 1).items():
                        out[it2] = max(out[it2], c2)
                elif r["item"] in recipes:
                    out[r["item"]] = max(out[r["item"]], p * 100.0)
        return out

    cl = collections.defaultdict(list)
    for r in d["creature_loot_template"]:
        cl[r["entry"]].append(r)
    drops = collections.defaultdict(dict)   # objet -> {créature: chance}
    for e, c in ct.items():
        lid = c["LootId"]
        if not lid or lid not in cl or not spawns.get(e):
            continue
        for it, ch in expand(cl[lid], 1.0).items():
            if ch >= 0.01:
                drops[it][e] = ch
    for it, mobs in drops.items():
        r = recipes[it]
        if len(mobs) > WORLD_DROP:
            lv = [ct[e]["MinLevel"] for e in mobs] + [ct[e]["MaxLevel"] for e in mobs]
            lv.sort()
            # niveaux typiques (on écarte les extrêmes)
            lo, hi = lv[len(lv) // 20], lv[-1 - len(lv) // 20]
            r["W"] = (lo, hi, len(mobs))
        else:
            for e, ch in sorted(mobs.items(), key=lambda x: -x[1])[:6]:
                r["D"].append((e, max(1, round(ch * 10))))   # chance en ‰
                used_npcs.add(e)

    # Quêtes : récompenses (fixes ou au choix), donneur de quête
    giver = {}
    for r in d["creature_questrelation"]:
        giver.setdefault(r["quest"], r["id"])
    quests = {}
    for q in d["quest_template"]:
        rew = [q["RewItemId%d" % i] for i in range(1, 5)] + [q["RewChoiceItemId%d" % i] for i in range(1, 7)]
        for it in rew:
            if it in recipes:
                g = giver.get(q["entry"])
                if g and g in ct and spawns.get(g):
                    used_npcs.add(g)
                else:
                    g = 0
                quests[q["entry"]] = (q["Title"], g, q["MinLevel"] or 0)
                if q["entry"] not in recipes[it]["Q"]:
                    recipes[it]["Q"].append(q["entry"])

    # Coffres et objets du monde
    gol = collections.defaultdict(list)
    for r in d["gameobject_loot_template"]:
        gol[r["entry"]].append(r)
    gos = {}
    for g in d["gameobject_template"]:
        if g["type"] == 3 and g["data1"] in gol:
            for it in expand(gol[g["data1"]], 1.0):
                if g["name"] not in recipes[it]["O"] and len(recipes[it]["O"]) < 3:
                    recipes[it]["O"].append(g["name"])

    # Contenants (palourdes, sacs de butin…)
    il = collections.defaultdict(list)
    for r in d["item_loot_template"]:
        il[r["entry"]].append(r)
    for e, rows in il.items():
        if e not in items:
            continue
        for it in expand(rows, 1.0):
            if len(recipes[it]["C"]) < 3:
                recipes[it]["C"].append(e)

    # On ne garde que les recettes qu'on peut obtenir
    recipes = {e: r for e, r in recipes.items()
               if r["V"] or r["D"] or r["Q"] or r["O"] or r["C"] or r.get("W")}

    # --- Maîtres de métier ---
    tt = collections.defaultdict(list)
    for r in d["npc_trainer_template"]:
        tt[r["entry"]].append(r)
    nt = collections.defaultdict(list)
    for r in d["npc_trainer"]:
        nt[r["entry"]].append(r)
    trainers = collections.defaultdict(list)
    for e, c in ct.items():
        if c["TrainerType"] != 2 or not spawns.get(e):
            continue
        rows = nt.get(e, []) + tt.get(c["TrainerTemplateId"], [])
        sk = collections.Counter(r["reqskill"] for r in rows if r["reqskill"] in PROFS)
        if not sk:
            continue
        k = sk.most_common(1)[0][0]
        top = max([r["reqskillvalue"] for r in rows if r["reqskill"] in (k, 0)] or [0])
        # rang enseigné : 1 Apprenti (75), 2 Compagnon (150), 3 Expert (225), 4 Artisan (300)
        rank = 1 if top < 50 else 2 if top < 125 else 3 if top < 200 else 4
        trainers[k].append((e, rank))
        used_npcs.add(e)

    # --- Liste de référence des maîtres : [métier][sort de fabrication] = (compétence, coût) ---
    tsv = os.path.join(os.path.dirname(os.path.abspath(__file__)), "apprentissage.tsv")
    learn = {}
    for line in open(tsv, encoding="utf-8"):
        if line.startswith("#") or not line.strip():
            continue
        a, b = line.split("\t")[:2]
        learn[int(a)] = int(b)
    teach = collections.defaultdict(dict)
    for r in d["npc_trainer"] + d["npc_trainer_template"]:
        k = r["reqskill"]
        craft = learn.get(r["spell"])
        if k not in PROFS or not craft:
            continue
        cur = teach[k].get(craft)
        val = (r["reqskillvalue"], r["spellcost"])
        if not cur or val < cur:
            teach[k][craft] = val

    # --- Écriture ---
    w = []
    w.append("-- Le Comptoir de Guilde : données du Comptoir des recettes (fichier généré, ne pas modifier)")
    w.append("-- Source : base du monde classique CMaNGOS (github.com/cmangos/classic-db, GPLv3),")
    w.append("-- par tools/recettes/build_recipe_db.py. Noms en anglais : le jeu les traduit quand il le peut.")
    w.append("local _, ns = ...")
    w.append("local D = {}")
    w.append("ns.RecipeDB = D")
    w.append("")
    w.append("-- PNJ : [id] = { nom, faction (A, H ou vide), carte, x, y, niveau min, niveau max }")
    w.append("D.npc = {")
    for e in sorted(used_npcs):
        c = ct[e]
        m, x, y = where(e)
        w.append("[%d]={%s,%s,%d,%d,%d,%d,%d}," % (e, lua_str(c["Name"]), lua_str(faction(e)), m, x, y,
                                                   c["MinLevel"], c["MaxLevel"]))
    w.append("}")
    w.append("")
    w.append("-- Quêtes : [id] = { titre anglais, PNJ donneur (0 : inconnu), niveau minimum }")
    w.append("D.quest = {")
    for q in sorted(quests):
        t, g, lv = quests[q]
        w.append("[%d]={%s,%d,%d}," % (q, lua_str(t), g, lv))
    w.append("}")
    w.append("")
    w.append("-- Recettes : [objet] = { métier, compétence, réputation, rang requis, prix chez le marchand (pc), sources }")
    w.append("--   v = marchands { pnj, stock limité (1) }, d = butin { pnj, chance ‰ }, w = butin du monde { niv. min, niv. max, nb créatures }")
    w.append("--   q = quêtes, o = coffres (nom anglais), c = contenants (objet)")
    w.append("D.recipe = {")
    for e in sorted(recipes):
        r = recipes[e]
        parts = ["%d,%d,%d,%d,%d" % (r["k"], r["s"], r["rf"] or 0, r["rr"] or 0, r["p"] if r["V"] else 0)]
        if r["V"]:
            parts.append("v={%s}" % ",".join("%d,%d" % v for v in r["V"]))
        if r["D"]:
            parts.append("d={%s}" % ",".join("%d,%d" % v for v in r["D"]))
        if r.get("W"):
            parts.append("w={%d,%d,%d}" % r["W"])
        if r["Q"]:
            parts.append("q={%s}" % ",".join(str(q) for q in r["Q"]))
        if r["O"]:
            parts.append("o={%s}" % ",".join(lua_str(o) for o in r["O"]))
        if r["C"]:
            parts.append("c={%s}" % ",".join(str(c) for c in r["C"]))
        w.append("[%d]={%s}," % (e, ",".join(parts)))
    w.append("}")
    w.append("")
    w.append("-- Maîtres : [métier] = { pnj, rang (1 Apprenti, 2 Compagnon, 3 Expert, 4 Artisan), … }")
    w.append("D.trainer = {")
    for k in sorted(trainers):
        lst = sorted(trainers[k])
        w.append("[%d]={%s}," % (k, ",".join("%d,%d" % t for t in lst)))
    w.append("}")
    w.append("")
    w.append("-- Liste de référence des maîtres (classique) : [métier] = { sort de fabrication, compétence, coût (pc), … }")
    w.append("D.teach = {")
    for k in sorted(teach):
        lst = sorted(teach[k].items(), key=lambda x: (x[1][0], x[0]))
        w.append("[%d]={%s}," % (k, ",".join("%d,%d,%d" % (sid, v[0], v[1]) for sid, v in lst)))
    w.append("}")
    open(out, "w", encoding="utf-8", newline="\n").write("\n".join(w) + "\n")
    print("recettes", len(recipes), "pnj", len(used_npcs), "quêtes", len(quests),
          "maîtres", sum(len(v) for v in trainers.values()),
          "enseignées", sum(len(v) for v in teach.values()))
    byk = collections.Counter(r["k"] for r in recipes.values())
    print(dict(byk))


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
