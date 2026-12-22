# Historique des versions

## 0.3.0
- **Le comptoir des recettes** : pour chacun de vos métiers, les recettes qu'il vous reste à apprendre et comment les obtenir.
  Il s'ouvre depuis la fenêtre des métiers du jeu (touche K), par une nouvelle icône à la suite des onglets de métier
  (même icône que le bouton de la minicarte). Aussi : `/comptoir recettes`, Maj+clic sur le bouton de la minicarte,
  ou le bouton « Le comptoir des recettes » de l'onglet Mes métiers.
- Trois onglets : **Auprès du maître**, **Recettes** (marchands, butin sur tel monstre, butin aléatoire, quêtes, coffres,
  réputation, prix) et **Trouver un maître** (où trouver un maître de votre faction et jusqu'à quel rang il enseigne).
- Recettes rangées en **Disponible maintenant**, **Bientôt disponible** (5 points de compétence au plus) et
  **Pas encore disponible** ; case **Masquer les acquis**, barre de recherche (recette, PNJ, zone), menu des métiers à droite.
- Fiche à droite de la liste : comment obtenir la recette, PNJ avec zone et coordonnées ; un clic place un repère sur la carte.
- Recettes des maîtres affichées dès l'installation, sans passer voir un maître : liste propre à WoW Forever (nouvelles
  recettes comprises, compétence requise relevée sur Forever ; « à confirmer » quand elle est reprise du classique, coût
  approximatif). Quand un membre parle à un maître de métier, la liste lue chez lui (compétence, coût exact) prend le relais
  et est partagée avec la guilde.
- Onglet Recettes : objets de recette propres à WoW Forever, avec les marchands et prix relevés sur Forever.
- Chaque recette a sa vraie icône (celle de l'objet fabriqué).
- Mes métiers : case « Comptoir des recettes » pour retirer l'onglet de la fenêtre des métiers (et le Maj+clic de la minicarte).
- Dans la fenêtre des métiers, le comptoir affiche son propre titre et son icône à la place de ceux du dernier métier ouvert,
  puis les remet en sortant. En-tête allégé : pas de logo ni d'image de fond.
- Base des recettes à trouver et des maîtres générée depuis la base libre CMaNGOS (monde classique, GPLv3),
  avec la correspondance des sorts des maîtres tirée de vmangos (GPL), et données de WoW Forever tirées de
  LibProfessionDB / ProfessionDB de Pimptasty (GPLv3) ; outils dans `tools/recettes/`.
- `/comptoir diag` indique aussi ce que le jeu fournit au comptoir des recettes.
- Le zip de l'addon contient maintenant le fichier LICENSE (GPLv3).

## 0.2.2
- Les Poisons ne sont plus partagés avec la guilde : ils n'apparaissent plus dans le catalogue, la vue Artisans
  ni l'onglet Mes métiers. Le crochetage reste partagé comme avant.
- Les Poisons déjà enregistrés sont effacés au chargement ; un voleur qui passe en 0.2.2 republie son profil sans eux.
- Les profils envoyés par des membres encore en 0.2.1 sont acceptés, mais leurs Poisons sont ignorés.

## 0.2.1
- Correction : erreur à la connexion « Cannot set tex coords when texture has mask » (icône de la minicarte, apparue en 0.2.0
  avec l'option Emblème de la guilde). Le masque rond est retiré le temps de changer l'icône, puis remis.

## 0.2.0
- Vue Artisans : cliquer sur un artisan ouvre sa page, construite comme la vue Objets avec un filtre de métier :
  menu des catégories, catégories repliables, fiche de la recette à droite (l'artisan en tête des artisans) et bouton Commander.
  Ses métiers s'affichent en pastilles en haut ; un bouton « Artisans » ramène à la liste, filtre et recherche compris.
- Vue Artisans : la recherche porte aussi sur les recettes. Avec un métier choisi (Enchantement par ex.), « cape » ne garde
  que les artisans qui ont une recette correspondante, avec leur nombre (« 4 recettes ») ; leur page s'ouvre déjà filtrée.
- Crochetage : la vraie compétence est lue dans l'onglet Compétences de WoW Forever (C_SkillInfo) et republiée quand elle progresse.
  Plus aucune estimation d'après le niveau : sans chiffre fourni par le jeu, la fiche indique « Sait crocheter ».
  Les anciens 300 / 300 estimés ne sont plus affichés comme un chiffre.
- Nouvelle commande `/comptoir diag` : fonctions du jeu disponibles et compétences lues, écrites dans le journal (copiable).
- Mes métiers : case « Emblème de la guilde » pour masquer le filigrane et l'emblème de la minicarte (guildes ayant un emblème).

## 0.1.17
- Correction : la fiche affichée à droite du catalogue reste figée quand elle ne fait plus partie des résultats
  (ex. Crochetage restait affiché après avoir changé de filtre de métier). Même correction pour la vue Artisans.
- Correction : survoler une ligne de texte (conseil, « Aucun composant ») dans une fiche ou le composeur ne provoque
  plus d'erreur d'infobulle.

## 0.1.16
- Catalogue, vue Artisans : nombre d'artisans et de membres en ligne, discret, en bas de la liste
  (« 3 artisans sur 12 » quand une recherche ou un filtre de métier est actif).
- Lien vers la page CurseForge dans le README et dans la fiche de l'addon.

## 0.1.15 (bêta)
- Correction : certains noms de recettes (enchantements surtout) s'affichaient en anglais quand ils avaient été reçus
  d'un membre jouant en anglais. Les noms de recettes, de métiers et de catégories viennent désormais de votre propre
  jeu, dans votre langue ; le nom reçu d'un autre membre ne sert qu'en dernier recours.

## 0.1.14 (bêta)
- Herboristerie complète : toutes les herbes récoltables par un herboriste, quelle qu'en soit la source.
  Ajout des récoltes secondaires de Forever (Frilled Lichen dès 15, Rosecap dès 150, Stranglevine dès 230),
  de la Vignesang de Zul'Gurub (300) et des quatre graines d'herbes de Forever (nouveau groupe « Graines »).

## 0.1.13 (bêta)
- Herboristerie : ajout des herbes bonus (Chardon-agile, Sauvageonne) et des nouveautés de WoW Forever au Mont Hyjal
  (Hantefeuille, Sauge démoniaque, Lotus mortifère), commandables aux herboristes de compétence 300.
- Les herbes s'affichent dans l'ordre de la compétence requise, comme la liste de référence.

## 0.1.12 (bêta)
- **Commandes aux récolteurs** : Herboristerie, Minage et Dépeçage apparaissent dans le Catalogue avec les ressources
  que chaque récolteur peut fournir selon sa compétence (Herbes, Minerais, Pierres, Cuirs, Peaux). On choisit la
  ressource, le récolteur, la quantité (20 par défaut) et un paiement éventuel ; le récolteur livre par courrier, avec
  le même suivi que les commandes de métier.
- Les récolteurs sont publiés automatiquement à la connexion, sans fenêtre de métier à ouvrir.
- Mes métiers : nombre de ressources récoltables à votre niveau.

## 0.1.11 (bêta)
- **Catégories des métiers** dans le Catalogue, comme dans la fenêtre du jeu (Campement, Composants, Pierres d'âme,
  Casques en mailles…). En filtrant un métier, les recettes sont rangées par catégorie, dans l'ordre du jeu, avec des
  titres repliables ; un menu « Catégorie » permet de n'en afficher qu'une. La recherche fonctionne à l'intérieur.
- Vue Artisans : les recettes d'un membre sont aussi rangées par catégorie.
- Les catégories apparaissent quand l'artisan a la 0.1.11 et rouvre ses métiers ; avant cela, ses recettes restent
  affichées comme avant.

## 0.1.10 (bêta)
- **Utilisable par toutes les guildes de WoW Forever** et prêt pour CurseForge.
- **Version anglaise** : l'interface suit la langue du client (français ou anglais). Un joueur anglais et un joueur
  français peuvent se commander entre eux ; la détection des courriers ne dépend plus de la langue.
- **Apparence neutre par défaut** (icône de caisse de marchandises, pas de filigrane). L'emblème du Havre des Cimes
  reste affiché aux membres de cette guilde.
- Option pour masquer le bouton de la minicarte (`/comptoir minicarte` ou onglet Mes métiers) ; infobulle dans le menu
  des addons de la minicarte.
- Crochetage : les voleurs de la guilde apparaissent sous « Ouvrir un coffre (crochetage) » dans le Catalogue, avec leur
  compétence (lue dans l'onglet Compétences, sinon estimée d'après le niveau) et un bouton « Chuchoter ».
- Poisons (voleurs) : icône ajoutée, et les Poisons ne sont plus retirés du profil à chaque connexion.
- Correction : icône en point d'interrogation pour la Pêche, l'Herboristerie et le Dépeçage ; les icônes de métier
  viennent désormais du jeu lui-même.
- Diagnostic : numéro d'interface du client et langue dans `/comptoir debug`.
- Paquet CurseForge (`tools/package.ps1`, `tools/package.sh`) et guide de publication (`PUBLIER.md`).

## 0.1.9
- Bouton de la minicarte : emblème de la guilde (montagnes blanches sur bleu royal) à la place de l'icône de forge.
- Même icône dans la liste des addons du jeu.

## 0.1.8
- Nouveau nom : **Le Comptoir de Guilde** (`/comptoir`, `/atelier` conservé). Courriers en « [Comptoir] », les anciens « [Atelier] » restent reconnus.
- Journal technique (`/comptoir journal`, texte copiable), mode `/comptoir verbeux`, notifications de commande désactivables.
- Le bouton de la minicarte pulse tant qu'une commande n'a pas été consultée ; pastille « Nouveau » et point jaune sur les onglets.
- Emblème de la guilde en filigrane dans les panneaux de droite ; numéro de version sous la fenêtre.

## 0.1.7
- Correction : le clic sur une ligne plantait (variable utilisée avant sa déclaration).

## 0.1.6
- Mise à jour des lignes visibles sans dépendre de `ScrollBox:ForEachFrame` ; erreurs de clic affichées.

## 0.1.5
- Plus de reconstruction des listes à chaque chargement d'objet ou mise à jour de la liste de guilde (clics perdus).

## 0.1.4
- Noms complets « Prénom Nom » retrouvés dans la liste de guilde ; courrier adressé au nom complet.
- Correction du filtre de métier qui ne se retirait pas ; objet du courrier affiché depuis le début.

## 0.1.3
- Le filtre « membre de la guilde » ne masque plus tout quand les noms ne sont pas comparables ; diagnostic détaillé.

## 0.1.2
- Noms comparés sans royaume (royaume illisible sur Forever).

## 0.1.1
- Erreurs signalées et commande `/atelier debug`.

## 0.1.0
- Première version (MVP) : catalogue, commandes par courrier, suivi, synchronisation entre membres.
