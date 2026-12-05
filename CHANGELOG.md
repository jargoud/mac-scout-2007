# Journal des modifications

Format inspiré de [Keep a Changelog](https://keepachangelog.com/fr/1.1.0/). Numérotation [SemVer](https://semver.org/lang/fr/).

## [1.3.1] - 2026-12-05

### Modifié

- Menu Shortlist : « Importer une shortlist FM… » remplace ma shortlist (ex-« Ouvrir »), « Ajouter une shortlist FM à ma shortlist… » la complète (ex-« Importer »), « Exporter ma shortlist FM… » l'écrit en `.slf` (ex-« Enregistrer ma shortlist… ») et « Exporter la liste affichée en shortlist FM… » (ex-« Enregistrer »).
- Menu Fichier : « Exporter la liste… » devient « Exporter la liste affichée en tableau (CSV, TXT, HTML)… » (⌘E).
- Barre d'outils : boutons « Importer » et « Exporter » (shortlist FM `.slf`) affichés par défaut, avec la même icône (bac et flèche). L'export CSV, TXT ou HTML passe dans le bouton optionnel « Tableau » ; « Compléter » ajoute une shortlist FM à ma shortlist. Les boutons « Ouvrir » et « Enregistrer » sont retirés. La disposition de la barre revient aux valeurs par défaut.

### Corrigé

- Shortlists `.slf` enregistrées : elles portent l'identifiant de la partie chargée, lu dans la sauvegarde. Le jeu les importait vides quand la partie était différente de celle qui avait servi à l'analyse du format.
- Enregistrer une shortlist demande maintenant de charger d'abord la sauvegarde de la partie.

## [1.3.0] - 2026-12-05

### Ajouté

- Liste des joueurs : colonne « Statut » (statut de transfert court : « Transferts », « Prêts », « Transferts (demande) », « Indisp. transfert », « Indisp. prêt »), triable.
- Fiche joueur, onglet « Transfert » : section « Marché » avec le statut de transfert (« Sur la liste des transferts », « Indisponible pour un prêt »…, ou « Disponibilité inconnue ») et le nombre d'offres en cours quand il y en a.
- Fiches joueur et staff, onglet « Profil » : lignes « Autres nationalités » (quand il y en a) et « Ressortissant UE » (Oui/Non, d'après la nationalité principale et les autres).

## [1.2.0] - 2026-12-05

### Ajouté

- Préférences : « Dossier des shortlists », dossier proposé à l'ouverture, à l'import et à l'enregistrement des shortlists `.slf`.
- Préférences : salaires affichés par semaine ou par mois (liste, fiches, comparaison et recherche avancée suivent ce choix).
- Fiche joueur : ligne « Nom complet » (prénom et nom) quand le nom usuel est différent, et ligne « Prêté à » (club d'accueil) dans le contrat d'un joueur prêté.
- Fiche joueur et staff, onglet « Transfert » : ligne « Engagé avec » (club rejoint plus tard après un transfert ou un pré-contrat conclu), y compris pour un joueur sans contrat.
- Liste des joueurs : joueurs prêtés écrits en bleu, en orange quand le prêt concerne mon club (prêté par lui ou à lui) ; l'info-bulle de la ligne indique les deux clubs.
- Fiche joueur : attributs, traits de personnalité et notes (générales et par poste) colorés du rouge (mauvais) au vert (bon) en passant par l'orange ; la valeur reste écrite.

### Modifié

- Fiches : une valeur trop longue ne chevauche plus son libellé ; elle est tronquée et son texte entier s'affiche en info-bulle.

### Corrigé

- Fiches ouvertes : elles sont reconstruites après un changement de préférence (devise, langue des noms, unité des salaires) au lieu de garder l'ancien affichage.

## [1.1.1] - 2026-11-28

### Corrigé

- Shortlists `.slf` : le nom de la shortlist, stocké dans le fichier, est maintenant pris en compte. L'application ouvre les shortlists du jeu dont le nom ne fait pas 4 caractères (elles étaient refusées comme illisibles).
- Shortlists `.slf` enregistrées : elles portent le nom du fichier (sans `.slf`) au lieu de « jdjd », reste du fichier d'analyse.

## [1.1.0] - 2026-11-12

### Ajouté

- Fiche club : bouton « Définir comme mon club » (club mémorisé par son UID dans les préférences).
- Barre d'outils : filtre « Mon club », à gauche de « Ma shortlist », qui n'affiche que les joueurs, le staff ou la ligne de mon club ; grisé tant qu'aucun club de la partie chargée n'est défini. Les deux filtres s'excluent ; « Tout afficher » retire aussi le filtre « Mon club ».

### Modifié

- « Tout afficher » retire aussi le filtre « Ma shortlist ».

### Corrigé

- Icône « Recharger » redessinée : la pointe de la flèche était décalée.

## [1.0.0] - 2026-11-12

Première version de Mac Scout 2007, portage macOS de FM Genie Scout 2007.

### Cœur (`core/`, C99)

- Lecture du conteneur de sauvegarde `.fm` et de `game_db.dat` (format 0x0430) : clubs, nations, devises, équipes, stades, personnes, attributs, contrats.
- Lecture de `lang_db.dat` : noms de clubs et de nations traduits, repli sur l'anglais.
- Notes des joueurs (11 notes générales, notes par poste) et poids `.rtn` (chargement, enregistrement, valeurs par défaut).
- Notes du staff (6 métiers) et étoiles d'entraînement.
- Shortlists FM `.slf` (lecture et écriture) et conversion des montants dans la devise choisie.
- 182 tests sur les valeurs relevées dans l'application d'origine ; compilation vérifiée avec clang et gcc, sous ASan et UBSan.

### Application (`app/`, AppKit, OS X 10.11+)

- Fenêtre principale : listes Joueurs, Staff et Clubs, tri, colonnes masquables et mémorisées, recherche par nom, barre d'état.
- Fiches joueur (profil, transfert, postes et notes), staff (profil et étoiles, attributs cachés, notes) et club (informations, finances et maillots, accès à l'effectif).
- Recherche avancée pour chaque liste, dont le critère « Club contient ».
- Ma shortlist (ajout, retrait, affichage seul), ouverture, import et enregistrement de `.slf`, enregistrement d'un résultat de recherche en shortlist.
- Comparaison de deux joueurs côte à côte.
- Export de la liste affichée en CSV, TXT et HTML.
- Éditeur de notes des joueurs et préférences (dossier des sauvegardes, `lang_db.dat` et langue des noms, devise).

### Distribution

- Archive `MacScout2007-1.0.zip` (binaire universel Intel + Apple Silicon, signature ad hoc), produite par `make dist` et publiée en pièce jointe de la release GitHub.

### Documentation

- `SPEC.md` : formats décodés (annexe A sur `game_db.dat`), règles de calcul vérifiées, écarts restants.
- `README.md` : téléchargement, compilation, tests, utilisation, méthode et droits.
- Licence MIT (`LICENSE`).
