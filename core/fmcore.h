/* fmcore : lecture des sauvegardes FM2007 pour le portage de FM Genie Scout.
 * Référence fonctionnelle : SPEC.md. C99, sans dépendance. */
#ifndef FMCORE_H
#define FMCORE_H

#include <stddef.h>
#include <stdint.h>

enum {
    FM_OK = 0,
    FM_ERR_IO,       /* ouverture ou lecture du fichier impossible */
    FM_ERR_FORMAT,   /* contenu inattendu ou tronqué */
    FM_ERR_NOTFOUND  /* entrée absente */
};

/* Zone d'octets en lecture seule. */
typedef struct {
    const uint8_t *p;
    size_t n;
} fm_bytes;

/* Projette un fichier entier en mémoire (mmap). Libérer avec fm_unmap. */
int fm_map(const char *path, fm_bytes *out);
void fm_unmap(fm_bytes *b);

/* Conteneur de sauvegarde .fm (SPEC 3.5) : cherche l'entrée fichier dont
 * nom + extension vaut `name` (ASCII, ex. "game_db.dat"). `out` pointe dans `save`. */
int fm_container_find(fm_bytes save, const char *name, fm_bytes *out);

/* ---- Base de jeu (game_db.dat, SPEC 3.6, 3.10 et annexe A) ---- */

/* Chaîne UTF-16 (pas de 0 final). s = NULL si vide. */
typedef struct {
    const uint16_t *s;
    uint32_t n;
} fm_str;

/* year = 0 : pas de date */
typedef struct {
    uint8_t day, month;
    uint16_t year;
} fm_date;

/* Familiarités (SPEC A.4.7), dans l'ordre de fm_person.pos */
enum {
    FM_POS_GK, FM_POS_SW, FM_POS_FR, FM_POS_DL, FM_POS_DC, FM_POS_DR, FM_POS_DM, FM_POS_ML,
    FM_POS_MC, FM_POS_MR, FM_POS_AML, FM_POS_AMC, FM_POS_AMR, FM_POS_ST, FM_POS_WBL, FM_POS_WBR,
    FM_POS_COUNT
};

#define FM_ATTR_COUNT 54       /* attr[i] = PlayingData obj 0x1E + i, échelle 1-100 (SPEC 3.6) */
#define FM_STAFF_ATTR_COUNT 40 /* staff_attr[i] = NonPlayingData obj 0x0E + i, brut (SPEC 3.8) */

typedef struct {
    uint16_t rep_home, rep_current, rep_world, ca, pa;
} fm_ability;

/* Statut de transfert, bits de CONTRACT obj 0x15 (SPEC A.11) ; 4 et 32 : sans effet connu */
enum {
    FM_TR_LISTED = 1,             /* sur la liste des transferts */
    FM_TR_LOAN_LISTED = 2,        /* sur la liste des prêts */
    FM_TR_LISTED_REQUEST = 8,     /* sur la liste des transferts à sa demande */
    FM_TR_UNAVAILABLE = 16,       /* indisponible pour un transfert */
    FM_TR_LOAN_UNAVAILABLE = 64   /* indisponible pour un prêt */
};

#define FM_OTHER_NATIONS_MAX 4

/* Joueurs (types 2, 3) et staff (types 1, 3, 9). Montants en livres. */
typedef struct {
    uint32_t uid;
    uint8_t type;                 /* SPEC 3.6 : 1 staff, 2 joueur, 3 joueur-entraîneur, 9 manager humain */
    uint8_t is_player, is_staff;
    fm_str first, last, common;
    fm_date birth;
    int32_t nation;               /* index dans nations */
    /* autres nationalités : HIST (2, 8 ou 9, c, idx) (SPEC A.11), index dans nations */
    uint8_t n_other_nations;
    int32_t other_nations[FM_OTHER_NATIONS_MAX];
    uint8_t is_eu;                /* ressortissant UE : une des nationalités a eu = 2 (SPEC A.11) */
    uint8_t intl[4];              /* PERSON obj 0x2C-0x2F : sélections/buts probables, non vérifié */
    uint8_t job;                  /* code poste affiché (SPEC A.7.5) */
    int32_t employer_club;        /* club de l'équipe employeuse, -1 */
    uint8_t first_team;           /* employé par l'équipe première du club (équipe type 10, type d'équipe 0) */
    /* contrat principal (SPEC A.5.2), club = -1 si aucun */
    int32_t club;
    uint8_t contract_type;        /* 0 Full, 1 Loan, 2 Trial, 5 League */
    int8_t squad_status;
    int32_t wage;
    fm_date contract_start, contract_end;
    uint8_t transfer_flags;       /* CONTRACT obj 0x15 (SPEC A.11) : FM_TR_* */
    uint8_t offers;               /* PERSON obj 0x30 : nombre d'offres en cours (SPEC A.11) */
    /* 1er contrat futur conclu avec un autre club (SPEC A.7.2) : transfert ou pré-contrat, future_club = -1 si aucun */
    int32_t future_club;
    uint8_t future_contract_type;
    int32_t future_wage;
    fm_date future_start;
    uint8_t personality[8];       /* SPEC A.4.6, 1-20 */
    /* partie joueur */
    fm_ability player;
    int32_t value, sale_value;
    uint16_t height, weight, match_exercise, jadedness, fitness;
    uint8_t pos[FM_POS_COUNT];
    uint8_t attr[FM_ATTR_COUNT];
    /* partie staff */
    fm_ability staff;
    uint8_t staff_attr[FM_STAFF_ATTR_COUNT];
} fm_person;

/* Tenue (SPEC A.1 KIT) : couleurs RGB555 (0x7FFF = blanc) ; c2 = couleur principale, c1 = secondaire */
typedef struct {
    uint16_t c1, c2, c3;
    uint8_t c4;
} fm_kit;

#define FM_CLUB_REL_MAX 8

typedef struct {
    uint32_t uid;
    fm_str name, short_name;
    int32_t nation;
    uint16_t founded, reputation;
    uint8_t status, training, youth;
    int32_t att_avg, att_min, att_max;
    uint8_t has_finances;         /* 0 : seul transfer_remaining est connu (SPEC A.6.1) */
    int32_t balance, transfer_budget, transfer_remaining, wage_budget, youth_grant;
    uint16_t reinvest_pct;
    int32_t capacity, seats;
    int32_t manager;              /* index dans people, -1 */
    uint8_t n_kits;
    fm_kit kits[3];               /* domicile, extérieur, 3e */
    /* SPEC A.5.1 : relations ; favoured = index dans people (-1 : non gardé), rivaux = index de clubs */
    uint8_t n_favoured, n_fierce_rivals, n_rivals;
    int32_t favoured[FM_CLUB_REL_MAX], fierce_rivals[FM_CLUB_REL_MAX], rivals[FM_CLUB_REL_MAX];
} fm_club;

typedef struct {
    uint32_t uid;
    fm_str name, short_name;
    fm_str code, adjective;       /* lang_db seulement (SPEC 3.9) */
    uint8_t eu;                   /* obj 0x44 : 0, 1, ou 2 = espace UE (SPEC A.11) */
} fm_nation;

typedef struct {
    uint32_t uid;
    fm_str name, symbol;
    float rate;                   /* par rapport à la livre (SPEC 3.10) */
} fm_currency;

typedef struct {
    fm_date game_date;
    uint32_t game_id;             /* identifiant de la partie, game_info.dat + 0x101 (SPEC 3.12) ; 0 si absent */
    fm_person *people;
    size_t n_people;
    fm_club *clubs;
    size_t n_clubs;
    fm_nation *nations;
    size_t n_nations;
    fm_currency *currencies;
    size_t n_currencies;
    void *priv;
} fm_db;

/* Charge une sauvegarde .fm. NULL en cas d'erreur (*err = FM_ERR_*). */
fm_db *fm_db_open(const char *path, int *err);
/* Même chose à partir du contenu de game_db.dat. */
fm_db *fm_db_parse(fm_bytes game_db, int *err);
void fm_db_free(fm_db *db);

/* ---- Base de langues (lang_db.dat, SPEC 3.9) ---- */

#define FM_LANG_ENGLISH 8
#define FM_LANG_FRENCH 10

/* Remplace noms de clubs et de nations par ceux de la langue `lang`, rapprochés par UID.
 * L'anglais sert de repli : appliqué d'abord, puis `lang` par-dessus.
 * À appeler une fois après fm_db_open (recharger la base pour changer de langue). */
int fm_langdb_apply(fm_db *db, const char *path, uint32_t lang);

/* ---- Notes des joueurs (SPEC 3.7) ---- */

/* Lignes du .rtn = notes générales */
enum { FM_RT_GK, FM_RT_SW, FM_RT_CB, FM_RT_FB, FM_RT_WB, FM_RT_DM, FM_RT_M, FM_RT_AM, FM_RT_W, FM_RT_FS, FM_RT_TS, FM_RT_COUNT };

/* Poids : colonne 0 = Weight, 1 = CurrentAbility, puis 62 attributs (SPEC 3.7) */
typedef struct {
    int8_t w[FM_RT_COUNT][64];
} fm_rtn;

void fm_rtn_defaults(fm_rtn *rtn);
int fm_rtn_load(fm_rtn *rtn, const char *path);
int fm_rtn_save(const fm_rtn *rtn, const char *path);

/* Notes générales en %, non arrondies (affichage : au centième). */
void fm_player_ratings(const fm_person *p, const fm_rtn *rtn, double out[FM_RT_COUNT]);

/* Note générale associée à chaque poste FM_POS_* (ST : FS, et TS en seconde note) ; -1 : aucune */
extern const int8_t fm_pos_rating_row[FM_POS_COUNT];
/* Note par poste = générale × (1 + f(familiarité)) / 2 */
double fm_position_rating(double general, uint8_t familiarity);

/* ---- Notes du staff (SPEC 3.8) et étoiles d'entraînement (SPEC 3.11) ---- */

enum { FM_ST_MANAGER, FM_ST_ASSISTANT, FM_ST_COACH, FM_ST_SCOUT, FM_ST_PHYSIO, FM_ST_CHAIRMAN, FM_ST_COUNT };
void fm_staff_ratings(const fm_person *p, double out[FM_ST_COUNT]);

enum {
    FM_STAR_STRENGTH, FM_STAR_AEROBIC, FM_STAR_GOALKEEPING, FM_STAR_TACTICS, FM_STAR_BALL_CONTROL,
    FM_STAR_DEFENDING, FM_STAR_ATTACKING, FM_STAR_SHOOTING, FM_STAR_SET_PIECES, FM_STAR_COUNT
};
void fm_staff_stars(const fm_person *p, uint8_t out[FM_STAR_COUNT]);

/* ---- Shortlists .slf (SPEC 3.12) ---- */

/* *uids est alloué par malloc ; à libérer par l'appelant avec free. */
int fm_slf_load(const char *path, uint32_t **uids, size_t *n);
/* game_id : fm_db.game_id de la partie (le jeu ignore les shortlists d'une autre partie).
 * name : nom de la shortlist affiché par le jeu, len unités UTF-16 (sans zéro final). */
int fm_slf_save(const char *path, uint32_t game_id, const uint16_t *name, size_t len, const uint32_t *uids, size_t n);

/* ---- Montants (SPEC 3.10) ---- */

/* Montant en livres converti avec le taux de la devise, arrondi à la dizaine. */
int64_t fm_money(int64_t pounds, float rate);

#endif
