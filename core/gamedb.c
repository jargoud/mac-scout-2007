/* Lecture de game_db.dat, format 0x0430 (SPEC 3.6, 3.10 et annexe A). */
#include "fmcore.h"
#include "reader.h"

#include <stdlib.h>
#include <string.h>

#define LOOP(i, n) for (i = 0; i < (n) && !r->err; i++)

/* Équipe : ne sert qu'à relier clubs, stades et managers (SPEC A.6.3). */
typedef struct {
    uint32_t uid;
    uint8_t kind, type;
    uint16_t reputation;
    int32_t owner, stadium, manager;
} team_t;

typedef struct {
    int32_t capacity, seats;
} stadium_t;

/* Index de liaison d'une personne gardée, résolus après les tables de données */
typedef struct {
    int32_t pd, playing, npd;
} links_t;

typedef struct {
    fm_rd *r;
    fm_arena arena;
    fm_db *db;
    fm_str *names[3];
    size_t n_names[3];
    team_t *teams;
    size_t n_teams;
    stadium_t *stadiums;
    size_t n_stadiums;
    int32_t *person_map; /* index Personnes -> index dans people, -1 */
    size_t n_persons;
    links_t *links;
} ctx;

static void fail(fm_rd *r)
{
    r->err = 1;
    r->pos = r->n;
}

/* SPEC A.1 : DATE = jour de l'année (0 = 1er janvier) puis année ; 1900 = pas de date */
static fm_date rd_date(fm_rd *r)
{
    static const uint8_t mdays[12] = { 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 };
    fm_date d = { 0, 0, 0 };
    unsigned day = rd_u16(r), year = rd_u16(r), m, len;
    int leap = (year % 4 == 0 && year % 100 != 0) || year % 400 == 0;

    if (year == 1900 || year == 0)
        return d;
    for (m = 0; m < 12; m++) {
        len = mdays[m] + (m == 1 && leap);
        if (day < len)
            break;
        day -= len;
    }
    if (m == 12)
        return d;
    d.day = (uint8_t)(day + 1);
    d.month = (uint8_t)(m + 1);
    d.year = (uint16_t)year;
    return d;
}

/* SPEC A.3 : u32 count, borné par la taille restante (au moins 1 octet par entité) */
static uint32_t rd_count(fm_rd *r)
{
    uint32_t n = rd_u32(r);
    if (n > r->n - r->pos)
        fail(r);
    return r->err ? 0 : n;
}

static void *xcalloc(fm_rd *r, size_t n, size_t size)
{
    void *p = calloc(n ? n : 1, size);
    if (!p)
        fail(r);
    return p;
}

/* SPEC A.1 : TRAILER = u32 index, u32 UID */
static uint32_t rd_trailer(fm_rd *r)
{
    rd_skip(r, 4);
    return rd_u32(r);
}

/* ---- Sous-structures ---- */

/* SPEC A.5.1 : partie équipe des clubs et nations */
static void push(int32_t *list, uint8_t *n, int32_t v)
{
    if (*n < FM_CLUB_REL_MAX) /* ponytail: plafonné, la fiche n'en montre que quelques-uns */
        list[(*n)++] = v;
}

/* cl = NULL pour une nation (tenues et relations non gardées) */
static uint32_t teampart(fm_rd *r, fm_arena *a, fm_str *name, fm_str *short_name, fm_club *cl)
{
    uint32_t i, n;

    if (rd_u8(r) > 1)
        fail(r);
    rd_skip(r, 2);
    *name = rd_str(r, a);
    *short_name = rd_str(r, a);
    n = rd_u8(r);
    LOOP(i, n) {
        fm_kit k;
        k.c1 = rd_u16(r);
        k.c2 = rd_u16(r);
        k.c3 = rd_u16(r);
        k.c4 = rd_u8(r);
        if (cl && i < 3)
            cl->kits[i] = k;
    }
    if (cl)
        cl->n_kits = (uint8_t)(n < 3 ? n : 3);
    rd_arr8(r, 4);  /* LIST8 */
    /* SPEC A.5.1 : relations, u8 a, b, c, skip 1, u32 idx */
    n = rd_u8(r);
    LOOP(i, n) {
        uint8_t ra = rd_u8(r), rb = rd_u8(r), rc = rd_u8(r);
        int32_t idx;
        rd_skip(r, 1);
        idx = rd_s32(r);
        if (!cl || rc < 50)
            continue;
        if (ra == 3 && rb == 1)
            push(cl->favoured, &cl->n_favoured, idx); /* index Personnes, converti après la table */
        else if (ra == 1 && rb == 5)
            push(rc >= 85 ? cl->fierce_rivals : cl->rivals, rc >= 85 ? &cl->n_fierce_rivals : &cl->n_rivals, idx);
    }
    rd_arr16(r, 0xE);
    rd_skip(r, 0x11);
    rd_arr8(r, 0x10);
    return rd_trailer(r);
}

/* SPEC A.5.2 : contrat ; p = NULL pour l'ignorer */
static void contract(fm_rd *r, uint8_t ctype, fm_person *p)
{
    uint8_t o04;
    int8_t squad, o24;
    uint8_t tr;
    int32_t club, wage;
    fm_date end, start;

    if (ctype == 0) {          /* Full : temps de travail, inconnus, clauses */
        rd_skip(r, 2 + 0x18 + 1);
        rd_skip_n(r, rd_u8(r), 5);
    } else if (ctype == 1) {   /* Loan */
        rd_skip(r, 4);
    } else if (ctype == 5) {   /* League */
        rd_skip(r, 7);
    } else if (ctype != 2) {   /* Trial : rien */
        fail(r);
        return;
    }
    if (ctype != 2)
        rd_skip(r, 3);
    rd_skip(r, 4);             /* index de la personne */
    o04 = rd_u8(r);
    club = rd_s32(r);
    wage = rd_s32(r);
    end = rd_date(r);
    squad = rd_s8(r);
    rd_skip(r, 1);             /* statut perçu */
    tr = rd_u8(r);             /* 0x15 : statut de transfert (SPEC A.11) */
    rd_skip(r, 8);
    start = rd_date(r);
    o24 = rd_s8(r);
    rd_skip(r, 1 + 1 + 4);
    if ((o04 != 0 && o04 != 1 && o04 != 0x14) || squad < -1 || squad > 7 || o24 < -100 || o24 > 100) {
        fail(r);
        return;
    }
    if (p) {
        p->club = club;
        p->contract_type = ctype;
        p->wage = wage;
        p->contract_end = end;
        p->contract_start = start;
        p->squad_status = squad;
        p->transfer_flags = tr;
    }
}

/* SPEC A.7.2 : partie commune ; renvoie l'UID */
static uint32_t person_common(fm_rd *r, fm_person *p, int32_t *pd)
{
    static const uint8_t hist_a[] = { 0, 1, 3, 4, 16, 56, 0x60, 0x70, 0x78, 0x80, 0xC8, 0xF0 };
    static const uint8_t hist_y[] = { 8, 9, 0x35, 0x44, 0x46, 0x4E, 0x65 };
    uint32_t i, j, n;
    int32_t emp1, emp2;
    uint8_t job1, job2;

    p->first.n = rd_u32(r); /* index provisoires, résolus par l'appelant */
    p->last.n = rd_u32(r);
    p->common.n = rd_u32(r);
    rd_skip_str(r);
    p->birth = rd_date(r);
    rd_skip(r, 1);
    p->nation = rd_s32(r);
    rd_skip(r, 4);
    for (i = 0; i < 4; i++)
        p->intl[i] = rd_u8(r);
    emp2 = rd_s32(r);
    job2 = rd_u8(r);
    rd_skip(r, 4);
    emp1 = rd_s32(r);
    job1 = rd_u8(r);
    rd_skip(r, 4 + 1);
    *pd = rd_s32(r);
    rd_skip(r, 4);
    n = rd_u8(r);              /* 0x30 : offres en cours (SPEC A.11) */
    p->offers = (uint8_t)n;
    rd_skip_n(r, n, 4);
    rd_skip(r, 8);
    /* SPEC A.7.5 : poste affiché = poste 1, sinon poste 2 */
    p->job = job1 ? job1 : job2;
    p->employer_club = job1 ? emp1 : emp2; /* index d'équipe, converti par l'appelant */
    /* contrats en cours : le 1er est le contrat principal */
    p->club = -1;
    n = rd_u8(r);
    LOOP(i, n) {
        uint8_t ct = rd_u8(r);
        contract(r, ct, i == 0 ? p : NULL);
    }
    /* contrats futurs : on garde le 1er conclu (statut 2) avec un autre club */
    p->future_club = -1;
    n = rd_u8(r);
    LOOP(i, n) {
        uint8_t ct = rd_u8(r), status = rd_u8(r);
        rd_skip(r, 9);
        if (ct != 0xFF) {
            fm_person f;
            f.club = -1;
            contract(r, ct, &f);
            if (p->future_club < 0 && status == 2 && f.club >= 0 && f.club != p->club) {
                p->future_club = f.club;
                p->future_contract_type = ct;
                p->future_wage = f.wage;
                p->future_start = f.contract_start;
            }
        }
        rd_skip(r, 0x18);
        if (rd_u8(r)) {
            rd_skip(r, 0x10);
            rd_arr16(r, 8);
        }
    }
    /* HIST */
    if (rd_u8(r)) {
        n = rd_u8(r);
        LOOP(i, n) {
            uint8_t x = rd_u8(r), y;
            int32_t idx;
            if (x == 2) {
                y = rd_u8(r);
                for (j = 0; j < sizeof hist_y && hist_y[j] != y; j++)
                    ;
                if (j == sizeof hist_y)
                    fail(r);
                rd_skip(r, 2);
                idx = rd_s32(r);
                /* SPEC A.11 : (2, 8 ou 9, c, idx) = autre nationalité */
                if ((y == 8 || y == 9) && idx != p->nation && p->n_other_nations < FM_OTHER_NATIONS_MAX) {
                    for (j = 0; j < p->n_other_nations && p->other_nations[j] != idx; j++)
                        ;
                    if (j == p->n_other_nations)
                        p->other_nations[p->n_other_nations++] = idx;
                }
                continue;
            }
            for (j = 0; j < sizeof hist_a && hist_a[j] != x; j++)
                ;
            if (j == sizeof hist_a)
                fail(r);
            rd_skip(r, 7);
        }
        rd_arr32(r, 8);
        rd_skip(r, 1);
    }
    if (rd_u8(r))
        rd_skip(r, 7);
    rd_arr16(r, 8);
    rd_skip(r, 2);
    n = rd_u8(r);
    LOOP(i, n) {
        rd_skip_str(r);
        rd_skip(r, 4);
    }
    rd_skip(r, 4 + 1 + 4 + 0xA + 2);
    return rd_trailer(r);
}

/* SPEC A.7.3 : partie joueur */
static void player_part(fm_rd *r, fm_person *p, int32_t *playing)
{
    uint32_t i, j, n, m;
    int8_t k;

    p->is_player = 1;
    p->player.rep_home = rd_u16(r);
    p->player.rep_current = rd_u16(r);
    p->player.rep_world = rd_u16(r);
    p->player.ca = rd_u16(r);
    p->player.pa = rd_u16(r);
    rd_skip(r, 2);
    *playing = rd_s32(r);
    p->value = rd_s32(r);
    rd_skip(r, 2);
    p->match_exercise = rd_u16(r);
    p->jadedness = rd_u16(r);
    p->fitness = rd_u16(r);
    rd_skip(r, 7);
    p->weight = rd_u16(r);
    p->height = rd_u16(r);
    rd_skip(r, 5);
    p->sale_value = rd_s32(r);
    rd_skip(r, 9);
    rd_arr8(r, 6);
    rd_skip(r, 0x1F + 8 + 8);
    if (rd_u8(r))
        rd_skip(r, 0x10);
    if (rd_u8(r)) {
        n = rd_u8(r); /* SPEC A.5.3 : blessures (non gardées) */
        LOOP(i, n) {
            rd_skip(r, 0x1C);
            k = rd_s8(r);
            if (k == 7)
                rd_skip(r, 6);
            else if (k < 0 || k > 5)
                fail(r);
            rd_skip(r, 0xE + 4 + 4 + 8);
        }
        n = rd_u8(r);
        LOOP(i, n) {
            rd_skip(r, 0x13);
            if (rd_u8(r))
                rd_skip(r, 0x27);
        }
        if (rd_u8(r))
            rd_skip(r, 0x1A);
        rd_arr8(r, 8);
    }
    rd_arr8(r, 0x13);
    n = rd_u8(r);
    LOOP(i, n) { /* PEV */
        uint8_t t = rd_u8(r);
        if (t == 1)
            rd_skip(r, 2);
        else if (t == 3)
            rd_skip(r, 5);
        else if (t == 4)
            rd_skip(r, 1);
        else if (t == 5 || t == 7 || t == 8 || t == 9)
            rd_skip(r, 0xF);
        else if (t != 0)
            fail(r);
        rd_skip(r, 3);
    }
    if (rd_u8(r)) {
        n = rd_u8(r);
        LOOP(i, n) {
            rd_skip(r, 4);
            m = rd_u8(r);
            for (j = 0; j < m && !r->err; j++) {
                rd_skip(r, 0xD);
                if (rd_u8(r))
                    rd_skip(r, 0x1D);
            }
        }
        if (rd_u8(r)) {
            n = rd_u8(r);
            LOOP(i, n) {
                rd_skip(r, 0x38);
                rd_arr8(r, 0xE);
            }
        }
    }
    rd_skip(r, 8);
}

/* SPEC A.7.4 : partie staff ; have_rep = réputations déjà trouvées par le SCAN */
static void nonplayer_part(fm_rd *r, fm_person *p, int32_t *npd, int have_rep)
{
    p->is_staff = 1;
    if (!have_rep) {
        p->staff.rep_home = rd_u16(r);
        p->staff.rep_current = rd_u16(r);
        p->staff.rep_world = rd_u16(r);
        p->staff.ca = rd_u16(r);
        p->staff.pa = rd_u16(r);
    }
    rd_skip(r, 4);
    *npd = rd_s32(r);
    rd_skip(r, 4);
    if (rd_u8(r)) {
        rd_skip(r, 1);
        rd_skip_n(r, rd_u8(r), 0x6B);
    }
    if (rd_u8(r)) {
        rd_skip(r, 1);
        rd_arr16(r, 0x16);
    }
}

/* ---- Préférences du manager humain (SPEC A.7.6, PREFLIST) ---- */

enum { K_TST, K_TSN, K_LTON, K_NTAN, K_TSF, K_TSC, K_TSJ, K_LFLP, K_LFPN };

static const struct {
    char top[9], item[9], item2[9];
    uint8_t kind, prefix, suffix;
} pref_tops[] = {
    { "slfttslf", "daqstlif", "", K_TST, 0, 0xA },
    { "tslttslf", "daqstlif", "", K_TST, 0, 0 },
    { "tslntslf", "swentlif", "", K_TSN, 0, 4 },
    { "ltontslf", "etontlif", "", K_LTON, 0, 0 },
    { "tslhtslf", "ntantlif", "", K_NTAN, 0, 0 },
    { "tslmtslf", "ntantlif", "", K_NTAN, 0, 0 },
    { "tslftslf", "fcoctlif", "", K_TSF, 0, 0 },
    { "tslctslf", "lblctlif", "", K_TSC, 7, 0 },
    { "tsljtslf", "fbojtlif", "", K_TSJ, 0, 0 },
    { "lflptslf", "frlptlif", "flpntlif", K_LFLP, 1, 0 },
    { "lfpntslf", "flpntlif", "", K_LFPN, 1, 0 },
};

static int tag_in(const uint8_t *t, const char *list)
{
    for (; *list; list += 4)
        if (memcmp(t, list, 4) == 0)
            return 1;
    return 0;
}

static const uint8_t *rd_tag(fm_rd *r, size_t n)
{
    const uint8_t *t = r->p + r->pos;
    rd_skip(r, n);
    return r->err ? (const uint8_t *)"\0\0\0\0\0\0\0\0" : t;
}

/* PVAL et PVAL* */
static void pval(fm_rd *r, int special)
{
    uint32_t i, n;

    rd_skip(r, 7);
    n = rd_u16(r);
    LOOP(i, n) {
        const uint8_t *t = rd_tag(r, 4);
        if (special && memcmp(t, "lvlf", 4) == 0) {
            rd_skip(r, 1);
            rd_skip_str(r);
        } else if (tag_in(t, "lvlfvxmfvnmf")) {
            rd_skip(r, 5);
        } else {
            fail(r);
        }
    }
}

/* NTAN = skip 2, ARR32(8), skip 8, skip 1 */
static void ntan(fm_rd *r)
{
    rd_skip(r, 2);
    rd_arr32(r, 8);
    rd_skip(r, 9);
}

static void pref_field(fm_rd *r, int kind, const uint8_t *t)
{
    switch (kind) {
    case K_TST:
        if (memcmp(t, "rfcs", 4) == 0) rd_skip(r, 1);
        else if (memcmp(t, "rfqs", 4) == 0) rd_skip(r, 0xA);
        else if (memcmp(t, "rfsp", 4) == 0) rd_skip(r, 2);
        else if (memcmp(t, "rfpv", 4) == 0) rd_skip(r, 4);
        else fail(r);
        return;
    case K_TSN:
        if (memcmp(t, "rfsn", 4) == 0) rd_skip(r, 1);
        else if (memcmp(t, "rfcn", 4) == 0) rd_skip(r, 2);
        else fail(r);
        return;
    case K_LTON:
        if (memcmp(t, "rftn", 4) == 0) rd_skip(r, 9);
        else fail(r);
        return;
    case K_TSF:
        if (memcmp(t, "rfct", 4) == 0) rd_skip(r, 1);
        else fail(r);
        return;
    case K_TSC:
        if (memcmp(t, "rfvd", 4) == 0) {
            rd_skip(r, 2);
            rd_arr32(r, 8);
            rd_skip(r, 8);
            return;
        }
        break;
    case K_TSJ:
        if (memcmp(t, "rfbj", 4) == 0) {
            rd_skip(r, 10);
            return;
        }
        break;
    case K_LFLP:
        if (tag_in(t, "lvlfvxmfvnmf")) rd_skip(r, 5);
        else if (tag_in(t, "roipnfvprcmp")) rd_skip(r, 1);
        else if (memcmp(t, "rfip", 4) == 0) rd_skip(r, 2);
        else if (tag_in(t, "vafpmanp")) pval(r, 1);
        else if (tag_in(t, "sopprffpftnplrtpsabpgawplavprtfpjnipiehptanpgnlprfcp")) pval(r, 0);
        else fail(r);
        return;
    case K_LFPN:
        if (memcmp(t, "rfip", 4) == 0) rd_skip(r, 2);
        else if (tag_in(t, "vafpmanp")) pval(r, 1);
        else if (tag_in(t, "bojptanpgnlpgawprtfppmepperpsabp")) pval(r, 0);
        else fail(r);
        return;
    }
    /* K_NTAN, et rftn pour K_TSC / K_TSJ */
    if (memcmp(t, "rftn", 4) == 0)
        ntan(r);
    else
        fail(r);
}

static void pref_list(fm_rd *r)
{
    const uint8_t *top = rd_tag(r, 8), *it;
    size_t k;
    uint32_t i, j, n, m;

    for (k = 0; k < sizeof pref_tops / sizeof pref_tops[0]; k++)
        if (memcmp(top, pref_tops[k].top, 8) == 0)
            break;
    if (k == sizeof pref_tops / sizeof pref_tops[0]) {
        fail(r);
        return;
    }
    n = rd_u32(r);
    LOOP(i, n) {
        it = rd_tag(r, 8);
        if (memcmp(it, pref_tops[k].item, 8) != 0 && (!pref_tops[k].item2[0] || memcmp(it, pref_tops[k].item2, 8) != 0)) {
            fail(r);
            return;
        }
        rd_skip(r, pref_tops[k].prefix);
        rd_skip_str(r);
        rd_skip(r, 0xA);
        m = rd_u32(r);
        for (j = 0; j < m && !r->err; j++)
            pref_field(r, pref_tops[k].kind, rd_tag(r, 4));
    }
    rd_skip(r, pref_tops[k].suffix);
}

/* SPEC A.7.6 : SCAN, fenêtre glissante de 10 octets */
static void scan_nonplayer_head(fm_rd *r, fm_person *p)
{
    uint8_t w[10];
    unsigned v[5], i;

    for (i = 0; i < 10; i++)
        w[i] = rd_u8(r);
    while (!r->err) {
        memmove(w, w + 1, 9);
        w[9] = rd_u8(r);
        for (i = 0; i < 5; i++)
            v[i] = w[2 * i] | w[2 * i + 1] << 8;
        if (v[0] >= 1 && v[0] <= 10000 && v[1] >= 1 && v[1] <= 10000 && v[2] >= 1 && v[2] <= 10000 &&
            v[3] >= 1 && v[3] <= 200 && v[3] <= v[4] && v[4] == 200) {
            p->staff.rep_home = (uint16_t)v[0];
            p->staff.rep_current = (uint16_t)v[1];
            p->staff.rep_world = (uint16_t)v[2];
            p->staff.ca = (uint16_t)v[3];
            p->staff.pa = (uint16_t)v[4];
            return;
        }
    }
}

/* SPEC A.7.6 : manager humain (type 9) */
static uint32_t human(fm_rd *r, fm_person *p, links_t *l)
{
    uint32_t i, n;
    uint16_t w;
    uint8_t f;

    rd_skip(r, 0x12);
    rd_skip_str(r);
    rd_skip(r, 0x5B);
    rd_arr8(r, 8);
    rd_skip(r, 0x60);
    n = rd_u32(r);
    LOOP(i, n)
        pref_list(r);
    rd_skip(r, 0x10);
    rd_arr8(r, 0x1D);
    n = rd_u16(r);
    LOOP(i, n) {
        uint8_t t = rd_u8(r);
        if (t == 10)
            rd_skip(r, 0x89);
        else if (t == 11)
            rd_skip(r, 0x8B);
        else
            fail(r);
    }
    rd_arr16(r, 0x10);
    rd_skip(r, 0xD);
    rd_arr16(r, 0x11);
    rd_skip(r, 7);
    w = rd_u16(r);
    f = rd_u8(r);
    if (w || f)
        scan_nonplayer_head(r, p);
    nonplayer_part(r, p, &l->npd, w || f);
    return person_common(r, p, &l->pd);
}

/* SPEC A.7.1 : une personne. Garde les types 1, 2, 3 et 9 dans db->people. */
static void person(ctx *c, uint8_t type, size_t index)
{
    fm_rd *r = c->r;
    fm_person tmp, *p = &tmp;
    links_t l = { -1, -1, -1 };
    uint32_t uid = 0;
    uint8_t t, s;
    int keep = type == 1 || type == 2 || type == 3 || type == 9;

    memset(&tmp, 0, sizeof tmp);
    switch (type) {
    case 1:
        nonplayer_part(r, p, &l.npd, 0);
        uid = person_common(r, p, &l.pd);
        break;
    case 2:
        player_part(r, p, &l.playing);
        uid = person_common(r, p, &l.pd);
        break;
    case 3:
        player_part(r, p, &l.playing);
        nonplayer_part(r, p, &l.npd, 0);
        uid = person_common(r, p, &l.pd);
        rd_skip(r, 2);
        break;
    case 4:
        rd_skip(r, 0x14);
        rd_arr8(r, 0x18);
        rd_arr8(r, 4);
        rd_arr8(r, 4);
        rd_skip(r, 4);
        person_common(r, p, &l.pd);
        break;
    case 5:
        rd_skip_str(r);
        rd_skip_str(r);
        rd_skip(r, 5);
        rd_trailer(r);
        break;
    case 6:
        rd_skip(r, 1);
        rd_trailer(r);
        break;
    case 7:
        t = rd_u8(r);
        if (t == 0) {
            rd_skip(r, 0x14);
            s = rd_u8(r);
            if (s == 11)
                rd_skip(r, 9);
            else if (s != 0)
                fail(r);
        } else if (t == 0x80) {
            rd_skip(r, 2);
            s = rd_u8(r);
            rd_skip(r, s == 0x80 ? 0x12 : 6);
        } else {
            rd_skip(r, 9);
        }
        rd_skip(r, 2);
        rd_trailer(r);
        break;
    case 8:
        person_common(r, p, &l.pd);
        break;
    case 9:
        uid = human(r, p, &l);
        break;
    default:
        fail(r);
    }
    if (!keep || r->err)
        return;

    /* SPEC A.7.2 : noms par index dans les tables Prénoms, Noms, Noms usuels (-1 = absent) */
    {
        uint32_t idx[3] = { p->first.n, p->last.n, p->common.n };
        fm_str *dst[3] = { &p->first, &p->last, &p->common };
        int k;
        for (k = 0; k < 3; k++) {
            fm_str empty = { NULL, 0 };
            *dst[k] = idx[k] < c->n_names[k] ? c->names[k][idx[k]] : empty;
        }
    }
    /* SPEC A.8 : employeur = index d'équipe -> club ; SPEC 3.10 : l'équipe première sert à l'âge moyen */
    if (p->employer_club >= 0 && (size_t)p->employer_club < c->n_teams) {
        const team_t *t = &c->teams[p->employer_club];
        p->first_team = t->kind == 10 && t->type == 0;
        p->employer_club = t->owner;
    } else {
        p->employer_club = -1;
    }
    if (p->nation < 0 || (size_t)p->nation >= c->db->n_nations)
        p->nation = -1;
    /* SPEC A.11 : autres nationalités valides ; ressortissant UE si l'une des nationalités a eu = 2 */
    {
        uint8_t k, m = 0;
        p->is_eu = p->nation >= 0 && c->db->nations[p->nation].eu == 2;
        for (k = 0; k < p->n_other_nations; k++) {
            int32_t o = p->other_nations[k];
            if (o < 0 || (size_t)o >= c->db->n_nations)
                continue;
            p->other_nations[m++] = o;
            if (c->db->nations[o].eu == 2)
                p->is_eu = 1;
        }
        p->n_other_nations = m;
    }
    if (p->club < 0 || (size_t)p->club >= c->db->n_clubs)
        p->club = -1;
    if (p->future_club < 0 || (size_t)p->future_club >= c->db->n_clubs)
        p->future_club = -1;
    p->type = type;
    p->uid = uid;
    c->person_map[index] = (int32_t)c->db->n_people;
    c->links[c->db->n_people] = l;
    c->db->people[c->db->n_people++] = *p;
}

/* ---- Clubs, nations, équipes ---- */

/* SPEC A.6.1 / 3.10 */
static void club(ctx *c, uint8_t type, fm_club *cl)
{
    fm_rd *r = c->r;
    uint32_t i, n;
    uint8_t f, t;

    if (type == 12)
        rd_skip(r, 9);
    cl->nation = rd_s32(r);
    rd_skip(r, 1);
    rd_skip_str(r);
    rd_skip(r, 1);
    rd_skip_str(r);
    rd_skip(r, 1);
    cl->youth = rd_u8(r);
    cl->founded = rd_u16(r);
    rd_skip(r, 4);
    cl->status = rd_u8(r);
    cl->att_avg = rd_s32(r);
    cl->att_min = rd_s32(r);
    cl->att_max = rd_s32(r);
    cl->training = rd_u8(r);
    rd_skip(r, 2 + 4 + 6);
    rd_arr8(r, 4);
    rd_arr8(r, 4);
    f = rd_u8(r); /* mode finances */
    if (f == 0) {
        cl->transfer_remaining = rd_s32(r);
        rd_skip(r, 0x18 + 4 + 3);
    } else if (f == 1) {
        cl->has_finances = 1;
        cl->transfer_budget = rd_s32(r);
        cl->transfer_remaining = rd_s32(r);
        rd_skip(r, 0x72);
        cl->wage_budget = rd_s32(r);
        rd_skip(r, 0x19C + 0x21);
        cl->reinvest_pct = rd_u16(r);
        rd_skip(r, 0xD + 4);
        rd_arr8(r, 0x80);
        rd_skip(r, 5 + 1);
        cl->youth_grant = rd_s32(r);
        rd_skip(r, 9);
        cl->balance = rd_s32(r);
        rd_skip(r, 0x1A + 0x12);
    } else if (f == 2) {
        rd_skip(r, 4);
    } else {
        fail(r);
    }
    rd_arr16(r, 4);
    n = rd_u16(r);
    LOOP(i, n) { /* EVT */
        t = rd_u8(r);
        switch (t) {
        case 0: case 2: case 13: case 14: case 15: rd_skip(r, 5); break;
        case 1: case 8: case 11: rd_skip(r, 1); break;
        case 3: if (rd_u8(r)) rd_arr8(r, 4); rd_skip(r, 5); break;
        case 4: rd_skip(r, 0x10); break;
        case 5: rd_skip(r, 0xA); break;
        case 6: rd_skip(r, 0xF); break;
        case 7: case 12: rd_skip(r, 0xC); break;
        case 9: rd_skip(r, 0xC); rd_skip_str(r); rd_skip_str(r); rd_skip_str(r); rd_skip_str(r); break;
        case 10: rd_skip(r, 0xD); break;
        case 16: rd_arr8(r, 4); break;
        default: fail(r);
        }
    }
    rd_skip(r, 0x12 + 0x12);
    rd_arr16(r, 8);
    rd_arr8(r, 5);
    rd_arr8(r, 5);
    if (rd_u8(r)) {
        rd_skip(r, 0xA);
        rd_arr8(r, 4);
    }
    if (rd_u8(r)) {
        rd_skip(r, 1);
        rd_arr16(r, 0x16);
    }
    rd_skip(r, 0xE + 4 + 8);
    cl->uid = teampart(r, &c->arena, &cl->name, &cl->short_name, cl);
    cl->manager = -1;
}

/* SPEC A.6.2 */
static void nation(ctx *c, fm_nation *na)
{
    fm_rd *r = c->r;
    uint32_t i, j, n, k;

    rd_skip(r, 0x41 + 0x3A);
    rd_arr8(r, 2);
    rd_arr8(r, 5);
    rd_arr8(r, 4);
    rd_arr16(r, 4);
    for (i = 0; i < 12; i++) {
        rd_skip(r, 2);
        rd_arr8(r, 4);
    }
    k = rd_u16(r);
    if (k == 1) {
        rd_skip(r, 0xD);
        for (i = 0; i < 4; i++)
            rd_skip_str(r);
    } else if (k != 0) {
        fail(r);
    }
    rd_arr16(r, 4);
    for (j = 0; j < 2; j++) {
        n = rd_u16(r);
        LOOP(i, n) {
            rd_skip_str(r);
            rd_skip_str(r);
            rd_skip_str(r);
            rd_skip(r, 8);
        }
    }
    n = rd_u16(r);
    LOOP(i, n) {
        rd_skip_str(r);
        rd_skip_str(r);
        rd_skip_str(r);
        rd_skip(r, 0x12);
        rd_skip_str(r);
    }
    rd_arr8(r, 0xC);
    rd_skip(r, 5);
    na->eu = rd_u8(r); /* 0x44 */
    if (na->eu > 2)
        fail(r);
    rd_skip(r, 1 + 1 + 3 + 4 + 4 + 4);
    rd_arr8(r, 5);
    rd_skip(r, 0x3E);
    na->uid = teampart(r, &c->arena, &na->name, &na->short_name, NULL);
}

/* SPEC A.6.3 */
static void team(fm_rd *r, uint8_t kind, team_t *t)
{
    uint32_t i, n;
    uint8_t o0d;

    t->kind = kind;
    if (kind == 11) {
        rd_skip(r, 0xD);
        rd_arr8(r, 9);
    }
    rd_skip(r, 2);
    t->reputation = rd_u16(r);
    rd_skip(r, 2 + 4 + 8);
    t->stadium = rd_s32(r);
    t->manager = rd_s32(r);
    rd_skip(r, 4 + 0x1F);
    rd_arr8(r, 4);
    rd_arr16(r, 4);
    rd_arr8(r, 4);
    rd_arr8(r, 4);
    n = rd_u16(r);
    LOOP(i, n)
        rd_skip(r, 0xC);
    rd_skip(r, 8);
    t->type = rd_u8(r);
    o0d = rd_u8(r);
    if (t->type > 20 || o0d > 1)
        fail(r);
    rd_skip(r, 1);
    t->owner = rd_s32(r);
    rd_skip_str(r);
    rd_skip(r, 1);
    rd_skip_str(r);
    rd_skip(r, 1);
    t->uid = rd_trailer(r);
    if (kind != 10) /* équipe nationale : owner = nation */
        t->owner = -1;
}

/* ---- Fichier ---- */

/* Lit une table d'entités (SPEC A.3) : renvoie count, appelle rec pour chaque entité. */
#define TABLE(cnt, i, ty, body)                   \
    do {                                          \
        cnt = rd_count(r);                        \
        LOOP(i, cnt) {                            \
            ty = rd_u8(r);                        \
            body                                  \
        }                                         \
    } while (0)

static void blocks_skip(fm_rd *r, int which)
{
    uint32_t i, n = rd_count(r);

    LOOP(i, n) {
        switch (which) {
        case 'A': rd_skip(r, 0x13); rd_skip_str(r); rd_skip(r, 0x10); break;
        case 'B':
            rd_skip(r, 1); rd_skip_str(r); rd_skip(r, 1); rd_skip_str(r); rd_skip(r, 2);
            rd_arr8(r, 4); rd_skip_str(r); rd_skip(r, 0xE);
            break;
        case 'C': rd_skip(r, 1); rd_skip_str(r); rd_skip(r, 0x19); break;
        case 'D': rd_skip(r, 1); rd_skip_str(r); rd_skip(r, 1); rd_skip_str(r); rd_skip(r, 0xA); break;
        case 'E': rd_skip(r, 1); rd_skip_str(r); rd_skip(r, 0x57); break;
        }
    }
}

static void parse(ctx *c)
{
    static const uint8_t magic[6] = { 0x02, 0x01, 't', 'a', 'd', '.' };
    fm_rd *r = c->r;
    fm_db *db = c->db;
    uint32_t i, j, n;
    uint8_t ty;
    uint8_t *pd = NULL, *pl = NULL, *npd = NULL;
    uint32_t n_pd = 0, n_pl = 0, n_npd = 0;
    size_t k;

    /* SPEC A.2 : en-tête */
    if (r->n < 8 || memcmp(r->p, magic, 6) != 0) {
        fail(r);
        return;
    }
    rd_skip(r, 6);
    if (rd_u16(r) != 0x0430) {
        fail(r);
        return;
    }
    rd_skip(r, 5 + 1);
    db->game_date = rd_date(r);
    rd_skip(r, 0x10 + 0x4C1 + 0x11F);
    for (j = 0; j < 2; j++) {
        n = rd_u32(r);
        LOOP(i, n)
            rd_skip_str(r);
    }
    rd_skip(r, 1);
    rd_arr32(r, 0x57);
    blocks_skip(r, 'A');

    /* Clubs */
    TABLE(n, i, ty, {
        if (!db->clubs) db->clubs = xcalloc(r, n, sizeof *db->clubs);
        if (r->err) break;
        if (ty != 0 && ty != 12) { fail(r); break; }
        club(c, ty, &db->clubs[i]);
        db->n_clubs = i + 1;
    });
    /* Compétitions (SPEC A.4.1) */
    TABLE(n, i, ty, {
        uint8_t kind;
        if (ty != 0) { fail(r); break; }
        rd_skip(r, 0xD);
        kind = rd_u8(r);
        rd_skip(r, 1);
        if (kind == 4) { rd_skip_str(r); rd_skip_str(r); }
        rd_skip(r, 4 + 4 + 0x13);
        rd_trailer(r);
    });
    rd_arr32(r, 0x11);
    /* Devises (SPEC A.4.2) */
    TABLE(n, i, ty, {
        fm_currency *cu;
        if (!db->currencies) db->currencies = xcalloc(r, n, sizeof *db->currencies);
        if (r->err) break;
        if (ty != 0) { fail(r); break; }
        cu = &db->currencies[i];
        cu->name = rd_str(r, &c->arena);
        rd_skip_str(r);
        rd_skip_str(r);
        cu->symbol = rd_str(r, &c->arena);
        cu->rate = rd_f32(r);
        rd_skip(r, 8);
        cu->uid = rd_trailer(r);
        db->n_currencies = i + 1;
    });
    rd_arr32(r, 0x1D);
    blocks_skip(r, 'B');
    blocks_skip(r, 'C');
    /* Nations */
    TABLE(n, i, ty, {
        if (!db->nations) db->nations = xcalloc(r, n, sizeof *db->nations);
        if (r->err) break;
        if (ty != 0) { fail(r); break; }
        nation(c, &db->nations[i]);
        db->n_nations = i + 1;
    });
    /* Prénoms, noms, noms usuels (SPEC A.4.5) */
    for (k = 0; k < 3; k++) {
        TABLE(n, i, ty, {
            if (!c->names[k]) c->names[k] = xcalloc(r, n, sizeof(fm_str));
            if (r->err) break;
            if (ty != 0) { fail(r); break; }
            c->names[k][i] = rd_str(r, &c->arena);
            rd_skip(r, 7);
            rd_trailer(r);
            c->n_names[k] = i + 1;
        });
    }
    /* Régions (SPEC A.4.3) */
    TABLE(n, i, ty, {
        if (ty != 0) { fail(r); break; }
        rd_skip(r, 1);
        rd_trailer(r);
    });
    blocks_skip(r, 'D');
    /* Stades (SPEC A.4.4) */
    TABLE(n, i, ty, {
        uint8_t flags;
        if (!c->stadiums) c->stadiums = xcalloc(r, n, sizeof *c->stadiums);
        if (r->err) break;
        if (ty != 0) { fail(r); break; }
        c->stadiums[i].capacity = rd_s32(r);
        c->stadiums[i].seats = rd_s32(r);
        rd_skip(r, 0x1A);
        flags = rd_u8(r);
        if (flags & 0x10) rd_skip_str(r);
        rd_skip(r, 9);
        rd_trailer(r);
        c->n_stadiums = i + 1;
    });
    rd_arr32(r, 0x27);
    rd_arr32(r, 9);
    /* Équipes */
    TABLE(n, i, ty, {
        if (!c->teams) c->teams = xcalloc(r, n, sizeof *c->teams);
        if (r->err) break;
        if (ty != 10 && ty != 11) { fail(r); break; }
        team(r, ty, &c->teams[i]);
        c->n_teams = i + 1;
    });
    blocks_skip(r, 'E');
    rd_arr32(r, 0xA);
    /* Personnes */
    TABLE(n, i, ty, {
        if (!db->people) {
            db->people = xcalloc(r, n, sizeof *db->people);
            c->links = xcalloc(r, n, sizeof *c->links);
            c->person_map = xcalloc(r, n, sizeof *c->person_map);
            c->n_persons = n;
        }
        if (r->err) break;
        c->person_map[i] = -1;
        person(c, ty, i);
    });
    /* PersonData, PlayingData, NonPlayingData (SPEC A.4.6 à A.4.8) : enregistrements bruts */
    TABLE(n_pd, i, ty, {
        if (!pd) pd = xcalloc(r, n_pd, 8);
        if (r->err || ty != 0) { fail(r); break; }
        if (rd_need(r, 8)) memcpy(pd + 8 * i, r->p + r->pos, 8);
        rd_skip(r, 8);
        rd_trailer(r);
    });
    TABLE(n_pl, i, ty, {
        if (!pl) pl = xcalloc(r, n_pl, 79);
        if (r->err || ty != 0) { fail(r); break; }
        if (rd_need(r, 79)) memcpy(pl + 79 * i, r->p + r->pos, 79);
        rd_skip(r, 79);
        rd_trailer(r);
    });
    TABLE(n_npd, i, ty, {
        if (!npd) npd = xcalloc(r, n_npd, 40);
        if (r->err || ty != 0) { fail(r); break; }
        if (rd_need(r, 40)) memcpy(npd + 40 * i, r->p + r->pos, 40);
        rd_skip(r, 40);
        rd_trailer(r);
    });

    if (!r->err) {
        /* SPEC A.4.7 : octets des familiarités, dans l'ordre FM_POS_* */
        static const uint8_t pos_bytes[FM_POS_COUNT] = { 0, 1, 8, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24 };
        /* SPEC 3.8 / A.4.8 : ordre de lecture de NonPlayingData -> offset objet */
        static const uint8_t npd_map[FM_STAFF_ATTR_COUNT] = {
            0x0E, 0x0F, 0x10, 0x11, 0x12, 0x13, 0x14, 0x15, 0x16, 0x17, 0x18, 0x19, 0x1A, 0x1B,
            0x1C, 0x1D, 0x1E, 0x1F, 0x20, 0x22, 0x24, 0x25, 0x27, 0x26, 0x28, 0x29, 0x21, 0x23,
            0x2A, 0x2B, 0x2C, 0x2D, 0x2E, 0x2F, 0x30, 0x31, 0x32, 0x33, 0x35, 0x34
        };

        for (k = 0; k < db->n_people; k++) {
            fm_person *p = &db->people[k];
            links_t *l = &c->links[k];
            size_t a;
            if (l->pd >= 0 && (uint32_t)l->pd < n_pd)
                memcpy(p->personality, pd + 8 * (size_t)l->pd, 8);
            if (p->is_player && l->playing >= 0 && (uint32_t)l->playing < n_pl) {
                const uint8_t *b = pl + 79 * (size_t)l->playing;
                for (a = 0; a < FM_POS_COUNT; a++)
                    p->pos[a] = b[pos_bytes[a]];
                memcpy(p->attr, b + 25, FM_ATTR_COUNT); /* SPEC A.4.7 : octets 25-78 */
            }
            if (p->is_staff && l->npd >= 0 && (uint32_t)l->npd < n_npd) {
                const uint8_t *b = npd + 40 * (size_t)l->npd;
                for (a = 0; a < FM_STAFF_ATTR_COUNT; a++)
                    p->staff_attr[npd_map[a] - 0x0E] = b[a];
            }
        }
        /* Personnel favori : index Personnes -> index dans people (-1 si personne non gardée) */
        for (k = 0; k < db->n_clubs; k++) {
            fm_club *cl = &db->clubs[k];
            uint8_t j;
            for (j = 0; j < cl->n_favoured; j++)
                cl->favoured[j] = cl->favoured[j] >= 0 && (size_t)cl->favoured[j] < c->n_persons
                    ? c->person_map[cl->favoured[j]] : -1;
        }
        /* SPEC A.6.3 : équipe première (type 10, type d'équipe 0) -> réputation, stade, manager */
        for (k = 0; k < c->n_teams; k++) {
            team_t *t = &c->teams[k];
            fm_club *cl;
            if (t->kind != 10 || t->type != 0 || t->owner < 0 || (size_t)t->owner >= db->n_clubs)
                continue;
            cl = &db->clubs[t->owner];
            if (cl->reputation)
                continue;
            cl->reputation = t->reputation;
            if (t->stadium >= 0 && (size_t)t->stadium < c->n_stadiums) {
                cl->capacity = c->stadiums[t->stadium].capacity;
                cl->seats = c->stadiums[t->stadium].seats;
            }
            if (t->manager >= 0 && (size_t)t->manager < c->n_persons)
                cl->manager = c->person_map[t->manager];
        }
    }
    free(pd);
    free(pl);
    free(npd);
}

fm_db *fm_db_parse(fm_bytes game_db, int *err)
{
    fm_rd rd = { game_db.p, game_db.n, 0, 0 };
    ctx c;
    fm_db *db = calloc(1, sizeof *db);
    fm_block *blk;
    size_t k;

    memset(&c, 0, sizeof c);
    c.r = &rd;
    c.db = db;
    /* Chaque caractère recopié consomme au moins 2 octets du fichier : l'arène ne déborde pas. */
    c.arena.cap = game_db.n / 2 + 1;
    blk = malloc(sizeof *blk + c.arena.cap * sizeof(uint16_t));
    if (!db || !blk) {
        free(db);
        free(blk);
        *err = FM_ERR_IO;
        return NULL;
    }
    blk->next = NULL;
    c.arena.buf = blk->data;
    db->priv = blk;
    parse(&c);
    for (k = 0; k < 3; k++)
        free(c.names[k]);
    free(c.teams);
    free(c.stadiums);
    free(c.person_map);
    free(c.links);
    if (rd.err) {
        fm_db_free(db);
        *err = FM_ERR_FORMAT;
        return NULL;
    }
    *err = FM_OK;
    return db;
}

fm_db *fm_db_open(const char *path, int *err)
{
    fm_bytes save, game_db, info;
    fm_db *db = NULL;

    *err = fm_map(path, &save);
    if (*err)
        return NULL;
    *err = fm_container_find(save, "game_db.dat", &game_db);
    if (*err == FM_OK)
        db = fm_db_parse(game_db, err);
    /* SPEC 3.12 : identifiant de la partie, uint32 à 0x101 de game_info.dat */
    if (db && fm_container_find(save, "game_info.dat", &info) == FM_OK && info.n >= 0x105)
        db->game_id = (uint32_t)info.p[0x101] | (uint32_t)info.p[0x102] << 8 | (uint32_t)info.p[0x103] << 16 |
                      (uint32_t)info.p[0x104] << 24;
    fm_unmap(&save);
    return db;
}

void fm_db_free(fm_db *db)
{
    fm_block *b, *next;

    if (!db)
        return;
    free(db->people);
    free(db->clubs);
    free(db->nations);
    free(db->currencies);
    for (b = db->priv; b; b = next) {
        next = b->next;
        free(b);
    }
    free(db);
}
