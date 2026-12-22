# Le Comptoir de Guilde

*English below · Français plus bas*

## English

Guild professions for **WoW Forever**: see who in your guild can craft what, and order from a crafter by mail in a few clicks.

**Download:** https://www.curseforge.com/wow/addons/le-comptoir-de-guilde (the CurseForge app installs and updates it for you).

**Manual install:** copy the `ComptoirDeGuilde` folder into `Interface\AddOns` of your WoW Forever client, then enable it in the AddOns menu.
Everyone in the guild who wants to browse or order needs the addon.

**Getting started**
- Crafters: open each of your profession windows once. Your recipes are published to the guild automatically.
- Customers: open the Catalog, search for an item, click **Order** next to a crafter, then **Prepare mail** at a mailbox.
- The minimap button pulses when an order needs your attention. Left-click takes you straight to it.
- **The recipe counter**: in the game's professions window (K), the new icon after your professions lists the recipes
  you still have to learn and how to get them (trainer, vendors, drops, quests), with a map waypoint in one click.
  Trainer lists are read in game: talk once to a trainer and the whole guild gets their list.

**Commands**

| Command | Effect |
|---|---|
| `/comptoir` | open or close the window |
| `/comptoir recipes` | open or close the recipe counter |
| `/comptoir journal` | log of errors and technical information (copyable) |
| `/comptoir verbose` | also show errors in your chat (for testing); type again to turn off |
| `/comptoir minimap` | show or hide the minimap button |
| `/comptoir debug` | write a diagnostic to the log and open it |
| `/comptoir diag` | write the game client's available functions and skills to the log |
| `/comptoir sync` | restart the sync with the guild |
| `/comptoir reset` | erase the local guild data (asks for confirmation) |

Order notifications in the chat and the minimap button can be turned off in the **My professions** tab.
To report a problem: `/comptoir journal`, **Select all**, Ctrl+C, and send the text with a short description.

## Français

Métiers de guilde pour **WoW Forever** : voyez qui, dans votre guilde, sait fabriquer quoi, et passez commande à un artisan par courrier en quelques clics.

**Téléchargement :** https://www.curseforge.com/wow/addons/le-comptoir-de-guilde (l'application CurseForge l'installe et le met à jour pour vous).

**Installation manuelle :** copiez le dossier `ComptoirDeGuilde` dans `Interface\AddOns` de votre client WoW Forever, puis activez-le dans le menu AddOns.
Chaque membre qui veut consulter ou commander doit installer l'addon.

**Premiers pas**
- Artisans : ouvrez une fois la fenêtre de chacun de vos métiers. Vos recettes sont publiées automatiquement pour la guilde.
- Clients : ouvrez le Catalogue, cherchez un objet, cliquez sur **Commander** à côté d'un artisan, puis sur **Préparer le courrier** à une boîte aux lettres.
- Le bouton de la minicarte pulse quand une commande vous attend. Un clic gauche y mène directement.
- **Le comptoir des recettes** : dans la fenêtre des métiers du jeu (K), la nouvelle icône à la suite de vos métiers liste
  les recettes qu'il vous reste à apprendre et comment les obtenir (maître, marchands, butin, quêtes), avec un repère sur la carte en un clic.
  Les recettes des maîtres s'affichent dès l'installation (liste de WoW Forever, données de LibProfessionDB, GPLv3) ;
  quand un membre parle à un maître, la liste lue chez lui prend le relais pour toute la guilde.

**Commandes**

| Commande | Effet |
|---|---|
| `/comptoir` | ouvre ou ferme la fenêtre |
| `/comptoir recettes` | ouvre ou ferme le comptoir des recettes |
| `/comptoir journal` | journal des erreurs et informations techniques (texte copiable) |
| `/comptoir verbeux` | affiche aussi les erreurs dans votre chat (pour les tests) ; retaper pour couper |
| `/comptoir minicarte` | affiche ou masque le bouton de la minicarte |
| `/comptoir debug` | écrit un diagnostic dans le journal et l'ouvre |
| `/comptoir diag` | écrit dans le journal les fonctions du jeu disponibles et les compétences lues |
| `/comptoir sync` | relance la synchronisation avec la guilde |
| `/comptoir reset` | efface les données de guilde locales (demande confirmation) |

Les notifications de commande dans le chat et le bouton de la minicarte se désactivent dans l'onglet **Mes métiers**.
Pour signaler un problème : `/comptoir journal`, **Tout sélectionner**, Ctrl+C, puis envoyez le texte avec une courte description.
