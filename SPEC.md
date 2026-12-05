# FM Genie Scout 2007 : spécification de portage macOS

Statut : **étapes 1 à 3 terminées**. Choix technique : C99 (`core/`) + Objective-C/AppKit (`app/`), cible OS X 10.11. Format complet de `game_db.dat` : annexe A (12/11).
Ce document sert de référence pour la réécriture. Il sera complété au fil de l'analyse.

## 1. Identification

| Élément | Constat |
|---|---|
| Binaire | `FMGenieScout.exe`, PE32 i386, v1.0.0.78, compilé le 18/09/2007 |
| Langage | Delphi (VCL), avec TntUnicode, VirtualTreeView, Graphics32, PNGImage, Synapse (HTTP), zlib |
| Compression | Exécutable compressé par un packer de type UPX, décompressé pour l'analyse. |
| Protection, licence | Aucune |
| Réseau | Vérification de mise à jour (`genie.fm/version.txt`, `ver.txt`, `update.cgi`), feedback, bannières pub. **Ces fonctions ne seront pas portées.** |

**Point clé :** l'application **ne lit pas la mémoire du jeu**. Elle charge les **fichiers de sauvegarde** `*.fm` et `*.qfm` (filtre « FM 06/07 Saved Games »). Le parseur de sauvegarde se trouve donc dans l'exécutable, ce qui correspond au choix « fichier de sauvegarde ».

Pour les noms traduits, l'app lit aussi en option `lang_db.dat`, la base de langues du jeu.

## 2. Architecture interne reconstituée (classes Delphi, 612 VMT)

### Modèle de données (lecture de la sauvegarde)

- `TFMSaveGameDatabase`, `TFMFileStream`, `TFMDecompressionStream` : ouverture et décompression du `.fm`
- `TFMDatabaseContainer` et `TFMDatabaseEntity` : base des tables
- Tables : `TFMPersonContainer`, `TFMPersonDataContainer`, `TFMPlayingDataContainer`, `TFMNonPlayingDataContainer`, `TFMClubContainer`, `TFMNationContainer`, `TFMCompetitionContainer`, `TFMCurrencyContainer`, `TFMRegionContainer`, `TFMStadiumContainer`, `TFMTeamContainer`, `TFMNameContainer` (prénoms, noms, noms usuels)
- Entités : `TFMPerson`, `TFMPlayer`, `TFMNonPlayer`, `TFMPlayerNonPlayer`, `TFMYouthPlayer`, `TFMRetiredPerson`, `TFMOfficial`, `TFMHumanNonPlayer`, `TFMVirtualPlayer`, `TFMVirtualNonPlayer`, `TFMClub`, `TFMNationalTeam`, `TFMTeam`, `TFMContract` (avec ses variantes `Loan`, `Trial`, `League`, `Full`), `TFMContractClause`, `TFMDate`, `TFMColor`
- `TFMLangDB` : lecteur de `lang_db.dat`

L'ordre de chargement est confirmé par les messages de statut : Clubs → Competitions → Currencies → Nations → First/Second/Common Names → Regions → Stadiums → Teams → People → Person Data → Playing Data → Non Playing Data → Language Data.

### Logique métier

- `TFMPositionalRating`, `TFMBestPlayerPosition` : notes par poste et meilleur poste
- `TFMPlayerScoutRating`, `TFMStaffScoutRating` : notes du scout, paramétrées par le fichier `.rtn`
- `TFMScoutSearch`, `TFMFilter` : recherche et filtres
- `TFMHistoryPoint`, `TFMHistoryPlayer` : « points d'historique » (suivi de la progression)
- `TFMShortListFile` : shortlist au format FM 2006 (`.slf`)

### Écrans (formulaires DFM extraits dans `ressources/formulaires/`)

| Formulaire | Rôle |
|---|---|
| `TfrmMain` | Fenêtre principale : 3 listes (joueurs, staff, clubs), barre d'outils, menus, recherche rapide |
| `TfrmSearch` | Recherche de joueurs : critères et sélection de postes sur un terrain |
| `TfrmNonPlayerSearch` | Recherche de staff |
| `TfrmClubSearch`, `TfrmTeamSearch` | Recherche de clubs et d'équipes |
| `TfrmExPlayerInfo` | Fiche détaillée : attributs, postes, historique, comparaison, formations, capture d'écran |
| `TfrmPlayerRatingEdit` | Éditeur des poids de notation (`.rtn`) |
| `TfrmOptions` | Dossiers jeu et sauvegardes, `lang_db`, devise, proxy |
| `TfrmHistoryOptions`, `TfrmHistoryFilter` | Options et filtre de l'historique |
| `TfrmLoading`, `TfrmAbout`, `TfrmHallOfFame` | Annexes |
| `TfrmQuestionnaire`, `TfrmWebMoneyDonation` | Hors périmètre (sondage, dons) |

### Actions du menu principal (`TfrmMain`)

Charger une partie, recharger la dernière partie (avec rafraîchissement auto par timer), ouvrir et importer une shortlist, enregistrer, exporter (CSV, TXT, HTML).
Recherche de joueurs, de staff, d'équipes et d'effectif. Shortlists joueurs et staff, liste d'équipes, « ma shortlist » avec ajout et retrait.
Comparaison de joueurs, marquage des suspendus, création de points d'historique, filtre et options d'historique, édition des notes joueurs et staff, choix de la langue.

## 3. Formats de fichiers

### 3.1 Profils de colonnes (`Columns/*.cmp` joueurs, `*.cms` staff, `*.cmc` clubs) : décodé

Tous les entiers sont en little-endian.

```
off 0  char[4]  magic : "pmc." (joueurs) | "smc." (staff) | "cmc." (clubs)
off 4  uint16   version (0 pour cmc, 3 pour cmp et cms)
off 6  N enregistrements de 9 octets, jusqu'à la fin du fichier :
         int32  identifiant de colonne
         uint8  visible (0 ou 1)
         int32  largeur en pixels
```

L'ordre des enregistrements donne l'ordre d'affichage. Vérification : `Genie's.cmc` fait 186 octets, soit 6 + 20 × 9.
La correspondance entre identifiant et libellé est à établir à l'étape 3, à partir des sections `[PLAYER_COLUMNS]`, `[STAFF_COLUMNS]` et `[CLUB_COLUMNS]` du `.lng`.

### 3.2 Notation (`Ratings/*.rtn`) : partiellement décodé

En-tête `"ntr."` suivi d'un uint16 version (1). Viennent ensuite des blocs de poids signés sur un octet (valeurs comme 5, 10, 20, 100, -5, -20), vraisemblablement un bloc par poste et un poids par attribut.
La structure exacte est à finir à l'étape 3, en s'appuyant sur `TfrmPlayerRatingEdit`.

### 3.3 Langues (`Languages/*.lng`) : décodé

INI en UTF-16 LE avec BOM. Il contient 120 sections, dont `[MENU_*]`, `[*_ATTRIBUTES]`, `[*_COLUMNS]`, `[POSITIONS]` et `[GENIE_REPORT_*]`.
Les paramètres de substitution s'écrivent `<%value#N>`. Ces fichiers serviront directement de tables de localisation dans l'app macOS.

### 3.4 Autres formats (à analyser à l'étape 3)

| Extension | Usage |
|---|---|
| `.fm`, `.qfm` | Sauvegarde FM 2006/2007 compressée (zlib) : **cœur du chantier** |
| `lang_db.dat` | Base de langues du jeu |
| `.slf` | Shortlist FM 2006 |
| `.psf`, `.ssf`, `.csf` | Filtres de recherche joueurs, staff et clubs |
| `History Points/*` | Points d'historique |
| Export | CSV, TXT, HTML |

### 3.5 Conteneur de sauvegarde `.fm` (FM2007 Mac 7.0.2) : décodé

Ce format a été vérifié sur `Espagne.fm` : le parcours couvre les 86 084 862 octets sans désynchronisation. Les 5 sauvegardes fournies ont le même en-tête.
Le fichier est **non compressé** et en little-endian, comme sur Windows.

```
off 0  uint16  0x0102
off 2  char[4] " mf."   (soit ".fm " écrit à l'envers)
off 6  uint32  4
Puis une suite d'entrées :
  uint32  marqueur 0x075BCD15
  uint8   type : 0 = début de dossier, 1 = fin de dossier, 2 = fichier
  type 0 : nom UTF-16 (uint32 longueur en caractères, caractères, 0x0000 final)
  type 2 : nom UTF-16, puis extension UTF-16, puis uint32 taille, puis les données
```

Le fichier contient 186 entrées. **`game_db.dat`** (environ 20,8 Mo) est la base lue par Genie Scout. Son en-tête est `02 01 "tad." 30 04` : la version du format est donc 0x0430. Les noms y sont stockés en UTF-16.
Les autres entrées sont ignorées : tactiques, statistiques, presse, calendriers, etc.

Genie Scout gère aussi des sauvegardes compressées (`TFMDecompressionStream`). Il faudra le prendre en charge si FM produit des `.qfm` ou des sauvegardes compressées. **Point ouvert.**

### 3.6 `game_db.dat` (version 0x0430) : structure décodée et validée

**Méthode.** Les séquences de lecture de Genie Scout ont été observées en traçant ses routines de chargement (outils d'analyse locaux, non publiés), qui servent uniquement d'oracle. Le format est ensuite documenté ici (détail champ par champ : annexe A), et le parseur C de `core/` est réécrit à partir de ce document.

**Validation.** Sur `Espagne.fm`, la lecture reste synchronisée de bout en bout. Elle trouve 14 882 joueurs et 11 joueurs-entraîneurs, soit 14 893 au total, exactement le nombre affiché par Genie dans la capture 15. La date de jeu lue est le 31.10.2007, comme à l'écran.

**Primitives** (little-endian) :

| Primitive | Encodage |
|---|---|
| Chaîne | `int32 n`. Si n > 0 : n caractères UTF-16, puis 0x0000 |
| Date | `uint16 jour de l'année (0 = 1er janvier)`, puis `uint16 année`. L'année 1900 signifie « pas de date » |
| Tableau ignoré | `uint32` (ou `uint8`, `uint16` selon les cas) donnant le nombre d'éléments, puis les éléments de taille fixe |
| Table d'entités | `uint32 count`, puis `count` fois : `uint8 type`, suivi de l'enregistrement correspondant au type |
| Fin de chaque entité | `uint32 index`, puis `uint32 UniqueID` |

**En-tête :** `02 01 "tad." uint16 version`, 5 octets, 1 octet, la date courante du jeu, 0x10 + 0x4C1 octets, puis 0x11F octets si la version est ≥ 0x0427. Viennent ensuite deux listes de chaînes (adjectifs positifs et négatifs) et 1 octet.

**Ordre des blocs :** tableau de 0x57 octets → bloc A → **Clubs** (2 917) → **Compétitions** (1 195) → tableau de 0x11 → **Devises** (97) → tableau de 0x1D → bloc B → bloc C → **Nations** (230) → **Prénoms** (60 891) → **Noms** (86 670) → **Noms usuels** (14 376) → **Régions** (22) → bloc D → **Stades** (13 982) → tableaux de 0x27 et de 9 → **Équipes** (4 843) → bloc E → tableau de 0xA → **Personnes** (54 358) → **PersonData** (19 258) → **PlayingData** (14 895) → **NonPlayingData** (4 376).

**Types de personne :** 1 staff, 2 joueur, 3 joueur-entraîneur, 4 officiel, 5 retraité, 6 staff virtuel, 7 joueur virtuel, 8 jeune, 9 manager humain.
Pour le type 9, les préférences du manager suivent une grammaire à étiquettes explicite (annexe A.7.6) ; il n'y a pas de recherche de marqueurs ASCII (correction du 12/11).

**Enregistrement joueur** (exemple vérifié : Rico Aalbers, index 12386, UID 37002936) :

- PlayerData (uint16 sauf mention contraire) :
  - réputation domestique 2667, actuelle 2667 et mondiale 1235 ;
  - **CA 72**, **PA 94** ;
  - `int32` index PlayingData ;
  - valeur 18 359 et valeur de vente 17 105, en livres ;
  - poids 80 et taille 180.
- Personne :
  - index du prénom, index du nom et index du nom usuel (-1 si absent) ;
  - date de naissance (313, 1989), soit le **10.11.1989** ;
  - nationalité ;
  - index PersonData.
- Contrat :
  - club ;
  - salaire 123 £, affiché 180 € après conversion par la table des devises ;
  - fin du contrat (180, 2009), soit le **30.06.2009**, et début le 03.07.2007.

**PlayingData** (79 octets, puis index et UID) :

- Les octets 0, 1, 8 et 12 à 24 contiennent la familiarité avec les 16 postes (1 à 20), table en annexe A.4.7 (correction du 12/11 : les octets 12 à 24 ne sont pas des attributs).
- Les octets 25 à 78 contiennent les 54 attributs, sur une échelle de 1 à 100. Affichage = arrondi de v / 5.
- Correspondance avec l'offset objet (octet k → objet 0x11 + k − 12) :

| Offset | Attribut | Offset | Attribut | Offset | Attribut | Offset | Attribut |
|---|---|---|---|---|---|---|---|
| 0x1E | Centres | 0x1F | Dribble | 0x20 | Finition | 0x21 | Jeu de tête |
| 0x22 | Tirs de loin | 0x23 | Marquage | 0x24 | Appels de balle | 0x25 | Passes |
| 0x26 | Penalties | 0x27 | Tacles | 0x28 | Créativité | 0x29 | Prise de balle |
| 0x2A | Jeu aérien | 0x2B | Autorité surface | 0x2C | Communication | 0x2D | Dégagements |
| 0x2E | Relances main | 0x2F | Anticipation | 0x30 | Décisions | 0x31 | Face-à-face |
| 0x32 | Placement | 0x33 | Réflexes | 0x34 | Contrôle | 0x35 | Technique |
| 0x36 | Pied gauche | 0x37 | Pied droit | 0x38 | Flair | 0x39 | Corners |
| 0x3A | Collectif | 0x3B | Volume de jeu | 0x3C | Touches longues | 0x3D | Excentricité |
| 0x3E | Sorties | 0x3F | Tendance à boxer | 0x40 | Accélération | 0x41 | Coups francs |
| 0x42 | Puissance | 0x43 | Endurance | 0x44 | Vitesse | 0x45 | Détente |
| 0x46 | Influence | 0x47 | Agressivité (« dirtiness ») | 0x48 | Équilibre | 0x49 | Bravoure |
| 0x4A | Régularité | 0x4B | Agressivité | 0x4C | Agilité | 0x4D | Grands matchs |
| 0x4E | Fragilité | 0x4F | Polyvalence | 0x50 | Condition naturelle | 0x51 | Détermination |
| 0x52 | Sang-froid | 0x53 | Concentration | | | | |

Pour Rico, 52 des 53 attributs correspondent à la capture. Seule l'agilité diffère : 0x4C vaut 65, soit 13 à l'affichage, alors que la capture affiche 10. **Point ouvert.**

**PersonData** (8 octets sur l'échelle 1 à 20) : adaptabilité, ambition, loyauté, pression, professionnalisme, fair-play, tempérament, controverse. Rico [8, 11, 8, 9, 6, 6, 6, 4] correspond à la capture.

### 3.7 Notes de joueur : formule extraite et validée

Pour chaque poste, Genie calcule une somme pondérée. Les poids viennent d'une ligne de 64 octets signés du `.rtn` :

- Les colonnes sont, dans l'ordre : Weight, CurrentAbility, 14 attributs techniques, pied gauche, pied droit, 17 attributs mentaux, 10 attributs physiques, 11 attributs de gardien, puis 8 traits mentaux.
- Le `.rtn` se compose de l'en-tête `"ntr."`, d'un `uint16` valant 1, puis de 11 lignes de 64 octets.

Les règles suivantes sont confirmées par émulation de la routine d'origine :

- Pour un attribut normal : terme = v / 100 × poids.
- Pour les 5 attributs négatifs (agressivité, fragilité, excentricité, tendance à boxer, controverse) : terme = −(21 − v) / 100 × poids. C'est le comportement d'origine, conservé tel quel.
- Pour le niveau actuel : terme = CA / 1000 × 10 × poids.
- Note = Σ termes / Σ |poids| (le poids du CA compte ×10) × 5 × Weight.
- Note par poste = note générale × (1 + f) / 2, où f vient de la table de familiarité : 1 → 0, 2 → 0,03, 3 → 0,05, 4 → 0,07, 5 → 0,09, 6 → 0,21, 7 → 0,33, 8 → 0,45, 9 → 0,55, 10 → 0,65, 11 → 0,75, 12 → 0,80, 13 → 0,85, 14 → 0,90, 15 → 0,96, 16 → 0,97, 17 → 0,98, 18 → 0,99, 19 → 0,995, 20 → 1 (table de floats lue dans le binaire le 12/11). Validé sur la capture : 39,15 → 19,57 %.

Les poids par défaut sont codés en dur dans le programme. Ils sont identiques à `Genie's.rtn`, à l'exception de deux lignes interverties : **WB et DM** (5e et 6e lignes), et non FB et WB comme noté auparavant (correction du 12/11, vérifiée sur les 11 notes de Rico). L'ordre des lignes est GK, SW, CB, FB, WB, DM, M, AM, W, FS, TS ; Weight vaut 98, 102, 100, 104, 105, 102, 103, 102, 102, 100 et 101 (dans `Genie's.rtn` : 104, 102, 105 pour FB, WB, DM). Un `.rtn` chargé est lu tel quel, ligne i = poste i.

**Règle clé, validée :** la note utilise les attributs de jeu **convertis sur l'échelle 1 à 20** (v_20 = arrondi de v_100 / 5). Les traits PersonData sont déjà sur cette échelle. On a alors :

`Note générale (%) = 5 × Weight × Σ termes / Σ |poids|`

où chaque terme vaut v_20 / 100 × poids. Pour les 5 attributs négatifs, il vaut −(21 − v_20) / 100 × poids. Pour le niveau actuel, il vaut CA / 1000 × 10 × poids.

Résultat sur Rico Aalbers avec les poids par défaut : **les 11 notes générales sont identiques au centième à la capture 19** (53,49 / 39,92 / 39,15 / 37,62 / 35,86 / 35,08 / 32,68 / 30,10 / 32,47 / 33,78 / 35,96). **Les 16 notes par poste** de la capture 20 le sont aussi.

**Postes et notes générales associées :** DL et DR → FB ; DC → CB ; WBL et WBR → WB ; DM → DM ; ML et MR → W ; MC → M ; AML et AMR → W ; AMC → AM ; ST → FS ou TS.

**Arrondi à l'affichage :** au centième le plus proche (53,4867 s'affiche 53,49 ; 18,8092 s'affiche 18,81).

### 3.8 Notes du staff : formule extraite et validée

L'objet de notation reçoit la Personne (+0x54 → PersonData) et la partie staff (+0x10 → NonPlayingData).
Six notes sont calculées : Physio, Scout, Coach, Assistant, Manager et Président.

- Les poids sont **codés en dur** et ne sont pas modifiables par `.rtn`. Mesurés le 12/11 en boîte noire (un attribut à la fois) ; la somme des poids vaut la constante de chaque métier.
- Les champs NonPlayingData sur 100 (0x1B, 0x21, 0x23 et 0x2A à 0x35) sont d'abord ramenés sur 20 (arrondi de v / 5). Les autres champs sont déjà sur l'échelle 1 à 20.
- Note = 500 × Σ (v / 100 × poids) / constante × multiplicateur fixe. Correction du 12/11 : **Manager = 755, Assistant = 960** (et non l'inverse).
- **Règle de métier :** les notes Physio, Scout et Président sont ensuite multipliées par 0,9 si le libellé du poste affiché n'est pas exactement « Physio » (code 12), « Scout » (14) ou « Chairman » (4). Codes de poste : annexe A.7.5.

| Métier | Const. | Mult. | Poids NonPlayingData (offset objet) | Poids PersonData |
|---|---|---|---|---|
| Physio | 155 | 0,92 | Discipline 0x12 : 10 ; Jeunes 0x1A : 10 ; Kiné 0x2E : 100 | Adaptabilité 20, Loyauté 5, Professionnalisme 10 |
| Scout | 275 | 0,90 | JPA 0x2A : 100 ; JPP 0x2B : 100 ; Connaissance tactique 0x2F : 40 | Adaptabilité 20, Loyauté 5, Professionnalisme 10 |
| Coach | 805 | 1 | 0x12 : 20 ; 0x1A : 20 ; Détermination 0x1B : 10 ; Gardiens 0x23 : 100 ; Gestion 0x2C : 10 ; Motivation 0x2D : 20 ; 0x2F : 10 ; Attaque 0x30, Défense 0x31, Condition 0x32, Tactique 0x34, Technique 0x35 : 100 chacun ; Mental 0x33 : 80 | Adaptabilité 20, Loyauté 5, Professionnalisme 10 |
| Assistant | 960 | 1 | 0x12 : 40 ; 0x1A : 40 ; 0x1B : 10 ; 0x23 : 60 ; 0x2A : 80 ; 0x2B : 80 ; 0x2C : 100 ; 0x2D : 40 ; 0x2F : 80 ; 0x30, 0x31, 0x32, 0x34, 0x35 : 60 chacun ; 0x33 : 80 | Adaptabilité 20, Ambition 10, Loyauté 10, Professionnalisme 10 |
| Manager | 755 | 1 | 0x12 : 20 ; 0x1A : 20 ; 0x1B : 10 ; 0x23 : 40 ; 0x2A : 80 ; 0x2B : 80 ; 0x2C : 100 ; 0x2D : 20 ; 0x2F : 100 ; 0x30, 0x31, 0x32, 0x34, 0x35 : 40 chacun ; 0x33 : 50 | Adaptabilité 10, Ambition 20, Professionnalisme 5 |
| Président | 460 | 0,88 | Business 0x0F : 100 ; Patience 0x17 : 100 ; Resources 0x19 : 100 ; Interference 0x14 : 60, **inversé** : terme = (21 − v) / 100 × 60 | Adaptabilité 10, Ambition 40, Loyauté 20, Professionnalisme 20, Tempérament 10 |

Ordre PersonData : adaptabilité, ambition, loyauté, pression, professionnalisme, fair-play, tempérament, controverse.

Validé sur le manager humain de la sauvegarde de référence, UID 2000000002 (capture 25) : 68,15 / 66,98 / 66,52 / 58,17 / 20,03 / 40,12, **6 sur 6**.

**NonPlayingData** (40 octets, ordre de lecture particulier, voir annexe A.4.8). Correspondance **certaine** : elle est extraite du code de la recherche staff, où chaque offset est comparé aux champs Min et Max nommés du formulaire.

| Offset | Attribut | Offset | Attribut | Offset | Attribut |
|---|---|---|---|---|---|
| 0x0E | Tactique : Attacking | 0x0F | Président : Business | 0x10 | Ancien : Coaching Technique |
| 0x11 | Tactique : Directness | 0x12 | Discipline | 0x13 | Tactique : Free Roles |
| 0x14 | Président : Interference | 0x15 | Tactique : Marking | 0x16 | Tactique : Offside |
| 0x17 | Président : Patience | 0x18 | Tactique : Pressing | 0x19 | Président : Resources |
| 0x1A | Travail avec les jeunes | 0x1B | Détermination ¹ | 0x1C | Buying Players |
| 0x1D | Mind Games | 0x1E | Tactique : Sitting Back | 0x1F | Tactique : Use Of Playmaker |
| 0x20 | Tactique : Use Of Subs | 0x21 | Ancien : Coaching Outfield ¹ | 0x22 | Tactique : Depth |
| 0x23 | Entraînement des gardiens ¹ | 0x24 | Tactique : Flamboyancy | 0x25 | Tactique : Flexibility |
| 0x26 | Squad Rotation | 0x27 | Hardness Of Training | 0x28 | Tactique : Tempo |
| 0x29 | Tactique : Width | 0x2A | Jugement du potentiel actuel (JPA) ¹ | 0x2B | Jugement du potentiel futur (JPP) ¹ |
| 0x2C | Gestion des hommes ¹ | 0x2D | Motivation ¹ | 0x2E | Kinésithérapie ¹ |
| 0x2F | Connaissance tactique ¹ | 0x30 | Entraînement : Attaque ¹ | 0x31 | Entraînement : Défense ¹ |
| 0x32 | Entraînement : Condition physique ¹ | 0x33 | Entraînement : Mental ¹ | 0x34 | Entraînement : Tactique ¹ |
| 0x35 | Entraînement : Technique ¹ | | | | |

¹ Champ stocké sur 100 et ramené sur 20 (arrondi de v / 5). Tous les autres champs sont déjà sur 20.
L'adaptabilité du staff vient de PersonData.
Pour le manager humain, la conversion est cohérente avec la capture 24 : Coaching Outfield vaut 10 sur 100, donc 2 affiché, et Coaching Technique vaut 10, affiché tel quel.

### 3.9 `lang_db.dat` : décodé

- En-tête : `02 01 "tad." uint16 version`, 1 octet, `uint8 n`, puis n paires `(uint32 langue, uint32 offset)`. L'offset absolu vaut offset + 9.
- Il contient 20 langues, dont **10 = français** et 8 = anglais. L'anglais sert de repli.
- Pour chaque langue, on trouve les sections suivantes. Chacune commence par `uint32 count`. Le rapprochement avec la sauvegarde se fait par l'**UID** de l'entité.

| Section | Contenu | Champs (exemples) |
|---|---|---|
| Villes | 18 400 | nom |
| Clubs | 21 198 | nom long, nom court, puis 3 autres libellés (avec octets séparateurs) |
| Continents | 6 | nom, abréviation, adjectif, nom de confédération, sigle, déclinaisons |
| Blessures | 79 | « rhume », « un rhume » |
| Nations | 230 | nom, nom court, code à 3 lettres, adjectif, déclinaisons (« Algérie / ALG / Algérien ») |
| Récompenses | 1 366 | |
| Stades | 13 981 | |
| Divers (8e section) | 177 | libellés de type « Match rejoué » |
| Compétitions | 1 180 | nom, nom court, abréviation |

La section française se lit entièrement sans désynchronisation.

Précisions (12/11, implémentation de `core/langdb.c`) :

- Enregistrement club : `u32 UID`, `STR`, 1 octet, `STR`, 1 octet, `STR`, 1 octet, `STR`, 1 octet, `STR`. Le 1er libellé est pris comme nom long, le 2e comme nom court. En anglais, Mérida a pour 2e libellé « U.D. Mérida » et « Mérida » en 3e ; le français donne bien « Mérida » en 2e.
- Enregistrement nation : `u32 UID`, `STR` nom, 1 octet, `STR` nom court, 1 octet, `STR` code, `STR` adjectif, `u8 k`, k `STR` déclinaisons.
- Repli : l'anglais est appliqué d'abord, puis la langue choisie par-dessus. Un libellé vide ne remplace rien. Seuls les clubs et les nations sont traduits pour l'instant.
- Après les compétitions, environ 18 Ko par langue restent non décrits avant la langue suivante. Ils ne sont pas lus.

**Agilité :** le calcul de la note utilise bien l'octet 0x4C, qui vaut 13 pour Rico. L'écran Profile de Genie affiche pourtant 10. C'est très probablement un défaut d'affichage de l'original : la valeur affichée correspond à un autre champ, sans doute l'accélération. **Décision : afficher la vraie valeur, 13. Le défaut d'origine est documenté mais pas reproduit.**

### 3.10 Fiche club et montants : décodés

Exemple vérifié : U.D. Mérida (club 2059, UID 4212284), capture 26 et capture 27.

**Club** (offsets de l'objet) :

| Offset | Contenu | Mérida |
|---|---|---|
| 0x44 | nation (index) | 170, Espagne |
| 0x50 | installations d'entraînement | 12 |
| 0x52 | installations des jeunes | 7 |
| 0x54 | année de fondation | 1990 |
| 0x56 | statut | 1, professionnel |
| 0x58 | affluence moyenne | 275 |
| 0x5C | affluence minimale | 150 |
| 0x60 | affluence maximale | 5000 |
| 0x64 | solde | 216 044 £ |
| 0x68 | budget transferts de la saison | 0, affiché « - » |
| 0x6C | budget transferts restant | 654 057 £ |
| 0x70 | % des revenus de transferts réinvestis | 95 |
| 0x74 | budget salaires | 35 448 £ |
| 0x7C | subvention jeunes | 1 226 £ |

- **Nom long et nom court** : lus dans la partie équipe de l'enregistrement (« U.D. Mérida », « Mérida »). Ils sont remplacés par la traduction de `lang_db` si elle existe.
- **Maillots** : couleurs domicile et extérieur, lues par blocs de 2 × `uint16` + 1 octet.
- **Rivaux et personnalités favorites** : listes d'index de clubs et de personnes.
- **Réputation** : dans l'**équipe** principale du club (même UID), offset 0xC4. Mérida : 3731, « Regional ».
- **Capacité du stade** : dans `Stadium`, offset 0xC ; le nombre de places assises est en 0x10. Mérida : 14 600, donc « all seater ».
- **Calculés** :
  - valeur totale de l'effectif = somme des valeurs des joueurs **sous contrat avec le club** (5,94 M€) ;
  - âge moyen de l'effectif = moyenne des âges entiers des joueurs employés par l'**équipe première** (équipe de type 10 et de type d'équipe 0) : 22 joueurs, 23,6 ;
  - masse salariale = somme, en livres puis convertie, des salaires des joueurs **employés par une équipe du club** (joueurs prêtés exclus, staff exclu) : 34 134 £, soit 49 490 € par semaine ;
  - différence = budget salaires − masse salariale (1 910 €).
  Règles établies le 12/11 en comparant plusieurs définitions aux captures 26 et 27.

**Montants.** Tous les montants de la sauvegarde sont en **livres sterling**. Affichage :

`affiché = montant × taux de la devise choisie, arrondi à la dizaine`

- Le taux vient de la table Devises, offset 0x14, en `float`. L'euro vaut 1,45 et son symbole est €.
- Exemples vérifiés : 18 359 £ donnent 26 620 € ; 123 £ donnent 180 € ; 654 057 £ donnent 948 380 € ; 35 448 £ donnent 51 400 €.

### 3.11 Étoiles d'entraînement du staff : formule extraite

Les étoiles se calculent à partir des attributs d'entraînement ramenés sur 20. La note maximale est de 5 étoiles.

| Catégorie | Formule |
|---|---|
| Strength | 0,25 × Condition physique |
| Aerobic | 0,25 × Condition physique |
| Goalkeeping | 0,25 × Entraînement des gardiens |
| Tactics | 0,25 × Tactique |
| Ball Control | 0,20 × Technique + 0,05 × Mental |
| Defending | 0,20 × Défense + 0,05 × Tactique |
| Attacking | 0,20 × Attaque + 0,05 × Tactique |
| Shooting | 0,20 × Technique + 0,05 × Attaque |
| Set Pieces | 0,15 × Technique + 0,05 × Attaque + 0,05 × Mental |

Affichage : nombre d'étoiles arrondi à l'entier, de 0 à 5. Pour le manager humain (capture 23), cela donne 3 / 3 / 3 / 4 / 4 / 3 / 4 / 4 / 4, cohérent avec la capture. Valeurs brutes du manager humain : 3 / 3 / 3 / 3,75 / 3,7 / 3,35 / 3,75 / 3,75 / 3,7. Règle d'arrondi (lue dans le binaire le 12/11) : `Round(x + 1e-9)`, donc arrondi au plus proche avec les demis vers le haut (2,5 → 3).

### 3.12 Shortlist `.slf` : décodé (12/11)

```
off 0     02 01 "fls." uint16 1
off 8     00 01
off 0x0A  uint32 identifiant de la partie = uint32 à 0x101 de game_info.dat (sauvegarde)
off 0x0E  uint32 L
off 0x12  L × UTF-16 LE : nom de la shortlist affiché par le jeu
puis      uint16 0
puis      uint32 n
puis      n × uint32 UID
puis      1 octet 0
```

Vérifié sur `references/shortlist.slf` (nom « jdjd ») : 4 929 octets = 0x12 + 4 × 2 + 2 + 4 + 1 224 × 4 + 1, et sur des shortlists du jeu nommées « alll » et « dd » (28/11). L'application écrit comme nom celui du fichier, sans `.slf`.

Identifiant de la partie (05/12) : `C2 A8 8B 00` dans les trois sauvegardes de référence (même partie), `9F F8 0A 00` dans une nouvelle partie et dans les shortlists qu'elle exporte. Le jeu importe une shortlist vide quand l'identifiant n'est pas celui de la partie en cours. Il exporte les UID dans l'ordre d'ajout.

## 3bis. Décisions de périmètre (validées par l'utilisateur)

- **À porter :** chargement des sauvegardes ; listes joueurs, staff et clubs ; fiche joueur (profil, transfert, postes, notes générales et par poste), fiche staff (profil, attributs cachés, notes), fiche club (informations, finances, maillots) ; recherches (filtres simplifiés, à définir ensemble) ; shortlists et export ; éditeur de notes `.rtn` ; comparaison de joueurs.
- **Exclus :** historique et progression, mises à jour, publicités, dons, questionnaire, rapport de bug.
- **Retirés le 07/11 :**
  - onglet Tactics du club (meilleur onze, formations, Top 5, condition minimale), note d'équipe, et note de club dans la recherche et les colonnes ;
  - « Genie's Report ».

  Ces deux fonctions pourront être ajoutées plus tard.
- **Écarté :** modifier le niveau ou le potentiel d'un joueur. Cette fonction n'existe pas dans l'original.
- **Interface :** composants natifs macOS (AppKit), sans reproduire le skin. Les images de skin ne seront pas utilisées. On peut garder les drapeaux et les icônes de poste.
- **Cible :** Mac Intel, OS X 10.11 El Capitan ou plus récent.

## 3ter. Spécification fonctionnelle simplifiée (validée le 07/11)

**Principe d'interface :** composants AppKit natifs uniquement, disponibles sous OS X 10.11. On ne reprend ni le skin, ni les images de fond, ni les bannières (FMIsrael, etc.), ni les écrans History.

### Fenêtre principale

- **Barre d'outils** (NSToolbar) : Charger une partie, Recharger la dernière partie, Importer (remplace ma shortlist) et Exporter une shortlist FM, Compléter ma shortlist avec une shortlist FM, Tableau (CSV, TXT, HTML), Recherche joueurs, Recherche staff, Recherche clubs, Ma shortlist (ajouter, retirer, vider), Comparer, champ de recherche rapide.
- **Trois listes** (NSTableView, tri au clic sur l'en-tête) : Joueurs, Staff, Clubs. Le choix se fait par un sélecteur ou le menu Listes.
- **Colonnes** : on les affiche ou masque par un clic droit sur l'en-tête. La largeur et l'ordre sont mémorisés automatiquement (NSUserDefaults). Les fichiers `.cmp`, `.cms` et `.cmc` ne sont pas utilisés.
- **Barre d'état** : nom de la partie, nombre de résultats, date de jeu.
- **Double-clic** sur une ligne : ouvre la fiche.

### Recherches (feuilles modales à onglets)

- **Joueurs, onglet General** :
  - note **actuelle** au meilleur poste ou à un poste donné (min et max) ;
  - nom, âge, nation, région, ressortissant UE, regen, sélections, buts ;
  - division ;
  - niveau actuel, potentiel et différence ;
  - pays et région d'activité ;
  - postes cochés sur un terrain : une grille de cases à cocher suffit ;
  - les 4 réputations.
- **Joueurs, onglet Contract** : type de contrat, départ libre (Bosman), clauses de libération, statut de transfert, statut dans l'effectif, valeur, valeur de vente, salaire.
- **Retirés de la recherche joueurs** : les onglets Technical, Mental, Physical & Other et Preferred Moves, ainsi que la note potentielle.
- **Staff, onglet General** : nom, âge, nation, région, UE, regen, sélections et buts, pays, division, contrat, type de contrat, poste, salaire, CA, PA, meilleure note, 4 réputations.
- **Staff, onglet Training Rating** : étoiles minimales par catégorie.
- **Retirés de la recherche staff** : les onglets Coaching & Mental, Technical & Non-Technical et Other.
- **Clubs** : General, Affluence et capacité, Installations, Finances. Le bloc Rating est retiré.
- **Filtres** : pas d'enregistrement des filtres (`.psf`, `.ssf`, `.csf`).

### Fiches (fenêtres à onglets, NSTabView)

- **Joueur** :
  - Profil : identité, attributs techniques, de gardien, mentaux, physiques, cachés et traits ; niveau ; réputation ; détails (match exercise, fraîcheur, forme, condition, blessure) ;
  - Transfert ;
  - Postes : liste des familiarités et pieds ; le terrain est dessiné simplement ;
  - Notes : notes générales et notes par poste dans un même onglet, sans note potentielle.
  - Boutons : Ajouter à la shortlist, Comparer avec.
- **Staff** : Profil (avec les étoiles d'entraînement), Attributs cachés, Notes.
- **Club** : Informations, Finances et maillots. Les maillots sont représentés par deux pastilles de couleur.

### Autres fonctions

- **Shortlists** : « Ma shortlist », ouverture et import d'un `.slf` FM, enregistrement. Format : § 3.12.
- **Export** de la liste courante en CSV, TXT ou HTML.
- **Comparaison** de deux joueurs côte à côte : attributs et notes.
- **Éditeur de notes** : 11 postes × 64 poids, chargement et enregistrement de `.rtn` au format d'origine, bouton « valeurs par défaut ».
- **Préférences** : dossiers des sauvegardes et des shortlists, `lang_db.dat` et langue des noms, devise, salaires par semaine ou par mois. Interface en français seulement (décision du 12/11) : pas de choix de langue de l'interface.
- **Marquage des suspendus** : conservé (simple indicateur dans la liste).

## 4. Ressources de l'original

Les images (skin, drapeaux, maillots), les formulaires et l'icône de l'original ont servi de référence pour l'interface pendant l'analyse. Ils ne sont pas repris dans l'application ni publiés dans le dépôt.

## 5. Outils (`outils/`)

Les outils d'analyse de l'exécutable d'origine (décompression, inventaire des classes, traçage) sont restés locaux et ne sont pas publiés. Le dépôt contient seulement `walk_gamedb.py`, parseur Python indépendant écrit d'après ce document : parcours complet de `game_db.dat` selon l'annexe A, avec contrôle des fins de tables.

## 6. Annexe A : `game_db.dat` champ par champ

Validé par `outils/walk_gamedb.py <game_db.dat>` (parcours indépendant écrit depuis cette annexe, retombe sur toutes les fins de conteneur de `Espagne.fm`).


Document de format pour la réécriture du cœur en C. Il décrit **le fichier**, pas le code d'origine.
Toutes les règles ont été établies en observant les routines de chargement de Genie Scout et confirmées par leur traçage.
Le parcours `outils/walk_gamedb.py`, écrit uniquement à partir de ce document, parcourt tout le fichier de `Espagne.fm` et retombe sur toutes les fins de conteneur attendues (voir § A.9).

Conventions :

- little-endian partout ; aucun alignement ;
- « Pos » = position dans l'enregistrement, comptée après l'octet de type. `+n` = position fixe ; `→` = position qui dépend d'un élément variable précédent (lire séquentiellement) ;
- « Obj » = offset de destination dans l'objet Delphi (repère utile pour faire le lien avec `SPEC.md`) ; `—` = lu puis jeté ou sauté ;
- `skip n` = n octets ignorés ; tous les tests de version (`ver ≥ 0x427`, etc.) sont déjà résolus pour 0x0430 ; la colonne « Cond. » ne garde que les conditions qui dépendent des données ;
- « inconnu » = rôle non identifié. Ne pas inventer.

### A.1 Primitives

| Nom | Encodage |
|---|---|
| `u8/s8/u16/s16/u32/s32` | entiers little-endian |
| `f32` | float IEEE 754 simple précision |
| `STR` | `s32 n` ; si `n > 0` : `n` caractères UTF-16LE puis `u16 0`. Si `n ≤ 0` : rien de plus (4 octets au total) |
| `DATE` | `u16 jour` (0 = 1er janvier) puis `u16 année`. Année 1900 = pas de date |
| `ARR8(k)` | `u8 n` puis `n × k` octets ignorés |
| `ARR16(k)` | `u16 n` puis `n × k` octets ignorés |
| `ARR32(k)` | `u32 n` puis `n × k` octets ignorés |
| `LIST8` | `u8 n` puis `n × u32` (liste d'index) |
| `LIST16` | `u16 n` puis `n × u32` (liste d'index) |
| `KIT` | `u16, u16, u16, u8` (7 octets) : une tenue. Couleurs en RGB555 (0x7FFF = blanc) ; le 2e champ est la couleur principale, le 1er la secondaire (Mérida : domicile 0x7FFF sur 0x0000, extérieur 0x5800 rouge). Le dernier octet est sans doute le motif |
| `TRAILER` | `u32 index` (obj 0x04) puis `u32 UID` (obj 0x08). Termine presque tous les enregistrements. `index` = rang dans sa table, vérifié pour toutes les tables |
| `TAG4`, `TAG8` | 4 ou 8 octets ASCII (FourCC écrits à l'envers : `tslf` = « flst ») |

### A.2 En-tête et ordre des blocs

| # | Élément | Encodage |
|---|---|---|
| 1 | magique | `02 01 "tad."` (6 octets) |
| 2 | version | `u16` = 0x0430 |
| 3 | inconnu | `skip 5` |
| 4 | inconnu | `u8` |
| 5 | date de jeu | `DATE` (Espagne.fm : (303, 2007) = 31.10.2007) |
| 6 | inconnu | `skip 0x10 + 0x4C1` puis `skip 0x11F` |
| 7 | adjectifs (2 listes) | 2 × (`u32 n`, `n × STR`) |
| 8 | inconnu | `skip 1` |
| 9 | tableau | `ARR32(0x57)` |
| 10 | bloc A (18 400 entrées, sans doute les villes) | `u32 n` ; n × (`skip 0x13`, `STR`, `skip 0x10`) |
| 11 | **Clubs** | table d'entités (§ A.3) |
| 12 | **Compétitions** | table |
| 13 | tableau | `ARR32(0x11)` |
| 14 | **Devises** | table |
| 15 | tableau | `ARR32(0x1D)` |
| 16 | bloc B (64 entrées) | `u32 n` ; n × (`skip 1`, `STR`, `skip 1`, `STR`, `skip 2`, `ARR8(4)`, `STR`, `skip 0xE`) |
| 17 | bloc C (81 entrées) | `u32 n` ; n × (`skip 1`, `STR`, `skip 0x19`) |
| 18 | **Nations** | table |
| 19 | **Prénoms**, **Noms**, **Noms usuels** | 3 tables du même format (§ A.4.5) |
| 20 | **Régions** | table |
| 21 | bloc D (1 entrée) | `u32 n` ; n × (`skip 1`, `STR`, `skip 1`, `STR`, `skip 0xA`) |
| 22 | **Stades** | table |
| 23 | tableaux | `ARR32(0x27)` puis `ARR32(9)` |
| 24 | **Équipes** | table |
| 25 | bloc E (159 entrées) | `u32 n` ; n × (`skip 1`, `STR`, `skip 0x57`) |
| 26 | tableau | `ARR32(0xA)` |
| 27 | **Personnes** | table |
| 28 | **PersonData** | table |
| 29 | **PlayingData** | table |
| 30 | **NonPlayingData** | table |
| 31 | suite non lue | Genie s'arrête là (Espagne.fm : octet 20 718 101 sur 20 803 287) |

### A.3 Table d'entités

`u32 count`, puis `count` fois : `u8 type`, puis l'enregistrement du type. Un type absent de la liste ci-dessous = fichier invalide.

| Table | Types valides |
|---|---|
| Clubs | 0 club, 12 club « league body » |
| Compétitions, Devises, Nations, Noms, Régions, Stades, PersonData, PlayingData, NonPlayingData | 0 |
| Équipes | 10 équipe, 11 équipe nationale |
| Personnes | 1 staff, 2 joueur, 3 joueur-entraîneur, 4 officiel, 5 retraité, 6 staff virtuel, 7 joueur virtuel, 8 jeune, 9 manager humain |

### A.4 Enregistrements simples

#### A.4.1 Compétition (type 0)

| Pos | Type | Obj | Sens | Cond. |
|---|---|---|---|---|
| +0 | skip 0xA + skip 3 | — | inconnu | |
| +13 | u8 | 0x10 | genre de compétition (4 ⇒ deux noms suivent) | |
| +14 | skip 1 | — | | |
| +15 | STR, STR | 0x14, 0x18 | noms | **si obj 0x10 = 4** (jamais dans Espagne.fm) |
| → | skip 4 | — | | |
| → | u32 | 0x0C | inconnu (index, −1 possible) | |
| → | skip 0x13 | — | | |
| → | TRAILER | | | |

Les noms affichés viennent de `lang_db.dat` (par UID).

#### A.4.2 Devise (type 0)

| Pos | Type | Obj | Sens |
|---|---|---|---|
| +0 | STR | 0x0C | nom (« European Euro ») |
| → | STR, STR | — | 2 chaînes ignorées |
| → | STR | 0x10 | symbole (« € », souvent vide) |
| → | f32 | 0x14 | **taux** par rapport à la livre (euro : 1,45) |
| → | skip 8 | — | |
| → | TRAILER | | |

Espagne.fm : l'euro est la devise d'index 27.

#### A.4.3 Région (type 0)

`skip 1`, `TRAILER`.

#### A.4.4 Stade (type 0)

| Pos | Type | Obj | Sens | Cond. |
|---|---|---|---|---|
| +0 | u32 | 0x0C | **capacité** | |
| +4 | u32 | 0x10 | **places assises** (= capacité ⇒ « all seater ») | |
| +8 | skip 0x1A | — | | |
| +34 | u8 | 0x14 | drapeaux (bits) | |
| +35 | STR | — | chaîne ignorée | **si (obj 0x14 & 0x10) ≠ 0** (1 stade) |
| → | skip 5, skip 4 | — | | |
| → | TRAILER | | | |

Le nom du stade vient de `lang_db.dat` (section Stades, par UID).

#### A.4.5 Nom : prénom, nom, nom usuel (type 0)

| Pos | Type | Obj | Sens |
|---|---|---|---|
| +0 | STR | 0x0C | le nom |
| → | skip 6, skip 1 | — | |
| → | TRAILER | | |

Les personnes y renvoient par **index** (pas par UID). Trois tables successives : prénoms, noms, noms usuels.

#### A.4.6 PersonData (type 0) : 8 octets + TRAILER

| Pos | Obj | Trait (1–20) |
|---|---|---|
| +0 | 0x0C | adaptabilité |
| +1 | 0x0D | ambition |
| +2 | 0x0E | loyauté |
| +3 | 0x0F | pression |
| +4 | 0x10 | professionnalisme |
| +5 | 0x11 | fair-play |
| +6 | 0x12 | tempérament |
| +7 | 0x13 | controverse |

#### A.4.7 PlayingData (type 0) : 79 octets + TRAILER

| Octets du flux | Obj | Contenu |
|---|---|---|
| 0, 1 | 0x0E, 0x0F | familiarités GK, SW |
| 2–7 | — | ignorés (`skip 6`) |
| 8 | 0x10 | familiarité **Free Role** |
| 9–11 | — | ignorés (`skip 3`) |
| 12–24 | 0x11–0x1D | familiarités DL, DC, DR, DM, ML, MC, MR, AML, AMC, AMR, ST, WBL, WBR |
| 25–78 | 0x1E–0x53 | **54 attributs** (1–100), table de § 3.6 |

**Correction de SPEC 3.6.** Les octets 12 à 24 sont des **familiarités**, pas des attributs. Les attributs occupent les octets **25 à 78** (obj 0x1E à 0x53). La formule « obj = 0x11 + k − 12 » reste vraie pour tout k de 12 à 78. Les familiarités (1–20) sont donc 16 octets : 0, 1, 8 et 12 à 24.

Table complète des familiarités :

| Octet | Obj | Poste | Octet | Obj | Poste |
|---|---|---|---|---|---|
| 0 | 0x0E | GK | 17 | 0x16 | MC |
| 1 | 0x0F | SW | 18 | 0x17 | MR |
| 8 | 0x10 | Free Role (FR) ¹ | 19 | 0x18 | AML |
| 12 | 0x11 | DL | 20 | 0x19 | AMC |
| 13 | 0x12 | DC | 21 | 0x1A | AMR |
| 14 | 0x13 | DR | 22 | 0x1B | ST |
| 15 | 0x14 | DM | 23 | 0x1C | WBL |
| 16 | 0x15 | ML | 24 | 0x1D | WBR |

Origine : la routine qui construit le libellé de poste (« GK », « D LC », « AM RLC »…) compare chaque octet au seuil (15, ou 10 si aucun poste n'atteint 15). Elle associe 0x0E à « GK », 0x0F à « SW », 0x11/0x12/0x13 à « D » + L/C/R, 0x1C/0x1D à « WB » + L/R, 0x14 à « DM », 0x15/0x16/0x17 à « M » + L/C/R, 0x18/0x19/0x1A à « AM » + L/C/R et 0x1B à « ST ». Les tests de groupe confirment : « défenseur » = {0x0F, 0x11, 0x12, 0x13}, « latéral offensif » = {0x1C, 0x1D}, « gardien » = 0x0E.
¹ 0x10 est le seul octet exclu du calcul du seuil. Il n'intervient qu'avec ST et AMC dans le libellé. C'est l'octet « Free Role » de FM ; déduction cohérente mais non prouvée par un libellé direct.
Rico Aalbers : GK = 20, tous les autres = 1.

#### A.4.8 NonPlayingData (type 0) : 40 octets + TRAILER

Ordre de lecture : les octets 0 à 18 vont en 0x0E à 0x20, puis 19→0x22, 20→0x24, 21→0x25, 22→0x27, 23→0x26, 24→0x28, 25→0x29, 26→0x21, 27→0x23, 28 à 37→0x2A à 0x33, 38→0x35, 39→0x34.

### A.5 Sous-structures partagées

#### A.5.1 TEAMPART : partie « équipe » des clubs et des nations

| Ordre | Type | Obj | Sens | Cond. |
|---|---|---|---|---|
| 1 | u8 | 0x0C | genre : 0 ou 1 (autre valeur = erreur). Nations = 1 | |
| 2 | skip 2 | — | | |
| 3 | STR | 0x10 | **nom long** (« U.D. Mérida ») | |
| 4 | STR | 0x14 | **nom court** (« Mérida ») | |
| 5 | u8 nk, puis nk × KIT | 0x24, 0x28, 0x2C | tenues. Les 3 premières sont gardées (sans doute domicile, extérieur, 3e) ; au-delà, lues et jetées | |
| 6 | LIST8 | 0x20 | liste d'index, inconnu | |
| 7 | u8 nr, puis nr × REL | | relations, voir ci-dessous | |
| 8 | ARR16(0xE) | — | | |
| 9 | skip 0x11 | — | | |
| 10 | ARR8(0x10) | — | | |
| 11 | TRAILER | | | |

`REL` = `u8 a, u8 b, u8 c, skip 1, u32 idx` (8 octets). Genie en tire quatre listes :

| a | b | c | Liste (obj) | Sens (fiche club) | idx |
|---|---|---|---|---|---|
| 3 | 1 | ≥ 50 | 0x30 | personnel favori | index Personne |
| 3 | 2 | ≥ 50 | 0x34 | personnel détesté | index Personne |
| 1 | 5 | ≥ 85 | 0x38 | rivaux acharnés | index Club |
| 1 | 5 | 50 – 84 | 0x3C | autres rivaux | index Club |
| autre | | | — | ignoré | |

Mérida : (3,1,100 Carlos Albiol), (3,1,50 Raúl Hidalgo), (3,1,50 Maciej Hyps), (1,5,100 C.D. Imperio), (1,5,100 C.D. Badajoz), (1,5,75 Extremadura), plus (0,29,8,−1) ignorée. C'est exactement la capture 26.

#### A.5.2 CONTRACT : contrat d'une personne

Précédé de son `u8 ctype` dans les listes qui le contiennent (§ A.6.2). Classes : 0 plein (`Full`), 1 prêt (`Loan`), 2 essai (`Trial`), 5 ligue (`League`). Tout autre type = erreur.

Partie propre au type, lue **avant** la base :

| ctype | Champs |
|---|---|
| 0 Full | `u8` obj 0x28 temps de travail (1 = « Full Time », vérifié sur Rico et sur le manager humain ; 0 sans doute temps partiel ; 2 et 5 existent, inconnus) ; `u8` 0x29 inconnu ; `skip 0x18` ; `u8` 0x2A inconnu ; `u8 n` puis n × CLAUSE |
| 1 Loan | `skip 4` |
| 2 Trial | rien |
| 5 League | `u8` 0x28, `u32` 0x2C, `skip 2` (inconnus) |

`CLAUSE` = `u8 type` (0–14) + `u32 valeur`. Types observés : 0, 1, 2, 3, 4, 5, 6, 9 et 10. Correspondance type ↔ libellé inconnue. Genie n'affiche que « Minimum fee release clause ». Rico : (3, 10) et (5, 25).

CONTRACT_BASE, lue ensuite :

| Ordre | Type | Obj | Sens | Cond. |
|---|---|---|---|---|
| 1 | skip 1, skip 2 | — | | **sauf ctype 2 (Trial)** |
| 2 | u32 | — | index de la personne (redondant) | |
| 3 | u8 | 0x04 | inconnu : 0, 1 ou 0x14 (autre = erreur) | |
| 4 | u32 | 0x08 | **index du club** | |
| 5 | u32 | 0x0C | **salaire** hebdomadaire (£) | |
| 6 | DATE | 0x10 | **fin du contrat** | |
| 7 | s8 | 0x14 | **statut dans l'effectif**, de −1 à 7 (autre = erreur). Rico 3 = « Squad rotation » ⇒ 1 indispensable, 2 important, 3 rotation, 4 remplaçant, 5 espoir, 6 jeune intéressant, 7 pas désiré ; −1 = non défini | |
| 8 | s8 | 0x25 | **statut perçu**, même échelle (Rico 6 = « Decent young player ») | |
| 9 | u8 | 0x15 | **statut de transfert**, champ de bits (vérifié, § A.11) : 4 dans 96 % des cas ; Rico 4, Genie affiche « Availability : Unknown » | |
| 10 | 8 octets | 0x18 | inconnu | |
| 11 | DATE | 0x20 | **début du contrat** | |
| 12 | s8 | 0x24 | inconnu, de −100 à 100 (autre = erreur) | |
| 13 | skip 1 | — | | |
| 14 | u8 | 0x26 | inconnu | |
| 15 | skip 1, skip 3 | — | | |

Taille : base = 42 octets (39 pour Trial). Full = 28 + 5 × nclauses + 42 ; Loan = 4 + 42 ; Trial = 39 ; League = 7 + 42. Rico : 28 + 10 + 42 = 80 octets.

#### A.5.3 INJURY (partie joueur)

`u8 n`, puis n × :

| Ordre | Type | Obj (partie joueur) | Sens |
|---|---|---|---|
| 1 | skip 0xA, skip 0x12 | — | |
| 2 | s8 k | — | genre |
| 3 | rien si k ∈ {0,1,2,3,4,5} ; `skip 6` si k = 7 ; k = 6 ou hors de 0–7 = erreur | — | |
| 4 | skip 0xE | — | |
| 5 | DATE | 0x24 | date (sans doute la date de retour) ; chaque élément écrase le précédent |
| 6 | u16, u16 | 0x28, 0x2A | inconnus |
| 7 | skip 8 | — | |

Nom de travail. Il s'agit probablement des blessures, sans vérification sur une capture.

### A.6 Clubs, nations, équipes

#### A.6.1 Club (types 0 et 12)

Type 12 (« league body », 1 enregistrement) : `skip 9`, puis exactement le type 0.

| Pos | Type | Obj | Sens | Mérida |
|---|---|---|---|---|
| +0 | u32 | 0x44 | **nation** (index) | 170 Espagne |
| +4 | skip 1 | — | | |
| +5 | STR | 0x48 | chaîne, vide dans tout le fichier | |
| → | skip 1 | — | | |
| → | STR | 0x4C | chaîne, vide dans tout le fichier | |
| → | u8 | 0x51 | inconnu | 0 |
| → | u8 | 0x52 | **installations des jeunes** | 7 |
| → | u16 | 0x54 | **année de fondation** | 1990 |
| → | skip 4 | — | | |
| → | u8 | 0x56 | **statut** (1 = professionnel) | 1 |
| → | u32 | 0x58 | **affluence moyenne** | 275 |
| → | u32 | 0x5C | **affluence minimale** | 150 |
| → | u32 | 0x60 | **affluence maximale** | 5000 |
| → | u8 | 0x50 | **installations d'entraînement** | 12 |
| → | skip 1, skip 1 | — | | |
| → | u32 | 0x80 | inconnu (−1 le plus souvent) | 6755 |
| → | skip 6 | — | | |
| → | LIST8 | 0x84 | liste de personnes, inconnu | [] |
| → | LIST8 | 0x88 | liste de personnes, inconnu (ce n'est pas le personnel favori) | [22972, 23063] |
| → | u8 F | — | **mode finances** | 1 |
| → | bloc FIN(F) | | voir ci-dessous | |
| → | ARR16(4) | — | | |
| → | u16 n, puis n × EVT | — | événements, voir ci-dessous | |
| → | skip 0x12, skip 0x12 | — | | |
| → | ARR16(8), ARR8(5), ARR8(5) | — | | |
| → | u8 f ; si f ≠ 0 : skip 0xA, ARR8(4) | — | | |
| → | u8 g ; si g ≠ 0 : skip 1, ARR16(0x16) | — | | |
| → | skip 0xE, skip 4, skip 8 | — | | |
| → | TEAMPART (§ A.5.1) | | noms, tenues, rivaux, puis TRAILER | |

Bloc FIN(F) :

| F | Contenu |
|---|---|
| 0 (2 792 clubs) | `u32` obj 0x6C budget transferts restant ; `skip 0x18` ; `skip 4` ; `skip 3` |
| 1 (124 clubs, dont Mérida) | `u32` 0x68 **budget transferts de la saison** (0) ; `u32` 0x6C **budget transferts restant** (654 057) ; `skip 0x72` ; `u32` 0x74 **budget salaires** (35 448) ; `skip 0x19C` ; `skip 0x21` ; `u16` 0x70 **% des revenus de transferts réinvestis** (95) ; `skip 0xD` ; `skip 4` ; `ARR8(0x80)` ; `skip 5` ; `skip 1` ; `u32` 0x7C **subvention jeunes** (1 226) ; `skip 9` ; `s32` 0x64 **solde** (216 044) ; `skip 0x1A` ; `skip 0x12` |
| 2 | `skip 4` |
| autre | erreur |

Avec F = 0 ou 2, solde, budget salaires, etc. ne sont pas lus : ces clubs n'ont pas de finances détaillées dans la sauvegarde.

EVT : `u8 t` puis selon t :

| t | Suite |
|---|---|
| 0, 2, 13, 14, 15 | skip 5 |
| 1, 8, 11 | skip 1 |
| 3 | `u8 x` ; si x ≠ 0 : ARR8(4) ; puis skip 5 |
| 4 | skip 0x10 |
| 5 | skip 0xA |
| 6 | skip 0xF |
| 7, 12 | skip 0xC |
| 9 | skip 0xC puis 4 × STR |
| 10 | skip 0xD |
| 16 | ARR8(4) |
| > 16 | erreur |

#### A.6.2 Nation (type 0)

| Ordre | Type | Obj | Sens |
|---|---|---|---|
| 1 | skip 0x41, skip 0x3A | — | |
| 2 | ARR8(2), ARR8(5), ARR8(4), ARR16(4) | — | |
| 3 | 12 × (skip 2, ARR8(4)) | — | |
| 4 | u16 k ; si k = 1 : skip 0xD puis 4 × STR ; si k = 0 : rien ; sinon erreur | — | |
| 5 | ARR16(4) | — | |
| 6 | 2 fois : `u16 n`, n × (3 × STR, skip 8) | — | |
| 7 | `u16 n`, n × (3 × STR, skip 0x12, STR) | — | |
| 8 | ARR8(0xC), skip 5 | — | |
| 9 | u8 | 0x44 | 0, 1 ou 2 (autre = erreur). **2 = nation de l'espace UE** (§ A.11) ; Espagne 2 |
| 10 | skip 1 | — | |
| 11 | u8 | 0x54 | inconnu (Espagne 19) |
| 12 | skip 3, skip 4 | — | |
| 13 | u32 | 0x50 | inconnu (Espagne 4). **Ce n'est pas la devise** (l'euro a l'index 27) |
| 14 | skip 4, ARR8(5), skip 0x3E | — | |
| 15 | TEAMPART | | nom long et nom court (« Espagne »), tenues, puis TRAILER |

Aucun lien nation → devise n'est lu : dans Genie, la devise d'affichage est un choix de l'utilisateur.
Noms localisés (nom, code à 3 lettres, adjectif) : `lang_db.dat` par UID.

#### A.6.3 Équipe (types 10 et 11)

Type 11 (équipe nationale) : `skip 0xD`, `ARR8(9)`, puis exactement le type 10.

| Ordre | Type | Obj | Sens | Mérida (index 2419) |
|---|---|---|---|---|
| 1 | skip 1, skip 1 | — | | |
| 2 | u16 | 0xC4 | **réputation** | 3731 |
| 3 | skip 2 | — | | |
| 4 | u32 | 0xCC | inconnu (59) | |
| 5 | skip 4, skip 4 | — | | |
| 6 | u32 | 0xD4 | **index du stade** | 407 (capacité 14 600) |
| 7 | u32 | 0xD0 | **index de la Personne qui dirige l'équipe** (manager ; vérifié sur Mérida seulement) | 23610 = le manager humain |
| 8 | u32 | 0xD8 | inconnu, −1 (second stade ?) | |
| 9 | skip 0x1F | — | | |
| 10 | LIST8 | 0xDC | liste d'index, inconnu | |
| 11 | LIST16 | 0xE0 | liste d'index (l'effectif, d'après les nations : 28 entrées), non vérifié | |
| 12 | LIST8 | 0xE4 | liste d'index, inconnu | |
| 13 | ARR8(4) | — | | |
| 14 | u16 n, puis n × skip 0xC | — | | |
| 15 | skip 8 | — | | |
| 16 | u8 | 0x0C | **type d'équipe**, 0 à 20 (autre = erreur) ; 0 = équipe première ; libellés probables dans `[TEAM_TYPES]` | 0 |
| 17 | u8 | 0x0D | 0 ou 1 (autre = erreur) ; 1 pour les sélections | |
| 18 | skip 1 | — | | |
| 19 | u32 | 0x10 | **index du club** (type 10) ou **de la nation** (type 11) | 2059 |
| 20 | STR, skip 1, STR, skip 1 | — | | |
| 21 | TRAILER | | l'équipe première d'un club a **le même UID** que le club | UID 4212284 |

Lien club → équipe : chercher l'équipe dont `obj 0x10` = index du club **et** type = 0, ou dont l'UID est celui du club. Les deux méthodes donnent 2419 pour Mérida.

### A.7 Personnes

#### A.7.1 Composition par type

| Type | Contenu de l'enregistrement, dans l'ordre |
|---|---|
| 1 staff | NONPLAYER (§ A.7.4) puis PERSON (§ A.7.2) |
| 2 joueur | PLAYER (§ A.7.3) puis PERSON |
| 3 joueur-entraîneur | PLAYER, NONPLAYER, PERSON, puis `skip 2` |
| 4 officiel | `skip 0x14`, `ARR8(0x18)`, `ARR8(4)`, `ARR8(4)`, `skip 4`, puis PERSON |
| 5 retraité | `STR` prénom (obj 0x0C), `STR` nom (0x10), `skip 3`, `skip 2`, TRAILER |
| 6 staff virtuel | `skip 1`, TRAILER |
| 7 joueur virtuel | `u8 t` ; t = 0 : `skip 0x14`, `u8 s`, puis rien si s = 0, `skip 9` si s = 11, erreur sinon ; t = 0x80 : `skip 2`, `u8 s`, puis `skip 0x12` si s = 0x80, `skip 6` sinon ; autre t : `skip 9`. Ensuite `skip 2`, TRAILER |
| 8 jeune | PERSON seule (absent d'Espagne.fm) |
| 9 manager humain | HUMAN (§ A.7.6) |

Les UID et index des personnes sont dans le TRAILER de PERSON (ou dans le TRAILER direct des types 5, 6 et 7).

#### A.7.2 PERSON (partie commune)

| Pos | Type | Obj | Sens | Rico | Manager humain |
|---|---|---|---|---|---|
| +0 | u32 | 0x0C | **index du prénom** (table Prénoms) | 40876 « Rico » | (non reproduit) |
| +4 | u32 | 0x10 | **index du nom** | 51344 « Aalbers » | (non reproduit) |
| +8 | u32 | 0x14 | **index du nom usuel** (−1 = aucun) | −1 | −1 |
| +12 | STR | 0x18 | chaîne (vide dans les cas vus) | | |
| → | DATE | 0x20 | **naissance** | (313, 1989) = 10.11.1989 | (non reproduit) |
| → | skip 1 | — | | | |
| → | u32 | 0x24 | **nationalité** (index nation) | 158 Pays-Bas | (non reproduit) |
| → | skip 4 | — | | | |
| → | u8 × 4 | 0x2C–0x2F | sélections et buts internationaux, probablement (ex. (118, 1, 12, 5)) ; non vérifié | (0,0,0,0) « Uncapped » | |
| → | u32 | 0x3C | **employeur du poste 2** (index équipe, −1 = aucun) | −1 | −1 |
| → | u8 | 0x40 | **poste 2** (code JOB, § A.7.5) | 0 | 0 |
| → | DATE | 0x44 | date du poste 2 | | |
| → | u32 | 0x48 | **employeur du poste 1 = index d'ÉQUIPE** (pas de club) | 569 (équipe de NEC) | 2419 (équipe de Mérida) |
| → | u8 | 0x4C | **poste 1** (code JOB) | 1 Player | 16 Manager |
| → | DATE | 0x50 | date de prise du poste 1 | 01.07.2005 | 29.06.2006 |
| → | skip 1 | — | | | |
| → | u32 | 0x54 | **index PersonData** | 12089 | 16866 |
| → | skip 4 | — | | | |
| → | u8 n | 0x30 | puis n × `u32` : **identifiants des offres en cours** sur la personne, fiches de `transfer_man.dat` (vérifié, § A.11) | | |
| → | skip 8 | — | | | |
| → | u8 n, puis n × (`u8 ctype`, CONTRACT) | 0x58 | **contrats en cours** (0, 1 ou 2 ; le 1er est le contrat principal) | 1 contrat | 1 contrat |
| → | u8 m | 0x31 | **contrats futurs** (voir ci-dessous), m fois : `u8 ctype`, `u8 statut`, `skip 9`, puis CONTRACT si ctype ≠ 0xFF (club → obj 0x34, date de début → obj 0x38), puis `skip 0x18`, `u8 f`, et si f ≠ 0 : `skip 0x10`, `ARR16(8)` | 0 | 0 |
| → | u8 h | — | si h ≠ 0 : bloc HIST (ci-dessous) | 1 | 0 |
| → | u8 k ; si k ≠ 0 : skip 7 | — | | | |
| → | u16 n, puis n × (DATE, u32) | 0x5C | liste (date, index de club) ; dates de 2007, jamais le club du joueur, joueurs mieux notés que la moyenne (CA 102 contre 84) : sans doute les clubs intéressés (supposé) | | |
| → | skip 2 | — | | | |
| → | u8 n, puis n × (STR, skip 4) | — | | | |
| → | skip 4, skip 1, skip 4, skip 0xA, skip 2 | — | | | |
| → | TRAILER | | index, UID | 12386, 37002936 | 23610, 2000000002 |

Contrats futurs (Espagne.fm, 31.10.2007 : 324 entrées, au plus 1 par personne). Les 9 octets après le statut sont `u8`, `s32`, 4 × 0 ; le `u8` vaut 1 pour les 8 transferts conclus, les 15 ctype 0xFF et 1 contrat de jeune, 0 sinon ; le `s32` vaut −1 quand le club est le club actuel, sinon un entier de 0 à 620 (sens inconnu). La fin `skip 0x18` contient une date vide (année 1900).

| Statut | ctype | Club du CONTRACT | Nombre | Lecture |
|---|---|---|---|---|
| 2 | 0 | autre club | 8 | **transfert ou pré-contrat conclu** : contrat actuel finissant au 31.01.2008 ou au 30.11.2007 pour 6 d'entre eux ; 2 vers Mérida, le club du joueur humain. Date de début = 01.07 à 05.10.2007, **passée** : date de l'accord probable, pas date d'effet (supposé) |
| 2 | 0 | même club | 163 | contrat pro d'un jeune : date de début = son 16e, 17e ou 18e anniversaire (vérifié sur toutes) |
| 1 | 0 | même club (132) ou autre (5, dont 4 joueurs libres) | 137 | négociation en cours probable (supposé) : date de début surtout entre le 13 et le 31.10.2007, quelques-unes de 2006 à 2009 |
| 4 | 0 | même club | 1 | inconnu (joueur de Mérida) |
| 2 | 0xFF | — | 15 | pas de CONTRACT, inconnu |

L'application ne garde que le 1er contrat de statut 2 avec un club différent du club actuel (« Engagé avec »). Date d'effet non identifiée.

HIST : `u8 n`, puis n × (`u8 x` et sa suite), puis `ARR32(8)` et `skip 1`. Chaque élément fait 8 octets, de la forme `u8 a, u8 b, u8 c, skip 1, u32 idx`, comme les REL de TEAMPART. Avec a = 2, idx est un index de nation : les **autres nationalités** sont (2, 9, c) et (2, 8, c) (vérifié, § A.11).

| x | Suite |
|---|---|
| 0, 1, 3, 4, 16, 56, 0x60, 0x70, 0x78, 0x80, 0xC8, 0xF0 | skip 7 |
| 2 | `u8 y` ; y ∈ {8, 0x35, 0x44, 0x46, 0x4E, 0x65} : skip 6 ; y = 9 : skip 2 puis `u32` (index ajouté à la liste obj 0x28) ; autre y : erreur |
| autre | erreur |

#### A.7.3 PLAYER (partie joueur, obj = personne + 0x64)

| Pos | Type | Obj | Sens | Rico |
|---|---|---|---|---|
| +0 | u16 | 0x06 | **réputation domestique** (Home) | 2667 |
| +2 | u16 | 0x08 | **réputation actuelle** (Current) | 2667 |
| +4 | u16 | 0x0A | **réputation mondiale** (World) | 1235 |
| +6 | u16 | 0x0C | **CA** | 72 |
| +8 | u16 | 0x0E | **PA** | 94 |
| +10 | u16 | 0x10 | inconnu | 113 |
| +12 | u32 | 0x14 | **index PlayingData** | 10282 |
| +16 | u32 | 0x2C | **valeur** (£) | 18 359 → 26 620 € |
| +20 | skip 2 | — | | |
| +22 | u16 | 0x18 | **match exercise** × 100 | 10000 = 100,00 % |
| +24 | u16 | 0x1A | **jadedness** | 50 |
| +26 | u16 | 0x1C | **fitness** × 100 | 9880 = 98,80 % |
| +28 | skip 7 | — | | |
| +35 | u16 | 0x1E | **poids** (kg) | 80 |
| +37 | u16 | 0x20 | **taille** (cm) | 180 |
| +39 | skip 5 | — | | |
| +44 | u32 | 0x30 | **valeur de vente** (£) | 17 105 → 24 800 € |
| +48 | skip 9 | — | | |
| +57 | ARR8(6) | — | | |
| → | skip 0x1F | — | | |
| → | 8 octets | 0x34 | inconnu | |
| → | skip 8 | — | | |
| → | u8 a ; si a ≠ 0 : skip 0x10 | — | | |
| → | u8 b ; si b ≠ 0 : INJURY (§ A.5.3), puis `u8 n` et n × (skip 0x13, `u8 f`, si f ≠ 0 : skip 0x27), puis `u8 c` et si c ≠ 0 : skip 0x1A, puis ARR8(8) | | | |
| → | ARR8(0x13) | — | | |
| → | u8 n, puis n × (`u8 t`, suite PEV(t), skip 3) | — | | |
| → | u8 d ; si d ≠ 0 : `u8 n`, n × (skip 4, `u8 m`, m × (skip 0xC, skip 1, `u8 f`, si f ≠ 0 : skip 0x1D)) ; puis `u8 e`, si e ≠ 0 : `u8 n`, n × (skip 0x38, ARR8(0xE)) | — | | |
| → | skip 8 | — | | |

PEV(t) : t = 0 : rien ; 1 : skip 2 ; 3 : skip 5 ; 4 : skip 1 ; 5, 7, 8 ou 9 : skip 0xF ; 2, 6 ou > 9 : erreur.
« Condition 99 % » (capture 16) n'a pas été localisé : sans doute calculé, ou dans les octets sautés.

#### A.7.4 NONPLAYER (partie staff, obj = personne + 0x68)

| Pos | Type | Obj | Sens | Manager humain |
|---|---|---|---|---|
| +0 | u16 | 0x04 | **réputation domestique** | 4003 |
| +2 | u16 | 0x06 | **réputation actuelle** | 4049 |
| +4 | u16 | 0x08 | **réputation mondiale** | 2027 |
| +6 | u16 | 0x0A | **CA** | 152 |
| +8 | u16 | 0x0C | **PA** | 200 |
| +10 | skip 1 × 4 | — | | |
| +14 | u32 | 0x10 | **index NonPlayingData** | 2880 |
| +18 | skip 4 | — | | |
| +22 | u8 f ; si f ≠ 0 : skip 1, `u8 n`, n × (skip 0x6A, skip 1) | — | | 1, n = 30 |
| → | u8 g ; si g ≠ 0 : skip 1, ARR16(0x16) | — | | 1 |

Les 10 premiers octets (+0 à +9) ne sont **pas lus** ici quand le « scan » du type 9 les a déjà trouvés (§ A.7.6, obj 0x0E = 1).

#### A.7.5 Codes JOB (obj 0x4C poste 1, obj 0x40 poste 2)

| Code | Poste | Code | Poste |
|---|---|---|---|
| 0 | aucun | 20 | Assistant Manager |
| 1 | Player | 21 | Player / Assistant Manager |
| 2 | Coach | 22 | Media Pundit |
| 3 | Player / Coach | 24 | General Manager |
| 4 | **Chairman** | 26 | Fitness Coach |
| 6 | Director | 27 | Player / Fitness Coach |
| 8 | Managing Director | 34 | Goalkeeping Coach |
| 10 | Director Of Football | 35 | Player / Goalkeeping Coach |
| 12 | **Physio** | 36 | Coach |
| 14 | **Scout** | 38 | Youth Team Manager |
| 16 | **Manager** | 39 | Player / Youth Team Manager |
| 17 | Player / Manager | 48 | Youth Coach |
| | | 49 | Player / Youth Coach |
| | | 54 | First Team Coach |
| | | 55 | Player / First Team Coach |
| | | 148, 162 | Caretaker Manager |

Tout autre code (par exemple 32, porté par les 933 officiels) s'affiche sous forme de nombre.
**Poste affiché** = libellé du poste 1. Si le poste 1 vaut « aucun » (code 0), on prend le poste 2.
**Règle × 0,9 de § 3.8** : elle compare le libellé du poste affiché à « Physio » (code 12), « Scout » (code 14) et « Chairman » (code 4). La comparaison porte sur le texte exact : « Player / Coach » n'est pas « Coach ».

#### A.7.6 HUMAN : manager humain (type 9)

| Ordre | Type | Sens |
|---|---|---|
| 1 | skip 0x12, STR, skip 0x5B, ARR8(8), skip 0x60 | inconnu |
| 2 | u32 P | nombre de listes de préférences |
| 3 | P × PREFLIST | voir ci-dessous (manager humain : 24 listes, de l'octet +214 à +3253 de l'enregistrement) |
| 4 | skip 0x10, ARR8(0x1D) | |
| 5 | u16 n, puis n × (`u8 t` ; t = 10 : skip 0x89 ; t = 11 : skip 0x8B ; sinon erreur) | Manager humain : 174 × t = 11 |
| 6 | ARR16(0x10), skip 0xD, ARR16(0x11), skip 7 | |
| 7 | u16 w, u8 f | déclencheur du scan |
| 8 | si w > 0 **ou** f ≠ 0 : SCAN | voir ci-dessous |
| 9 | NONPLAYER (§ A.7.4), puis PERSON (§ A.7.2) | comme un type 1 |

**Il n'y a pas de recherche de marqueurs ASCII.** C'est une correction de § 3.6. Les préférences sont une grammaire à balises explicite, entièrement décrite ci-dessous. Une balise inattendue est une erreur fatale. `tslttslf` et `daqstlif` ne sont que deux de ces balises.

**SCAN** (seule heuristique, non déclenchée dans Espagne.fm où w = 0 et f = 0) :

1. lire 10 octets dans une fenêtre W ;
2. répéter : décaler W d'un octet vers la gauche, lire 1 octet et le placer en W[9] ; échec si la fin du flux est atteinte ;
3. poser vᵢ = W[2i] | W[2i+1] << 8 pour i = 0 à 4 ;
4. accepter si 1 ≤ v₀, v₁, v₂ ≤ 10000, 1 ≤ v₃ ≤ 200, v₃ ≤ v₄ et v₄ = 200 ;
5. à l'acceptation, v₀ à v₄ donnent les réputations domestique, actuelle et mondiale, le CA et le PA de la partie NONPLAYER, qui reprend alors directement à son `skip 1 × 4` (+10).

La première fenêtre testée commence donc 1 octet après `f`, pas immédiatement après.

#### PREFLIST

```
TAG8 top           (doit être l'une des balises de la table ci-dessous)
u32  n
n × ITEM
suffixe(top)       (skip 0xA si top = "slfttslf" ; skip 4 si top = "tslntslf" ; rien sinon)

ITEM :
  TAG8 item        (doit valoir la balise d'item de la liste)
  préfixe(top)     (skip 1 pour lflptslf et lfpntslf ; skip 7 pour tslctslf ; rien sinon)
  STR
  skip 0xA
  u32 m
  m × (TAG4 champ, charge selon la table du champ ; balise inconnue = erreur)
```

| top | item | Champs permis → charge |
|---|---|---|
| `slfttslf`, `tslttslf` | `daqstlif` | `rfcs` 1 ; `rfqs` 0xA ; `rfsp` 2 ; `rfpv` 4 |
| `tslntslf` | `swentlif` | `rfsn` 1 ; `rfcn` 2 |
| `ltontslf` | `etontlif` | `rftn` 9 |
| `tslhtslf`, `tslmtslf` | `ntantlif` | `rftn` NTAN |
| `tslftslf` | `fcoctlif` | `rfct` 1 |
| `tslctslf` | `lblctlif` | `rfvd` : skip 2, ARR32(8), skip 8 ; `rftn` NTAN |
| `tsljtslf` | `fbojtlif` | `rfbj` 10 ; `rftn` NTAN |
| `lflptslf` | `frlptlif` **ou** `flpntlif` | `lvlf`, `vxmf`, `vnmf` 5 ; `roip`, `nfvp`, `rcmp` 1 ; `rfip` 2 ; `vafp`, `manp` PVAL* ; `sopp`, `rffp`, `ftnp`, `lrtp`, `sabp`, `gawp`, `lavp`, `rtfp`, `jnip`, `iehp`, `tanp`, `gnlp`, `rfcp` PVAL |
| `lfpntslf` | `flpntlif` | `rfip` 2 ; `vafp`, `manp` PVAL* ; `bojp`, `tanp`, `gnlp`, `gawp`, `rtfp`, `pmep`, `perp`, `sabp` PVAL |

- NTAN = `skip 2`, `ARR32(8)`, `skip 8`, `skip 1` (12 octets + 8 × n).
- PVAL = `skip 7`, `u16 k`, puis k × (`TAG4` ∈ {`lvlf`, `vxmf`, `vnmf`}, `skip 5`). Une autre balise est une erreur.
- PVAL* = comme PVAL, sauf l'entrée `lvlf`, qui vaut `skip 1` puis `STR` au lieu de `skip 5`.

### A.8 Champs utiles à l'application (récapitulatif)

| Besoin | Où |
|---|---|
| Nom d'une personne | PERSON +0 / +4 / +8 → tables Prénoms / Noms / Noms usuels (par index ; −1 = absent). Retraités : 2 STR directes |
| Naissance, nationalité | PERSON DATE obj 0x20 ; u32 obj 0x24 (index nation). Pas de seconde nationalité identifiée (obj 0x3C/0x40 sont le poste 2) |
| CA, PA, réputations | PLAYER +0 à +8 (joueurs), NONPLAYER +0 à +8 (staff). Type 3 : les deux parties existent, chacune avec ses propres CA, PA et réputations ; laquelle afficher reste à vérifier |
| Valeur, valeur de vente | PLAYER obj 0x2C (+16), obj 0x30 (+44), en £ |
| Taille, poids | PLAYER +37 (cm), +35 (kg) |
| Attributs, postes | PLAYER +12 → PlayingData (§ A.4.7) |
| Traits mentaux | PERSON obj 0x54 → PersonData (§ A.4.6) |
| Attributs staff | NONPLAYER +14 → NonPlayingData (§ A.4.8) |
| Contrat | PERSON, 1er CONTRACT de la liste obj 0x58 : club obj 0x08, salaire 0x0C (£ par semaine), début 0x20, fin 0x10, statuts 0x14 et 0x25, clauses (type 0). Liste vide = sans contrat |
| Contrat futur | PERSON liste obj 0x31 (§ A.7.2) : 1er de statut 2 dont le club diffère du club actuel ; club, type, salaire, date de début (accord probable, pas date d'effet) |
| Poste du staff | PERSON obj 0x4C (puis 0x40), § A.7.5 |
| Club actuel | club du contrat (index club). Employeur du poste 1 = index d'équipe → équipe obj 0x10 → club |
| Club : nom | TEAMPART STR 0x10 et 0x14 (remplacés par `lang_db` s'il y a une traduction) |
| Club : réputation, stade | équipe de même UID (type 10, type d'équipe 0) : 0xC4 ; stade = équipe obj 0xD4 → Stade 0x0C/0x10 |
| Club : manager | équipe obj 0xD0 (index Personne) |
| Club : nation, fondation, installations, affluences, finances | § A.6.1 |
| Club : rivaux, personnel favori | TEAMPART relations (§ A.5.1) |
| Devise | table Devises : STR nom, STR symbole, f32 taux |
| Blessure | § A.5.3, rôle non vérifié |
| Statut de transfert | 1er CONTRACT obj 0x15, bits 1, 2, 8, 16, 64 (§ A.11) |
| Ressortissant UE | nation obj 0x44 = 2 pour la nationalité principale ou une nationalité HIST (2, 9 ou 8, c, idx) (§ A.11) |
| Offres en cours | PERSON obj 0x30 non vide (§ A.11) |

### A.9 Vérification (Espagne.fm)

`outils/walk_gamedb.py` (écrit d'après ce document seul) termine chaque table à l'octet attendu :

| Table | Nombre | Fin |
|---|---|---|
| Clubs | 2917 (2916 × 0, 1 × 12) | 2 053 083 |
| Compétitions | 1195 | 2 114 032 |
| Devises | 97 | 2 122 252 |
| Nations | 230 | 2 328 652 |
| Prénoms / Noms / Noms usuels | 60 891 / 86 670 / 14 376 | 4 535 784 / 7 706 582 / 8 315 618 |
| Régions | 22 | 8 315 842 |
| Stades | 13 982 | 9 057 002 |
| Équipes | 4843 (3923 × 10, 920 × 11) | 9 810 381 |
| Personnes | 54 358 (14 882 × 2, 4363 × 1, 5710 × 5, 11 × 3, 933 × 4, 28 457 × 7, 2 × 9) | 18 865 519 |
| PersonData / PlayingData / NonPlayingData | 19 258 / 14 895 / 4376 | 19 192 909 / 20 503 673 / 20 718 101 |

Valeurs décodées : voir la sortie de `outils/walk_gamedb.py` (Rico Aalbers, Mérida, manager humain UID 2000000002). Elles concordent avec les captures 16, 17, 23 et 26.

### A.10 Points ouverts

- En-tête : contenu de `skip 5`, de `u8`, des 0x5D0 + 0x11F octets et des blocs A à E (les comptes suggèrent : A = villes).
- Club : 0x51, 0x80 ; listes 0x84 et 0x88 (ce ne sont pas le personnel favori) ; EVT. Équipe : 0xCC, 0xD8, listes 0xDC, 0xE0 et 0xE4.
- Nation : 0x50, 0x54.
- Contrat : 0x04, 0x18, 0x24, 0x26, 0x29, 0x2A ; codes de temps de travail autres que 1 ; libellés des types de clause.
- Personne : 0x2C à 0x2F (sélections et buts probables, ordre à confirmer) ; PLAYER 0x10 et 0x34 ; « condition ».
- Familiarité 0x10 = Free Role : déduction.
- Le SCAN du type 9 n'a pas été exercé sur des données réelles (w = f = 0 dans Espagne.fm).

### A.11 Statut de transfert, UE, négociations, copropriété (05/12)

**Méthode.** Sauvegardes comparées fournies par l'utilisateur : `Ref.fm` (identique à `Espagne.fm`, octet pour octet dans `game_db.dat`) et `Test.fm`, enregistrée sans avancer le temps après des actions connues à Mérida. Champ par champ, sur les 54 358 personnes, seuls changent la forme physique (jadedness, fitness, match exercise), 7 queues de fiche de staff, 4 statuts 0x15 et 1 liste 0x30 : les 5 dernières modifications sont exactement les actions faites. Les libellés viennent de l'écran de FM.

**Statut de transfert : CONTRACT obj 0x15, contrat principal. Vérifié.** Champ de bits :

| Bit | Valeur | Libellé FM | Preuve |
|---|---|---|---|
| 0 | 1 | sur la liste des transferts | Egli 4 → 5 ; Sébastien Robert (Sevilla) = 5 |
| 1 | 2 | sur la liste des prêts | Maestre 0 → 2 |
| 3 | 8 | sur la liste des transferts à sa demande | Felipe Carballo (Osasuna) = 12 |
| 4 | 16 | indisponible pour un transfert | Pablo Cruz 4 → 20 |
| 6 | 64 | indisponible pour un prêt | Mirauskas 4 → 68 |
| 2 | 4 | aucun effet visible : 0 et 4 donnent tous deux « disponibilité inconnue » (Boeckx 0 ; Rico 4 dans Genie) | supposé |
| 5 | 32 | inconnu (un seul cas : 97 = 1 + 32 + 64) | — |

Répartition dans `Espagne.fm` : 4 (13 745), 6 (408, jeunes en moyenne de 20,9 ans), 5 (96), 12 (24), 0 (7), 97 (1). Les contrats de prêt (2e contrat) valent 4 ou 0.

**Ressortissant UE.**

- Nation obj 0x44 : 0 (9 nations disparues ou hors FIFA), 1 (174), 2 (47). Les 47 sont exactement l'UE de 2007 (Bulgarie et Roumanie comprises), les 4 nations britanniques, l'EEE, la Suisse, Andorre, Monaco, Saint-Marin, les Féroé et les territoires français. Croatie et Turquie valent 1. Preuve directe : Christian Benítez (Dortmund), paraguayen et allemand, est « ressortissant UE » dans FM, et l'Allemagne vaut 2. Le reste repose sur la liste ci-dessus.
- Autres nationalités : relations HIST de PERSON avec a = 2 (§ A.7.2). (2, 9, c) avec c = 100 (2 680 joueurs) ou c = 15 (261, joueurs de 30 ans et plus : nationalité acquise, supposé) ; (2, 8, 100) (44 joueurs). Vérifié sur les 4 cas donnés : Türkyilmaz (Suisse ; (9, 100) Italie), Boeckx (Belgique ; (9, 100) Espagne), Bandiera (Liechtenstein ; (8, 100) Italie), Benítez (Paraguay ; (9, 15) Allemagne). Genie gardait déjà les (2, 9) dans sa liste obj 0x28. (2, 70, 0), 4 793 joueurs, n'est pas une nationalité affichée : c'est souvent la nation du joueur, sinon un pays où il a joué (Benítez : Allemagne). Sens supposé : pays de résidence.
- Règle : ressortissant UE si la nationalité principale ou l'une des autres nationalités a 0x44 = 2. Limite signalée par l'utilisateur : FM traite certains Africains comme ressortissants UE en France (accords de Cotonou probables). Cette règle dépend du championnat et n'est pas décodée.

**Offres en cours : PERSON obj 0x30. Vérifié.** C'est une liste d'identifiants (`u8 n`, n × `u32`). L'offre de contrat faite à Marek Vegh (joueur libre) fait passer sa liste de [] à [8]. Elle ajoute aussi à `transfer_man.dat` (fichier du conteneur que Genie ne lit pas) une fiche `u8 genre, 06, u32 index personne, skip 2, u32 index équipe (2419 = Mérida), u32, u8, u32 identifiant (8)`. Dans `Espagne.fm`, les 36 identifiants des 34 personnes concernées se retrouvent tous dans `transfer_man.dat`. Genre : 1 = offre de contrat (Vegh, staff) ; 2 et 7 inconnus (offres de transfert et de prêt ?).
La renégociation demandée pour Carmine Bühler ne laisse aucune trace, ni dans `game_db.dat` ni dans `transfer_man.dat` (seul `edit_session_man.dat`, état de l'interface, change). Les contrats futurs de statut 1 (137 cas, § A.7.2) restent une lecture supposée.

**Copropriété : non localisée.** L'utilisateur n'en trouve pas dans la partie. Tous les 2es contrats sont des prêts (412 sur 412).

**Autres constats.**

- PERSON 0x5C = (DATE, index de club) : clubs qui suivent le joueur, probable. Boeckx : (2007, Sevilla), et FM affiche « suivi par Sevilla ».
- Bloc Full, `skip 0x18`, octet 22 : champ de bits, sans doute des options de contrat.

## Écarts restants

Différences connues par rapport à l'original, et points ouverts :

- Agilité affichée : 13 pour Rico (valeur réelle), là où Genie affichait 10 par erreur (§ 3.9). Écart volontaire.
- Sauvegardes compressées (`.qfm`) : non prises en charge (§ 3.5).
- Champs non identifiés de `game_db.dat` : annexe A.10 (sélections et buts à confirmer, octet Free Role déduit).
- Interface (12/11) :
  - langue de l'interface : **français seulement** (décision du 12/11), libellés écrits dans le code ; pas de `.lng` ni de `.strings` ;
  - marquage des suspendus : non fait, la donnée n'est pas décodée ;
  - critères de recherche absents faute de décodage : région, ressortissant UE, regen, sélections et buts, division, clauses de libération, statut de transfert ;
  - réputation et installations du club affichées en nombre, sans les libellés de Genie (« Regional », « Average training facilities ») ;
  - postes affichés en liste (« DC, DR ») et non sous la forme compactée de Genie (« D RC ») ;
  - non testé sur un vrai Mac sous OS X 10.11 : seule la compilation ciblant 10.11 est vérifiée.
