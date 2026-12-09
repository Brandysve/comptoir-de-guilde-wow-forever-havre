# Le Comptoir de Guilde

Addon World of Warcraft pour **WoW Forever**, créé pour la guilde **Le Havre des Cimes**.

Il répond à deux questions : *qui, dans la guilde, sait fabriquer cet objet ?* et *comment lui passer commande sans
tout faire à la main ?* L'addon prépare le courrier de commande (destinataire, composants, argent, message) ; le joueur
vérifie et envoie. L'artisan suit ses commandes dans une liste claire et prépare la livraison en un clic.

## Fonctionnalités

- **Catalogue** : recherche d'objets insensible aux accents, filtres par métier, vue par objet ou par artisan,
  composants avec la quantité déjà en sacs, artisans en ligne en premier.
- **Commandes** : quantité, composants à joindre, argent, note ; brouillon si l'on n'est pas à une boîte aux lettres.
- **Boîte aux lettres** : panneau qui remplit le courrier, scinde les piles pour la quantité exacte et répartit sur
  plusieurs courriers au-delà de 12 pièces jointes.
- **Suivi** : Envoyée → Acceptée → Livrée → Terminée, côté client et côté artisan.
- **Synchronisation entre membres** par messages d'addon : chacun garde une copie de la guilde et la repartage,
  ce qui rend visibles les recettes des membres hors ligne.
- **Discret** : le bouton de la minicarte pulse en cas de nouveauté ; les informations techniques vont dans un
  journal (`/comptoir journal`), pas dans le chat.

## Installation

Copier le dossier [`ComptoirDeGuilde`](ComptoirDeGuilde) dans `Interface\AddOns` du client Forever, puis activer l'addon.
Le détail (commandes, reprise des données de l'ancienne version) est dans
[`ComptoirDeGuilde/LISEZMOI.md`](ComptoirDeGuilde/LISEZMOI.md).

## Spécificités de WoW Forever

- Client Retail de Midnight (interface 16001) avec un contenu vanilla : pas de commandes d'artisanat natives ni
  d'onglet Métiers dans la fenêtre de guilde.
- Les personnages s'appellent **« Prénom Nom »** ; `UnitName` ne renvoie que le prénom. Le nom complet, nécessaire
  pour le courrier, est retrouvé dans la liste de guilde grâce au GUID du joueur.
- Le nom du royaume n'est pas lisible par l'API : les noms sont comparés sans royaume.

## Tests hors du jeu

Une simulation fait tourner plusieurs clients virtuels qui s'échangent des messages d'addon (scan, synchronisation,
recherche, commandes de bout en bout, membre hors ligne, journal, nouveautés) et charge toute l'interface sur un faux
moteur de frames :

```
lua5.1 tests/sim.lua ComptoirDeGuilde
```

## Documentation

Le cahier des charges complet (principes UX, parcours, statuts, synchronisation, règles du courrier) est tenu dans un
Google Doc partagé au sein de la guilde.

## Historique

Voir [`CHANGELOG.md`](CHANGELOG.md).
