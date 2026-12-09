# Le Comptoir de Guilde 0.1.10

Addon WoW Forever : qui fabrique quoi dans la guilde, et commandes aux artisans par courrier.
(Anciennement « Atelier de Guilde ».)

## Installation

1. Copier le dossier `ComptoirDeGuilde` dans le dossier `Interface\AddOns` du client Forever.
2. Supprimer l'ancien dossier `AtelierDeGuilde` s'il existe (les deux ne doivent pas être actifs en même temps).
3. Activer l'addon dans le menu AddOns. Si le jeu le dit « périmé », cocher « Charger les addons périmés ».
4. Chaque membre qui veut consulter ou commander doit l'installer.

### Reprendre les données de l'Atelier de Guilde (facultatif)

Le jeu range les données d'un addon dans un fichier qui porte le nom de son dossier. Pour garder vos brouillons
et ne pas attendre la resynchronisation, **jeu fermé** :

`WTF\Account\<VOTRE COMPTE>\SavedVariables\AtelierDeGuilde.lua` → copier en `ComptoirDeGuilde.lua` dans le même dossier.

Sans cette copie, rien n'est perdu côté guilde : les recettes reviennent par la synchronisation et en rouvrant ses métiers.

## Utilisation

- `/comptoir` (ou `/atelier`) ou le bouton de la minicarte : ouvre la fenêtre.
- Le bouton de la minicarte **pulse** tant qu'une commande n'a pas été consultée (nouvelle commande reçue, ou commande
  acceptée, refusée, livrée). Un clic mène directement à la nouveauté ; clic droit : commandes à fabriquer.
- Artisan : ouvrir une fois la fenêtre de chaque métier. Les recettes sont publiées automatiquement.
- Client : Catalogue, chercher l'objet, « Commander » à côté de l'artisan, puis « Préparer le courrier » à une boîte aux lettres.

## Commandes

| Commande | Effet |
|---|---|
| `/comptoir` | ouvre ou ferme la fenêtre |
| `/comptoir journal` | journal des erreurs et informations techniques (texte copiable) |
| `/comptoir verbeux` | affiche aussi les erreurs dans votre chat (pour les tests) ; retaper pour couper |
| `/comptoir debug` | écrit un diagnostic dans le journal et l'ouvre |
| `/comptoir sync` | relance une synchronisation avec la guilde |
| `/comptoir reset` | efface les données de guilde locales (demande confirmation) |

Les notifications de commande dans le chat peuvent être coupées dans l'onglet **Mes métiers**.
Le journal est enregistré avec les données de l'addon (300 dernières lignes) : après un `/reload`, il est aussi lisible dans
`WTF\Account\<VOTRE COMPTE>\SavedVariables\ComptoirDeGuilde.lua`.

## Structure

| Fichier | Rôle |
|---|---|
| Core.lua | espace de noms, données, journal, événements, commandes slash |
| Serialize.lua | sérialisation compacte, découpage en messages de 255 octets |
| Comm.lua | file d'envoi limitée, réception, synchronisation entre membres |
| Data.lua | membres (noms « Prénom Nom »), recettes, objets, recherche, répartition des piles |
| Scanner.lua | lecture des métiers et publication du profil |
| Orders.lua | brouillons, statuts, nouveautés, notifications |
| Mail.lua | préparation des courriers de commande et de livraison |
| UI/*.lua | fenêtre, Catalogue, commande, onglets, boîte aux lettres, journal, minicarte |
| Media/LogoGuilde.tga | emblème du Havre des Cimes affiché en filigrane |
| Media/MinimapIcon.tga | emblème sur fond bleu royal, icône du bouton de la minicarte |
