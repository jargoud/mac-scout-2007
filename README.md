# Mac Scout 2007

Réécriture libre pour macOS de FM Genie Scout 2007 (outil Windows de 2007) : lecture des sauvegardes de Football Manager 2007, listes et fiches des joueurs, du staff et des clubs, notes par poste, recherches, shortlists.

- Application **AppKit native**, en Objective-C, pour **OS X 10.11 El Capitan et plus récent** (binaire universel Intel et Apple Silicon).
- Cœur de lecture en **C99** portable, sans dépendance, testé avec clang (macOS) et gcc (Linux).
- Référence fonctionnelle et formats de fichiers : [SPEC.md](SPEC.md).

## Télécharger

Application prête à l'emploi (Intel et Apple Silicon, OS X 10.11 et plus) : [dernière release GitHub](https://github.com/jargoud/mac-scout-2007/releases/latest).

1. Décompresser l'archive et placer `MacScout2007.app` dans Applications.
2. Première ouverture : clic droit > Ouvrir, puis confirmer. L'application n'est pas signée par un compte développeur Apple (signature ad hoc).
3. Sous macOS récent, si l'ouverture est bloquée : Réglages Système > Confidentialité et sécurité > « Ouvrir quand même ».

Il faut aussi `lang_db.dat` (dossier `data` de Football Manager 2007) pour les noms en français, et ses propres sauvegardes `.fm`. Aucune donnée du jeu n'est fournie.

## Compiler et lancer

Prérequis : les Command Line Tools d'Apple (`xcode-select --install`) suffisent. Xcode n'est pas nécessaire.

```bash
cd app
make run
```

L'application est produite dans `app/build/MacScout2007.app`, signée ad hoc. Sur un autre Mac, la première ouverture se fait par clic droit > Ouvrir.

Archive de distribution (binaire universel Intel + Apple Silicon, dans `dist/`) :

```bash
cd app
make dist
```

Publier une version : tag, puis release GitHub avec l'archive en pièce jointe (`dist/` n'est pas versionné).

```bash
git tag X.Y.Z && git push origin X.Y.Z
gh release create X.Y.Z dist/MacScout2007-X.Y.Z.zip --title X.Y.Z --notes-file notes.md
```

## Tests du cœur

```bash
cd core
make test
```

Les tests comparent le cœur aux valeurs relevées dans l'application d'origine, sur une sauvegarde de référence privée qui n'est pas fournie. Ils servent au développement et ne peuvent pas être lancés tels quels ; sans ces fichiers, `make test` échoue dès le chargement.

## Utilisation

1. Préférences (⌘,) : choisir `lang_db.dat` pour avoir les noms de clubs et de nations en français, la devise, les dossiers des sauvegardes et des shortlists, et l'affichage des salaires par semaine ou par mois.
2. Fichier > Charger une partie (⌘O) : ouvrir une sauvegarde `.fm`.
3. Listes Joueurs, Staff, Clubs (⌘1 à ⌘3), tri par colonne, clic droit sur l'en-tête pour choisir les colonnes, double-clic pour la fiche.
4. Recherche avancée (⇧⌘F), « Tout afficher » pour retirer le filtre.
5. Menu Shortlist : ma shortlist, import (remplace ma shortlist), ajout à ma shortlist et export de fichiers `.slf` FM ; boutons Importer et Exporter dans la barre d'outils. Une shortlist enregistrée ne s'importe que dans la partie de la sauvegarde chargée.
6. Mon club : sur la fiche d'un club, « Définir comme mon club », puis bouton « Mon club » de la barre d'outils pour n'afficher que ses joueurs, son staff ou sa ligne dans la liste Clubs (bouton grisé tant qu'aucun club n'est défini).
   Dans la liste des joueurs, les joueurs prêtés sont écrits en bleu, en orange quand le prêt concerne mon club ; l'info-bulle indique les deux clubs.
   La colonne « Statut » de la liste des joueurs donne le statut de transfert ; la fiche l'indique en entier (onglet Transfert), avec les offres en cours, et le profil indique les autres nationalités et le statut de ressortissant UE.
7. Fichier > Exporter la liste affichée en tableau (⌘E) : CSV, TXT ou HTML ; Éditeur de notes des joueurs (⇧⌘N) pour régler les poids `.rtn`.

## Organisation

```
core/        lecture du conteneur .fm, de game_db.dat, de lang_db.dat, notes, .rtn, .slf (C99)
core/tests/  tests du cœur (sauvegarde de référence non fournie)
app/         application AppKit (Objective-C), Makefile et Info.plist
outils/      walk_gamedb.py : parcours de vérification de game_db.dat, écrit d'après SPEC.md
dist/        archives générées par make dist (non versionnées, publiées en releases GitHub)
```

## Méthode et droits

Le code est une réécriture complète. Les formats de fichiers ont été documentés dans SPEC.md en observant le comportement de l'outil d'origine (interopérabilité) ; aucun code de l'original n'est repris. Le dépôt ne contient ni l'exécutable d'origine, ni ses images, ni les outils servant à l'analyser, ni de données de Football Manager.

FM Genie Scout et Football Manager appartiennent à leurs auteurs respectifs. Ce projet n'est affilié à aucun d'eux.

## Licence

Code sous licence [MIT](LICENSE). La licence couvre le code de ce dépôt, pas les données ni les marques de Football Manager ou de FM Genie Scout.

## Limites connues

Voir la section « Écarts restants » à la fin de [SPEC.md](SPEC.md) : pas de critères de recherche sur le statut de transfert ni sur le statut UE, copropriété non décodée, sauvegardes compressées non prises en charge, interface en français seulement, pas de test sur un vrai Mac sous 10.11.
