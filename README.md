# Le Comptoir de Guilde

*Addon World of Warcraft pour **WoW Forever** · English summary below*

Créé par la guilde **Le Havre des Cimes**, utilisable par n'importe quelle guilde de WoW Forever, en français ou en anglais.

Il répond à deux questions : *qui, dans la guilde, sait fabriquer cet objet ?* et *comment lui passer commande sans
tout faire à la main ?* L'addon prépare le courrier de commande (destinataire, composants, argent, message) ; le joueur
vérifie et envoie. L'artisan suit ses commandes dans une liste claire et prépare la livraison en un clic.

## Fonctionnalités

- **Catalogue** : recherche d'objets insensible aux accents, filtres par métier, catégories du jeu, vue par objet ou
  par artisan (page de chaque artisan par catégorie, recherche de recettes parmi les artisans), composants avec la
  quantité déjà en sacs, artisans en ligne en premier.
- **Commandes** : quantité, composants à joindre, argent, note ; brouillon si l'on n'est pas à une boîte aux lettres.
- **Boîte aux lettres** : panneau qui remplit le courrier, scinde les piles pour la quantité exacte et répartit sur
  plusieurs courriers au-delà de 12 pièces jointes.
- **Suivi** : Envoyée → Acceptée → Livrée → Terminée, côté client et côté artisan.
- **Récolte** : commandes d'herbes, de minerais, de pierres, de cuirs et de peaux aux récolteurs, selon leur compétence.
- **Voleurs** : qui peut crocheter les coffres (avec sa compétence).
- **Le comptoir des recettes** : dans la fenêtre des métiers du jeu (touche K), une icône de plus à la suite des métiers.
  Pour chacun de vos métiers, les recettes qu'il vous reste à apprendre et comment les obtenir, en trois onglets
  (Auprès du maître, Recettes, Trouver un maître), rangées en disponible maintenant / bientôt (5 points) / pas encore,
  avec recherche, « Masquer les acquis » et repère sur la carte en un clic.
- **Synchronisation entre membres** par messages d'addon : chacun garde une copie de la guilde et la repartage,
  ce qui rend visibles les recettes des membres hors ligne.
- **Discret** : le bouton de la minicarte pulse en cas de nouveauté ; les informations techniques vont dans un
  journal (`/comptoir journal`), pas dans le chat. Bouton et notifications désactivables.
- **Bilingue** : français et anglais (selon la langue du client) ; les deux peuvent se commander entre eux.

## Installation

**Le plus simple : [Le Comptoir de Guilde sur CurseForge](https://www.curseforge.com/wow/addons/le-comptoir-de-guilde)**, que l'application CurseForge installe et met à jour
toute seule.

À la main : copier le dossier [`ComptoirDeGuilde`](ComptoirDeGuilde) dans `Interface\AddOns` du client Forever, puis activer l'addon.
Mode d'emploi et commandes : [`ComptoirDeGuilde/README.md`](ComptoirDeGuilde/README.md).

## Spécificités de WoW Forever

- Client moderne (interface 16001) avec un contenu vanilla : pas de commandes d'artisanat natives ni
  d'onglet Métiers dans la fenêtre de guilde.
- Les personnages s'appellent **« Prénom Nom »** ; `UnitName` ne renvoie que le prénom. Le nom complet, nécessaire
  pour le courrier, est retrouvé dans la liste de guilde grâce au GUID du joueur.
- Le nom du royaume n'est pas lisible par l'API : les noms sont comparés sans royaume.
- L'onglet Compétences (armes, langues, crochetage…) est exposé par `C_SkillInfo` (`GetSkillLineInfoByID`,
  `GetSkillLineInfo`, `GetNumSkillLines`) ; l'ancien `GetSkillLineInfo` global n'existe plus.

## Apparence propre à une guilde

L'apparence est neutre par défaut. Les membres du Havre des Cimes voient l'emblème de leur guilde en filigrane et sur
le bouton de la minicarte (table `BRANDS` dans [`Core.lua`](ComptoirDeGuilde/Core.lua)), et peuvent le masquer
dans Mes métiers (case « Emblème de la guilde »).

## Développement

- Traductions : le français est la langue de référence ; [`Locales/enUS.lua`](ComptoirDeGuilde/Locales/enUS.lua)
  associe chaque texte français à sa traduction anglaise.
- Tests hors du jeu : une simulation fait tourner plusieurs clients virtuels (dont un client anglais) qui s'échangent
  des messages d'addon, et charge toute l'interface sur un faux moteur de frames :
  ```
  lua5.1 tests/sim.lua ComptoirDeGuilde
  ```
- Données du comptoir des recettes : [`RecipeData.lua`](ComptoirDeGuilde/RecipeData.lua) est généré depuis la base
  libre [CMaNGOS classic-db](https://github.com/cmangos/classic-db) (GPLv3) par les scripts de
  [`tools/recettes/`](tools/recettes) (`parse_sql.py`, puis `build_recipe_db.py`). La liste de référence des maîtres
  (`D.teach`) vient des maîtres classiques (sort appris : `tools/recettes/apprentissage.tsv`, tiré de vmangos) ; Forever en a
  changé certains, la liste lue en jeu chez un vrai maître la remplace et est partagée entre membres.
  `ComptoirDeGuilde/ForeverData.lua` (recettes des maîtres et objets de recette propres à Forever, marchands relevés sur
  Forever) est généré par `tools/recettes/build_forever_data.py` depuis LibProfessionDB / ProfessionDB de Pimptasty (GPLv3),
  dossier `Data/Forever`.
- Paquet pour CurseForge : `tools/package.ps1` (Windows) ou `tools/package.sh`. Guide : [`PUBLIER.md`](PUBLIER.md).

## Documentation

Le cahier des charges complet (principes UX, parcours, statuts, synchronisation, règles du courrier) est tenu dans un
Google Doc.

## English summary

Guild professions addon for **WoW Forever**, made by the guild *Le Havre des Cimes* and usable by any guild, in English
or French. Browse who can craft what in your guild, order from a crafter by mail (the addon fills in recipient,
materials, money and message), and track orders from both sides. Rogues show their lockpicking skill. The recipe counter, in the game's professions window (K), lists the recipes
you still have to learn in your professions and how to get them.
Data syncs between members through addon messages, so offline members' recipes stay visible.

## Historique

Voir [`CHANGELOG.md`](CHANGELOG.md).
