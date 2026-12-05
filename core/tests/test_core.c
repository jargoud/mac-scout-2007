/* Tests du cœur sur les fichiers de references/ (valeurs attendues relevées dans le jeu). */
#include "../fmcore.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static int failures, checks;

#define CHECK(cond)                                                        \
    do {                                                                   \
        checks++;                                                          \
        if (!(cond)) {                                                     \
            failures++;                                                    \
            fprintf(stderr, "ÉCHEC %s:%d : %s\n", __FILE__, __LINE__, #cond); \
        }                                                                  \
    } while (0)

static char refdir[1024];

static const char *ref(const char *rel)
{
    static char path[2048];
    snprintf(path, sizeof path, "%s/%s", refdir, rel);
    return path;
}

static void test_container(void)
{
    static const uint8_t db_magic[8] = { 0x02, 0x01, 't', 'a', 'd', '.', 0x30, 0x04 };
    fm_bytes save, db, cut;

    CHECK(fm_map(ref("Sauvegardes/Espagne.fm"), &save) == FM_OK);
    if (!save.p)
        return;
    CHECK(save.n == 86084862);

    CHECK(fm_container_find(save, "game_db.dat", &db) == FM_OK);
    CHECK(db.n == 20803287);
    CHECK(db.n >= 8 && memcmp(db.p, db_magic, 8) == 0); /* version 0x0430 */

    /* game_db.dat tronqué (en-tête, milieu des clubs, des personnes, avant-dernier octet) : rejeté */
    {
        static const size_t cuts[] = { 7, 5000, 9810381, 20718100 };
        size_t i;
        int err;
        for (i = 0; i < sizeof cuts / sizeof cuts[0]; i++) {
            fm_bytes t = { db.p, cuts[i] };
            fm_db *d = fm_db_parse(t, &err);
            CHECK(d == NULL && err == FM_ERR_FORMAT);
            fm_db_free(d);
        }
    }

    CHECK(fm_container_find(save, "absent.dat", &db) == FM_ERR_NOTFOUND);

    /* Sauvegarde tronquée au milieu de game_db.dat : erreur, pas de débordement */
    cut.p = save.p;
    cut.n = 9093020 + 1000;
    CHECK(fm_container_find(cut, "game_db.dat", &db) == FM_ERR_FORMAT);

    /* Mauvais en-tête */
    cut.p = save.p + 1;
    cut.n = save.n - 1;
    CHECK(fm_container_find(cut, "game_db.dat", &db) == FM_ERR_FORMAT);

    CHECK(fm_map(ref("absent.fm"), &cut) == FM_ERR_IO);
    fm_unmap(&save);
}

/* Compare une fm_str à une chaîne UTF-8 (plan multilingue de base). */
static int str_eq(fm_str s, const char *utf8)
{
    const unsigned char *u = (const unsigned char *)utf8;
    uint32_t i = 0;

    while (*u) {
        unsigned c = *u++;
        if (c >= 0xE0) {
            c = (c & 0x0F) << 12 | (u[0] & 0x3F) << 6 | (u[1] & 0x3F);
            u += 2;
        } else if (c >= 0xC0) {
            c = (c & 0x1F) << 6 | (*u++ & 0x3F);
        }
        if (i >= s.n || s.s[i++] != c)
            return 0;
    }
    return i == s.n;
}

static int date_eq(fm_date d, int day, int month, int year)
{
    return d.day == day && d.month == month && d.year == year;
}

static const fm_person *person_by_uid(const fm_db *db, uint32_t uid)
{
    size_t i;
    for (i = 0; i < db->n_people; i++)
        if (db->people[i].uid == uid)
            return &db->people[i];
    return NULL;
}

static const fm_club *club_by_uid(const fm_db *db, uint32_t uid)
{
    size_t i;
    for (i = 0; i < db->n_clubs; i++)
        if (db->clubs[i].uid == uid)
            return &db->clubs[i];
    return NULL;
}

static void test_gamedb(void)
{
    static const uint8_t rico_pd[8] = { 8, 11, 8, 9, 6, 6, 6, 4 };
    static const uint8_t human_npd[40] = { /* ordre de lecture du fichier (SPEC 3.8) */
        10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 49, 10, 10, 10, 10, 10, 10,
        10, 10, 10, 10, 10, 10, 10, 58, 77, 74, 67, 66, 10, 73, 73, 64, 58, 69, 75, 73
    };
    int err, k;
    size_t i, players = 0, staff = 0;
    fm_db *db = fm_db_open(ref("Sauvegardes/Espagne.fm"), &err);
    const fm_person *rico, *human;
    const fm_club *merida;

    CHECK(db != NULL && err == FM_OK);
    if (!db)
        return;

    /* Espagne.fm : date, comptes */
    CHECK(date_eq(db->game_date, 31, 10, 2007));
    for (i = 0; i < db->n_people; i++) {
        players += db->people[i].is_player;
        staff += db->people[i].is_staff;
    }
    CHECK(players == 14893);
    CHECK(db->n_clubs == 2917);
    CHECK(db->n_nations == 230);
    CHECK(db->n_currencies == 97);

    /* Euro (SPEC 3.10, index 27) */
    CHECK(db->n_currencies > 27 && db->currencies[27].rate > 1.4499f && db->currencies[27].rate < 1.4501f);
    CHECK(db->n_currencies > 27 && str_eq(db->currencies[27].symbol, "€"));

    /* Rico Aalbers */
    rico = person_by_uid(db, 37002936);
    CHECK(rico != NULL);
    if (rico) {
        CHECK(rico->type == 2 && rico->is_player && !rico->is_staff);
        CHECK(str_eq(rico->first, "Rico") && str_eq(rico->last, "Aalbers") && rico->common.n == 0);
        CHECK(rico->player.ca == 72 && rico->player.pa == 94);
        CHECK(rico->player.rep_home == 2667 && rico->player.rep_current == 2667 && rico->player.rep_world == 1235);
        CHECK(date_eq(rico->birth, 10, 11, 1989));
        CHECK(rico->height == 180 && rico->weight == 80);
        CHECK(rico->value == 18359 && rico->sale_value == 17105 && rico->wage == 123);
        CHECK(date_eq(rico->contract_end, 30, 6, 2009) && date_eq(rico->contract_start, 3, 7, 2007));
        CHECK(rico->contract_type == 0 && rico->squad_status == 3);
        CHECK(rico->nation == 158 && rico->job == 1);
        CHECK(rico->club >= 0 && rico->club == rico->employer_club);
        CHECK(rico->club == 389 && str_eq(db->clubs[389].name, "NEC Nijmegen") && str_eq(db->clubs[389].short_name, "NEC"));
        CHECK(memcmp(rico->personality, rico_pd, 8) == 0);
        CHECK(rico->attr[0x4C - 0x1E] == 65); /* agilité : 13 affiché dans le jeu */
        CHECK(rico->pos[FM_POS_GK] == 20);
        for (k = 1; k < FM_POS_COUNT; k++)
            CHECK(rico->pos[k] == 1);
    }

    /* U.D. Mérida */
    merida = club_by_uid(db, 4212284);
    CHECK(merida != NULL);
    if (merida) {
        CHECK(merida == &db->clubs[2059]);
        CHECK(str_eq(merida->name, "U.D. Mérida") && str_eq(merida->short_name, "Mérida"));
        CHECK(merida->nation == 170 && merida->founded == 1990 && merida->status == 1);
        CHECK(merida->reputation == 3731);
        CHECK(merida->att_min == 150 && merida->att_max == 5000 && merida->att_avg == 275);
        CHECK(merida->training == 12 && merida->youth == 7);
        CHECK(merida->has_finances && merida->balance == 216044);
        CHECK(merida->transfer_budget == 0 && merida->transfer_remaining == 654057);
        CHECK(merida->wage_budget == 35448 && merida->youth_grant == 1226 && merida->reinvest_pct == 95);
        CHECK(merida->capacity == 14600 && merida->seats == 14600);
        /* Capture 26 : 3 favoris, rivaux acharnés Imperio et Badajoz, autre rival Extremadura */
        CHECK(merida->n_favoured == 3 && merida->n_fierce_rivals == 2 && merida->n_rivals == 1);
        if (merida->n_favoured == 3 && merida->favoured[0] >= 0)
            CHECK(str_eq(db->people[merida->favoured[0]].first, "Carlos") && str_eq(db->people[merida->favoured[0]].last, "Albiol"));
        if (merida->n_rivals == 1)
            CHECK(str_eq(db->clubs[merida->rivals[0]].short_name, "Extremadura"));
        /* Capture 27 : maillot domicile blanc, extérieur rouge (RGB555) */
        CHECK(merida->n_kits == 2 && merida->kits[0].c2 == 0x7FFF && merida->kits[1].c2 == 0x5800);
        /* Capture 26-27 : âge moyen 23,6 (équipe première, âges entiers) ; masse salariale 49 490 €
         * (joueurs employés par le club, somme en livres puis conversion) */
        {
            int n = 0, ages = 0;
            int64_t wages = 0;
            for (i = 0; i < db->n_people; i++) {
                const fm_person *p = &db->people[i];
                if (!p->is_player || p->employer_club != 2059)
                    continue;
                wages += p->wage;
                if (p->first_team) {
                    n++;
                    ages += 2007 - p->birth.year - (p->birth.month > 10 || (p->birth.month == 10 && p->birth.day > 31));
                }
            }
            CHECK(n == 22 && ages * 10 / n == 236);
            CHECK(fm_money(wages, db->currencies[27].rate) == 49490);
        }
    }

    /* SPEC A.7.2 : contrats futurs conclus avec un autre club (8 dans Espagne.fm) */
    {
        const fm_person *jonas = person_by_uid(db, 8107649);
        size_t n = 0;
        for (i = 0; i < db->n_people; i++) {
            const fm_person *p = &db->people[i];
            CHECK(p->future_club >= -1 && p->future_club < (int32_t)db->n_clubs && (p->future_club < 0 || p->future_club != p->club));
            n += p->future_club >= 0;
        }
        CHECK(n == 8);
        if (rico)
            CHECK(rico->future_club == -1);
        /* Jonas Abrahamsson : Halmstad BK (contrat jusqu'au 30.11.2007) -> U.D. Mérida */
        CHECK(jonas != NULL);
        if (jonas) {
            CHECK(jonas->club == 743 && date_eq(jonas->contract_end, 30, 11, 2007));
            CHECK(jonas->future_club == 2059 && jonas->future_contract_type == 0 && jonas->future_wage == 237);
            CHECK(date_eq(jonas->future_start, 1, 7, 2007));
        }
    }

    /* SPEC A.11 : statut de transfert (0x15), offres en cours (0x30), nationalités et UE (0x44) */
    {
        size_t tr4 = 0, tr6 = 0, tr5 = 0, tr12 = 0, tr0 = 0, offers = 0, eu = 0;
        const fm_person *boeckx = NULL, *bandiera = NULL;
        for (i = 0; i < db->n_people; i++) {
            const fm_person *p = &db->people[i];
            if (p->is_player && p->club >= 0) {
                tr4 += p->transfer_flags == 4;
                tr6 += p->transfer_flags == 6;
                tr5 += p->transfer_flags == 5;
                tr12 += p->transfer_flags == 12;
                tr0 += p->transfer_flags == 0;
            }
            offers += p->offers > 0;
            if (str_eq(p->first, "Ludovic") && str_eq(p->last, "Boeckx"))
                boeckx = p;
            if (str_eq(p->first, "Jacopo") && str_eq(p->last, "Bandiera"))
                bandiera = p;
        }
        CHECK(tr4 == 13745 && tr6 == 408 && tr5 == 96 && tr12 == 24 && tr0 == 7);
        CHECK(offers == 34);
        for (i = 0; i < db->n_nations; i++)
            eu += db->nations[i].eu == 2;
        CHECK(eu == 47 && db->nations[170].eu == 2);
        /* Boeckx : belge, aussi espagnol ; Bandiera : liechtensteinois, aussi italien via (2, 8, c) */
        CHECK(boeckx && boeckx->transfer_flags == 0 && boeckx->is_eu && boeckx->n_other_nations == 1 && boeckx->other_nations[0] == 170);
        CHECK(bandiera && bandiera->is_eu && bandiera->n_other_nations == 1 && str_eq(db->nations[bandiera->other_nations[0]].name, "Italie"));
    }

    /* Manager humain de la sauvegarde de référence (UID 2000000002) */
    human = person_by_uid(db, 2000000002u);
    CHECK(human != NULL);
    if (human) {
        CHECK(human->type == 9 && human->is_staff && !human->is_player);
        CHECK(human->staff.ca == 152 && human->staff.pa == 200);
        CHECK(human->job == 16 && human->club == 2059 && human->employer_club == 2059);
        CHECK(human->wage == 756);
        for (k = 0; k < 40; k++) {
            static const uint8_t map[40] = {
                0x0E, 0x0F, 0x10, 0x11, 0x12, 0x13, 0x14, 0x15, 0x16, 0x17, 0x18, 0x19, 0x1A, 0x1B,
                0x1C, 0x1D, 0x1E, 0x1F, 0x20, 0x22, 0x24, 0x25, 0x27, 0x26, 0x28, 0x29, 0x21, 0x23,
                0x2A, 0x2B, 0x2C, 0x2D, 0x2E, 0x2F, 0x30, 0x31, 0x32, 0x33, 0x35, 0x34
            };
            CHECK(human->staff_attr[map[k] - 0x0E] == human_npd[k]);
        }
        if (merida)
            CHECK(merida->manager >= 0 && &db->people[merida->manager] == human);
    }
    printf("game_db : %zu personnes gardées (%zu joueurs, %zu staff)\n", db->n_people, players, staff);
    fm_db_free(db);
}

static const fm_nation *nation_by_uid(const fm_db *db, uint32_t uid)
{
    size_t i;
    for (i = 0; i < db->n_nations; i++)
        if (db->nations[i].uid == uid)
            return &db->nations[i];
    return NULL;
}

static void test_langdb(void)
{
    int err;
    fm_db *db = fm_db_open(ref("Sauvegardes/Espagne.fm"), &err);
    const fm_nation *alg;
    const fm_club *merida;

    CHECK(db != NULL);
    if (!db)
        return;
    CHECK(fm_langdb_apply(db, ref("absent.dat"), FM_LANG_FRENCH) == FM_ERR_IO);

    /* Français (langue 10) : nation 5 = « Algérie / ALG / Algérien » */
    CHECK(fm_langdb_apply(db, ref("lang_db.dat"), FM_LANG_FRENCH) == FM_OK);
    alg = nation_by_uid(db, 5);
    CHECK(alg != NULL);
    if (alg)
        CHECK(str_eq(alg->name, "Algérie") && str_eq(alg->code, "ALG") && str_eq(alg->adjective, "Algérien"));
    merida = club_by_uid(db, 4212284);
    CHECK(merida && str_eq(merida->name, "U.D. Mérida") && str_eq(merida->short_name, "Mérida"));
    CHECK(str_eq(db->nations[170].name, "Espagne"));
    fm_db_free(db);

    /* Langue absente du fichier : repli sur l'anglais */
    db = fm_db_open(ref("Sauvegardes/Espagne.fm"), &err);
    if (!db)
        return;
    CHECK(fm_langdb_apply(db, ref("lang_db.dat"), 999) == FM_OK);
    alg = nation_by_uid(db, 5);
    CHECK(alg && str_eq(alg->name, "Algeria") && str_eq(alg->adjective, "Algerian"));
    fm_db_free(db);
}

/* Valeur affichée au centième (SPEC 3.7) */
static long cents(double v)
{
    return (long)(v * 100 + (v >= 0 ? 0.5 : -0.5));
}

static void test_ratings(void)
{
    static const long rico_gen[FM_RT_COUNT] = { 5349, 3992, 3915, 3762, 3586, 3508, 3268, 3010, 3247, 3378, 3596 };
    static const long human_st[FM_ST_COUNT] = { 6815, 6698, 6652, 5817, 2003, 4012 };
    static const uint8_t human_stars[FM_STAR_COUNT] = { 3, 3, 3, 4, 4, 3, 4, 4, 4 };
    static const struct { int pos; long cents; } rico_pos[] = {
        { FM_POS_DL, 1881 }, { FM_POS_DC, 1957 }, { FM_POS_WBL, 1793 }, { FM_POS_DM, 1754 },
        { FM_POS_MC, 1634 }, { FM_POS_ML, 1623 }, { FM_POS_AMC, 1505 }, { FM_POS_ST, 1689 }
    };
    fm_rtn def, file, back;
    double g[FM_RT_COUNT], st[FM_ST_COUNT];
    uint8_t stars[FM_STAR_COUNT];
    int err, k;
    size_t i;
    fm_db *db = fm_db_open(ref("Sauvegardes/Espagne.fm"), &err);
    const fm_person *rico, *human;

    CHECK(db != NULL);
    if (!db)
        return;
    rico = person_by_uid(db, 37002936);
    human = person_by_uid(db, 2000000002u);
    fm_rtn_defaults(&def);

    /* Rico : 11 notes générales et notes par poste (poids par défaut) */
    if (rico) {
        fm_player_ratings(rico, &def, g);
        for (k = 0; k < FM_RT_COUNT; k++)
            CHECK(cents(g[k]) == rico_gen[k]);
        for (i = 0; i < sizeof rico_pos / sizeof rico_pos[0]; i++) {
            int pos = rico_pos[i].pos;
            CHECK(cents(fm_position_rating(g[fm_pos_rating_row[pos]], rico->pos[pos])) == rico_pos[i].cents);
        }
        CHECK(cents(fm_position_rating(g[FM_RT_TS], rico->pos[FM_POS_ST])) == 1798);
        CHECK(cents(fm_position_rating(g[FM_RT_GK], rico->pos[FM_POS_GK])) == 5349);
    }

    /* Genie's.rtn = défauts avec WB et DM intervertis ; enregistrement puis relecture identiques */
    CHECK(fm_rtn_load(&file, ref("../../Ratings/Genie's.rtn")) == FM_OK);
    CHECK(memcmp(file.w[FM_RT_WB], def.w[FM_RT_DM], 64) == 0 && memcmp(file.w[FM_RT_DM], def.w[FM_RT_WB], 64) == 0);
    for (k = 0; k < FM_RT_COUNT; k++)
        if (k != FM_RT_WB && k != FM_RT_DM)
            CHECK(memcmp(file.w[k], def.w[k], 64) == 0);
    CHECK(fm_rtn_save(&file, "tests/tmp.rtn") == FM_OK);
    CHECK(fm_rtn_load(&back, "tests/tmp.rtn") == FM_OK && memcmp(&back, &file, sizeof back) == 0);
    remove("tests/tmp.rtn");
    CHECK(fm_rtn_load(&back, ref("shortlist.slf")) == FM_ERR_FORMAT);

    /* Manager humain : 6 notes staff et 9 étoiles */
    if (human) {
        fm_person tmp;
        fm_staff_ratings(human, st);
        for (k = 0; k < FM_ST_COUNT; k++)
            CHECK(cents(st[k]) == human_st[k]);
        fm_staff_stars(human, stars);
        CHECK(memcmp(stars, human_stars, FM_STAR_COUNT) == 0);
        /* Arrondi des demis vers le haut : condition physique 50/100 = 10, 0,25 × 10 = 2,5 → 3 */
        tmp = *human;
        tmp.staff_attr[0x32 - 0x0E] = 50;
        fm_staff_stars(&tmp, stars);
        CHECK(stars[FM_STAR_STRENGTH] == 3);
        /* Physio de métier : pas de × 0,9 */
        tmp = *human;
        tmp.job = 12;
        fm_staff_ratings(&tmp, st);
        CHECK(cents(st[FM_ST_PHYSIO]) == 2226);
    }
    fm_db_free(db);
}

static void test_shortlist_money(void)
{
    uint32_t *uids = NULL, *back = NULL;
    size_t n = 0, nb = 0, i, found = 0;
    int err;
    fm_db *db;
    fm_bytes orig, copy;
    static const uint16_t jdjd[] = { 'j', 'd', 'j', 'd' }; /* nom contenu dans references/shortlist.slf */

    /* shortlist.slf : 1 224 UID, dont 1 222 joueurs présents dans Espagne.fm */
    CHECK(fm_slf_load(ref("shortlist.slf"), &uids, &n) == FM_OK && n == 1224);
    db = fm_db_open(ref("Sauvegardes/Espagne.fm"), &err);
    if (db && uids) {
        for (i = 0; i < n; i++) {
            const fm_person *p = person_by_uid(db, uids[i]);
            found += p && p->is_player;
        }
        CHECK(found == 1222);
    }
    /* Enregistrement : identique octet pour octet au fichier d'origine */
    /* Identifiant de la partie (game_info.dat), repris dans l'en-tête des shortlists du jeu */
    CHECK(db && db->game_id == 0x008BA8C2u);
    CHECK(fm_slf_save("tests/tmp.slf", 0x008BA8C2u, jdjd, 4, uids, n) == FM_OK);
    CHECK(fm_slf_load("tests/tmp.slf", &back, &nb) == FM_OK && nb == n && memcmp(back, uids, n * 4) == 0);
    if (fm_map(ref("shortlist.slf"), &orig) == FM_OK) {
        if (fm_map("tests/tmp.slf", &copy) == FM_OK) {
            CHECK(copy.n == orig.n && memcmp(copy.p, orig.p, orig.n) == 0);
            fm_unmap(&copy);
        }
        fm_unmap(&orig);
    }
    remove("tests/tmp.slf");
    free(uids);
    free(back);
    CHECK(fm_slf_load(ref("lang_db.dat"), &uids, &n) == FM_ERR_FORMAT);
    free(uids);
    /* Nom de longueur quelconque : le nombre de joueurs suit le nom */
    {
        static const uint16_t dd[] = { 'd', 'd' };
        static const uint32_t two[] = { 7, 0xFFFFFFFFu };
        CHECK(fm_slf_save("tests/tmp.slf", 0, dd, 2, two, 2) == FM_OK);
        CHECK(fm_slf_load("tests/tmp.slf", &uids, &n) == FM_OK && n == 2 && uids[0] == 7 && uids[1] == 0xFFFFFFFFu);
        free(uids);
        CHECK(fm_slf_save("tests/tmp.slf", 0, NULL, 0, two, 0) == FM_OK);
        CHECK(fm_slf_load("tests/tmp.slf", &uids, &n) == FM_OK && n == 0);
        free(uids);
        remove("tests/tmp.slf");
    }

    /* Montants (SPEC 3.10), euro de la sauvegarde */
    if (db) {
        float eur = db->currencies[27].rate;
        const fm_club *m = club_by_uid(db, 4212284);
        CHECK(fm_money(18359, eur) == 26620);
        CHECK(fm_money(17105, eur) == 24800);
        CHECK(fm_money(123, eur) == 180);
        if (m) {
            CHECK(fm_money(m->balance, eur) == 313260);
            CHECK(fm_money(m->transfer_remaining, eur) == 948380);
            CHECK(fm_money(m->wage_budget, eur) == 51400);
        }
    }
    fm_db_free(db);
}

int main(int argc, char **argv)
{
    snprintf(refdir, sizeof refdir, "%s", argc > 1 ? argv[1] : "../references");
    test_container();
    test_gamedb();
    test_langdb();
    test_ratings();
    test_shortlist_money();
    printf("%d/%d vérifications réussies\n", checks - failures, checks);
    return failures != 0;
}
