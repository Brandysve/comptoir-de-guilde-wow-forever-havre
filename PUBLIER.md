# Publier sur CurseForge

Guide pas à pas pour mettre Le Comptoir de Guilde en ligne sur CurseForge, avec les textes de la page du projet.

## 1. Préparer le fichier

1. Mettre à jour `## Version:` dans `ComptoirDeGuilde/ComptoirDeGuilde.toc` et le `CHANGELOG.md`.
2. Vérifier en jeu le numéro d'interface du client Forever : `/comptoir debug`, puis lire la ligne
   « client : … · interface … » dans le journal. Il doit correspondre à `## Interface:` du fichier `.toc` (16001 aujourd'hui).
   S'il change avec une mise à jour de Forever, adapter la ligne avant de publier.
3. Créer le paquet, depuis la racine du dépôt :
   - Windows : `powershell -ExecutionPolicy Bypass -File tools\package.ps1`
   - Linux / macOS : `sh tools/package.sh`

   Le fichier `dist\ComptoirDeGuilde-<version>.zip` ne contient que le dossier de l'addon.

## 2. Créer le projet (une seule fois)

1. Se connecter sur <https://authors.curseforge.com/#/projects/create/choose-game> et choisir **World of Warcraft**.
2. Remplir la page avec les textes de la section 4 : nom, résumé, description, catégories.
3. Choisir une **licence** (voir plus bas) et une image de projet (avatar).
4. Valider. Le projet passe en modération : CurseForge contrôle les projets et les fichiers entre 8 h et 15 h
   (heure de Bruxelles), 7 jours sur 7, dans l'ordre d'arrivée.

## 3. Envoyer un fichier (à chaque version)

Dans le projet, onglet **Files**, **Upload File** :

| Champ | Valeur |
|---|---|
| File | `ComptoirDeGuilde-<version>.zip` |
| Display name | `Le Comptoir de Guilde <version>` |
| Release type | **Beta** jusqu'à la 1.0.0, puis **Release** |
| Game version | la version **WoW Forever** proposée dans la liste (au moins une version est obligatoire) |
| Changelog | la section de la version, copiée depuis `CHANGELOG.md` |

## 4. Textes de la page du projet

**Nom :** Le Comptoir de Guilde

**Résumé (summary) :**
> Guild professions for WoW Forever: see who can craft what, order from crafters by mail and track your orders. English & French.

**Catégories suggérées :** Professions (principale), Mail, Guild.

**Description :**

```markdown
## Who in your guild can craft this?

**Le Comptoir de Guilde** turns your guild into a crafting counter on **WoW Forever**.

- **Catalog**: search any item your guild can craft, filter by profession, see the materials (and how many you already have) and the crafters who know the recipe, online ones first.
- **Order by mail**: pick a crafter, choose the quantity, the materials and money to attach, add a note. At a mailbox, the addon fills in the mail for you; you just check and send.
- **Track your orders**: Sent, Accepted, Delivered, Completed. Crafters accept or decline, then prepare the delivery in one click.
- **Rogues**: see who can pick your lockboxes (with their lockpicking skill) and whisper them in one click. Poisons can be ordered like any recipe.
- **Works while people are offline**: recipes and orders are shared between members who have the addon, so you can see an offline member's recipes, and crafters get the orders placed while they were away.
- **Quiet**: the minimap button pulses when an order needs you; technical messages go to a log (`/comptoir journal`), never to the guild's chat.
- **English and French**: follows your game language, and both can order from each other.

Everyone in the guild who wants to browse or order needs the addon. Crafters just open each profession window once to publish their recipes.

**Beta:** the addon is being tested. Please report problems with `/comptoir journal` → *Select all* → Ctrl+C.

---

## Qui, dans votre guilde, sait fabriquer cet objet ?

**Le Comptoir de Guilde** transforme votre guilde en comptoir d'artisans sur **WoW Forever** : catalogue des recettes des membres, commandes aux artisans par courrier (l'addon remplit le courrier pour vous), suivi des commandes des deux côtés, voleurs capables de crocheter vos coffres, et synchronisation qui fonctionne même quand les membres sont hors ligne. En français et en anglais.

*Créé par la guilde Le Havre des Cimes.*
```

## 5. Licence

CurseForge demande une licence. C'est un choix de l'auteur ; les plus courantes pour les addons :

- **All Rights Reserved** : le code reste lisible mais personne n'a le droit de le réutiliser sans accord.
- **MIT** : tout le monde peut réutiliser et modifier le code, en gardant la mention de l'auteur.
- **GNU GPL v3** : réutilisation libre, mais les versions modifiées doivent rester libres.

Ajouter ensuite le fichier `LICENSE` correspondant à la racine du dépôt.
