/* Notes des joueurs (SPEC 3.7), du staff (SPEC 3.8) et étoiles d'entraînement (SPEC 3.11). */
#include "fmcore.h"

#include <math.h>
#include <stdlib.h>
#include <stdio.h>
#include <string.h>

/* ---- Joueurs ---- */

/* SPEC 3.7 : poids codés en dur = Genie's.rtn, lignes WB et DM interverties (vérifié sur Rico, 12/11) */
static const int8_t default_rtn[FM_RT_COUNT][64] = {
    /* GK */ { 98, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 5, 0, 0, 0, 10, 5, 20, 20, 10, 10, 0, 20, 10, -5, 0, 10, 10, 0, 80, 5, 0, 5, 10, 10, -5, 80, 5, 0, 0, 10, 0, 50, 20, 50, -20, 100, 10, 50, 100, 20, -10, 10, 5, 10, -5, 5, 5, 5, 5, 5 },
    /* SW */ { 102, 0, 0, 0, 0, 0, 20, 10, 100, 10, 0, 100, 10, 5, 100, 10, 5, 5, 20, 20, 40, 40, 60, 10, 10, 20, 10, -25, 0, 10, 10, 10, 100, 40, 20, 30, 10, 20, -5, 100, 5, 20, 10, 80, 5, 0, 0, 0, 0, 0, 0, 5, 5, 0, 0, 0, 5, 10, -5, 5, 5, 5, 5, 5 },
    /* CB */ { 100, 0, 0, 0, 0, 0, 20, 10, 100, 10, 0, 80, 20, 5, 100, 10, 5, 5, 20, 20, 40, 20, 40, 10, 10, 20, 10, -20, 0, 10, 10, 10, 80, 40, 20, 40, 10, 20, -5, 100, 5, 30, 10, 60, 5, 0, 0, 0, 0, 0, 0, 5, 5, 0, 0, 0, 5, 10, -5, 5, 5, 5, 5, 5 },
    /* FB */ { 104, 0, 10, 30, 20, 0, 20, 10, 60, 10, 10, 60, 30, 5, 100, 20, 5, 5, 15, 80, 20, 10, 30, 10, 10, 20, 10, -10, 5, 10, 10, 20, 100, 20, 20, 60, 10, 20, -5, 60, 5, 80, 60, 40, 5, 0, 0, 0, 0, 0, 0, 5, 5, 0, 0, 0, 5, 10, -5, 5, 5, 5, 5, 5 },
    /* WB */ { 105, 0, 10, 60, 40, 10, 20, 10, 40, 20, 10, 60, 40, 5, 100, 40, 5, 5, 10, 80, 10, 10, 20, 10, 20, 20, 10, -10, 10, 10, 10, 20, 100, 20, 40, 80, 10, 20, -5, 20, 5, 100, 80, 40, 5, 0, 0, 0, 0, 0, 0, 5, 5, 0, 0, 0, 5, 10, -5, 5, 5, 5, 5, 5 },
    /* DM */ { 102, 0, 10, 30, 20, 10, 30, 10, 40, 20, 5, 60, 40, 5, 100, 30, 5, 5, 40, 40, 20, 10, 20, 10, 20, 20, 10, -10, 10, 10, 10, 30, 80, 40, 80, 40, 10, 10, -5, 40, 5, 40, 60, 40, 5, 0, 0, 0, 0, 0, 0, 5, 5, 0, 0, 0, 5, 10, -5, 5, 5, 5, 5, 5 },
    /* M  */ { 103, 0, 10, 40, 50, 20, 30, 10, 30, 20, 5, 40, 70, 5, 60, 50, 5, 5, 30, 40, 10, 10, 10, 10, 60, 30, 10, -5, 10, 10, 10, 40, 40, 50, 50, 50, 10, 10, -5, 40, 5, 40, 60, 30, 5, 0, 0, 0, 0, 0, 0, 5, 5, 0, 0, 0, 5, 10, -5, 5, 5, 5, 5, 5 },
    /* AM */ { 102, 0, 10, 60, 80, 40, 30, 10, 20, 20, 5, 10, 100, 5, 10, 80, 5, 5, 10, 30, 10, 10, 10, 10, 100, 40, 10, -5, 20, 10, 10, 60, 20, 60, 20, 60, 10, 10, -5, 20, 5, 60, 60, 20, 5, 0, 0, 0, 0, 0, 0, 5, 5, 0, 0, 0, 5, 10, -5, 5, 5, 5, 5, 5 },
    /* W  */ { 102, 0, 10, 100, 100, 60, 30, 10, 20, 20, 5, 10, 60, 5, 10, 80, 5, 5, 10, 20, 10, 10, 10, 10, 60, 20, 10, -5, 10, 20, 10, 60, 20, 30, 30, 80, 20, 10, -5, 20, 5, 100, 60, 20, 5, 0, 0, 0, 0, 0, 0, 5, 5, 0, 0, 0, 5, 10, -5, 5, 5, 5, 5, 5 },
    /* FS */ { 100, 0, 10, 10, 80, 100, 40, 10, 40, 20, 0, 0, 40, 5, 0, 80, 5, 5, 10, 10, 10, 10, 10, 10, 40, 10, 10, -5, 10, 10, 10, 80, 10, 10, 10, 100, 40, 10, -5, 20, 5, 100, 40, 20, 5, 0, 0, 0, 0, 0, 0, 5, 5, 0, 0, 0, 5, 10, -5, 5, 5, 5, 5, 5 },
    /* TS */ { 101, 0, 0, 10, 60, 80, 30, 10, 100, 20, 0, 0, 40, 5, 0, 40, 5, 5, 20, 10, 20, 10, 10, 10, 20, 10, 10, -5, 10, 10, 10, 80, 20, 10, 10, 40, 20, 20, -5, 100, 5, 40, 20, 80, 5, 0, 0, 0, 0, 0, 0, 5, 5, 0, 0, 0, 5, 10, -5, 5, 5, 5, 5, 5 },
};

/* Source des colonnes 2 à 63 du .rtn : offset objet PlayingData (0x1E-0x53) ou 0x80 + trait PersonData */
#define TRAIT(i) (0x80 + (i))
static const uint8_t rtn_src[62] = {
    0x39, 0x1E, 0x1F, 0x20, 0x34, 0x41, 0x21, 0x22, 0x3C, 0x23, 0x25, 0x26, 0x27, 0x35, /* 14 techniques */
    0x36, 0x37,                                                                         /* pieds */
    0x4B, 0x2F, 0x49, 0x52, 0x53, 0x4A, 0x28, 0x30, 0x51, 0x47, 0x38, 0x4D, 0x46, 0x24,
    0x32, 0x3A, 0x3B,                                                                   /* 17 mentaux */
    0x40, 0x4C, 0x48, 0x4E, 0x45, 0x50, 0x44, 0x43, 0x42, 0x4F,                         /* 10 physiques */
    0x2A, 0x2B, 0x2C, 0x3D, 0x29, 0x2D, 0x31, 0x33, 0x3E, 0x3F, 0x2E,                   /* 11 gardien */
    /* traits : adaptabilité, ambition, controverse, loyauté, pression, professionnalisme, fair-play, tempérament */
    TRAIT(0), TRAIT(1), TRAIT(7), TRAIT(2), TRAIT(3), TRAIT(4), TRAIT(5), TRAIT(6)
};

/* SPEC 3.7 : attributs négatifs (agressivité « dirtiness », fragilité, excentricité, tendance à boxer, controverse) */
static int negative(uint8_t src)
{
    return src == 0x47 || src == 0x4E || src == 0x3D || src == 0x3F || src == TRAIT(7);
}

void fm_rtn_defaults(fm_rtn *rtn)
{
    memcpy(rtn->w, default_rtn, sizeof rtn->w);
}

/* SPEC 3.2 / 3.7 : "ntr." uint16 1, puis 11 lignes de 64 octets signés */
int fm_rtn_load(fm_rtn *rtn, const char *path)
{
    uint8_t buf[6 + sizeof rtn->w];
    FILE *f = fopen(path, "rb");
    size_t n;

    if (!f)
        return FM_ERR_IO;
    n = fread(buf, 1, sizeof buf, f);
    fclose(f);
    if (n != sizeof buf || memcmp(buf, "ntr.", 4) != 0 || buf[4] != 1 || buf[5] != 0)
        return FM_ERR_FORMAT;
    memcpy(rtn->w, buf + 6, sizeof rtn->w);
    return FM_OK;
}

int fm_rtn_save(const fm_rtn *rtn, const char *path)
{
    static const uint8_t head[6] = { 'n', 't', 'r', '.', 1, 0 };
    FILE *f = fopen(path, "wb");
    int ok;

    if (!f)
        return FM_ERR_IO;
    ok = fwrite(head, 1, 6, f) == 6 && fwrite(rtn->w, 1, sizeof rtn->w, f) == sizeof rtn->w;
    return fclose(f) == 0 && ok ? FM_OK : FM_ERR_IO;
}

/* Attribut sur 100 ramené sur 20 (arrondi ; v / 5 n'a jamais de demi) */
static int to20(uint8_t v)
{
    return (v + 2) / 5;
}

void fm_player_ratings(const fm_person *p, const fm_rtn *rtn, double out[FM_RT_COUNT])
{
    int row, c;

    for (row = 0; row < FM_RT_COUNT; row++) {
        const int8_t *w = rtn->w[row];
        double num, den;

        /* SPEC 3.7 : niveau actuel, CA / 1000 × 10 × poids ; son poids compte ×10 au dénominateur */
        num = p->player.ca / 1000.0 * 10 * w[1];
        den = 10.0 * abs(w[1]);
        for (c = 0; c < 62; c++) {
            uint8_t src = rtn_src[c];
            int v = src >= 0x80 ? p->personality[src - 0x80] : to20(p->attr[src - 0x1E]);
            /* SPEC 3.7 : terme = v / 100 × poids ; négatifs : −(21 − v) / 100 × poids */
            num += (negative(src) ? -(21 - v) : v) / 100.0 * w[c + 2];
            den += abs(w[c + 2]);
        }
        /* SPEC 3.7 : note = 5 × Weight × Σ termes / Σ |poids| */
        out[row] = den ? 5.0 * w[0] * num / den : 0;
    }
}

/* SPEC 3.7 : DL, DR → FB ; DC → CB ; WBL, WBR → WB ; DM → DM ; ML, MR, AML, AMR → W ; MC → M ; AMC → AM ; ST → FS (et TS) */
const int8_t fm_pos_rating_row[FM_POS_COUNT] = {
    FM_RT_GK, FM_RT_SW, -1, FM_RT_FB, FM_RT_CB, FM_RT_FB, FM_RT_DM, FM_RT_W,
    FM_RT_M, FM_RT_W, FM_RT_W, FM_RT_AM, FM_RT_W, FM_RT_FS, FM_RT_WB, FM_RT_WB
};

double fm_position_rating(double general, uint8_t familiarity)
{
    /* SPEC 3.7 : table de familiarité (1 → 0 … 20 → 1) */
    static const float f[21] = { 0, 0, 0.03f, 0.05f, 0.07f, 0.09f, 0.21f, 0.33f, 0.45f, 0.55f, 0.65f,
                                 0.75f, 0.8f, 0.85f, 0.9f, 0.96f, 0.97f, 0.98f, 0.99f, 0.995f, 1 };
    return general * (1 + f[familiarity <= 20 ? familiarity : 20]) / 2;
}

/* ---- Staff ---- */

/* Champ staff ramené sur 20 (SPEC 3.8 : 0x1B, 0x21, 0x23 et 0x2A à 0x35 sont sur 100) */
static int staff20(const fm_person *p, uint8_t off)
{
    uint8_t v = p->staff_attr[off - 0x0E];
    return off == 0x1B || off == 0x21 || off == 0x23 || off >= 0x2A ? to20(v) : v;
}

typedef struct {
    uint8_t src; /* offset NonPlayingData, ou TRAIT(i) */
    uint8_t w;
} sw_t;

/* SPEC 3.8 : poids par métier ; 0 termine la liste */
static const struct {
    int cst;
    double mult;
    uint8_t job; /* code du poste qui évite le × 0,9 ; 0 : pas de règle */
    sw_t w[20];
} staff_w[FM_ST_COUNT] = {
    [FM_ST_MANAGER] = { 755, 1, 0, { { 0x12, 20 }, { 0x1A, 20 }, { 0x1B, 10 }, { 0x23, 40 }, { 0x2A, 80 }, { 0x2B, 80 },
        { 0x2C, 100 }, { 0x2D, 20 }, { 0x2F, 100 }, { 0x30, 40 }, { 0x31, 40 }, { 0x32, 40 }, { 0x33, 50 },
        { 0x34, 40 }, { 0x35, 40 }, { TRAIT(0), 10 }, { TRAIT(1), 20 }, { TRAIT(4), 5 } } },
    [FM_ST_ASSISTANT] = { 960, 1, 0, { { 0x12, 40 }, { 0x1A, 40 }, { 0x1B, 10 }, { 0x23, 60 }, { 0x2A, 80 }, { 0x2B, 80 },
        { 0x2C, 100 }, { 0x2D, 40 }, { 0x2F, 80 }, { 0x30, 60 }, { 0x31, 60 }, { 0x32, 60 }, { 0x33, 80 },
        { 0x34, 60 }, { 0x35, 60 }, { TRAIT(0), 20 }, { TRAIT(1), 10 }, { TRAIT(2), 10 }, { TRAIT(4), 10 } } },
    [FM_ST_COACH] = { 805, 1, 0, { { 0x12, 20 }, { 0x1A, 20 }, { 0x1B, 10 }, { 0x23, 100 }, { 0x2C, 10 }, { 0x2D, 20 },
        { 0x2F, 10 }, { 0x30, 100 }, { 0x31, 100 }, { 0x32, 100 }, { 0x33, 80 }, { 0x34, 100 }, { 0x35, 100 },
        { TRAIT(0), 20 }, { TRAIT(2), 5 }, { TRAIT(4), 10 } } },
    [FM_ST_SCOUT] = { 275, 0.90, 14, { { 0x2A, 100 }, { 0x2B, 100 }, { 0x2F, 40 },
        { TRAIT(0), 20 }, { TRAIT(2), 5 }, { TRAIT(4), 10 } } },
    [FM_ST_PHYSIO] = { 155, 0.92, 12, { { 0x12, 10 }, { 0x1A, 10 }, { 0x2E, 100 },
        { TRAIT(0), 20 }, { TRAIT(2), 5 }, { TRAIT(4), 10 } } },
    /* Interference (0x14) est inversé, traité à part */
    [FM_ST_CHAIRMAN] = { 460, 0.88, 4, { { 0x0F, 100 }, { 0x17, 100 }, { 0x19, 100 },
        { TRAIT(0), 10 }, { TRAIT(1), 40 }, { TRAIT(2), 20 }, { TRAIT(4), 20 }, { TRAIT(6), 10 } } },
};

void fm_staff_ratings(const fm_person *p, double out[FM_ST_COUNT])
{
    int k, i;

    for (k = 0; k < FM_ST_COUNT; k++) {
        double sum = 0;
        for (i = 0; staff_w[k].w[i].w; i++) {
            uint8_t src = staff_w[k].w[i].src;
            int v = src >= 0x80 ? p->personality[src - 0x80] : staff20(p, src);
            sum += v / 100.0 * staff_w[k].w[i].w;
        }
        if (k == FM_ST_CHAIRMAN) /* SPEC 3.8 : Interference, (21 − v) / 100 × 60 */
            sum += (21 - staff20(p, 0x14)) / 100.0 * 60;
        /* SPEC 3.8 : note = 500 × Σ / constante × multiplicateur fixe */
        out[k] = 500 * sum / staff_w[k].cst * staff_w[k].mult;
        /* SPEC 3.8 / A.7.5 : × 0,9 si le poste affiché n'est pas exactement ce métier */
        if (staff_w[k].job && p->job != staff_w[k].job)
            out[k] *= 0.9;
    }
}

void fm_staff_stars(const fm_person *p, uint8_t out[FM_STAR_COUNT])
{
    double fit = staff20(p, 0x32), gk = staff20(p, 0x23), tac = staff20(p, 0x34), tec = staff20(p, 0x35);
    double men = staff20(p, 0x33), def = staff20(p, 0x31), att = staff20(p, 0x30);
    double v[FM_STAR_COUNT];
    int k;

    /* SPEC 3.11 */
    v[FM_STAR_STRENGTH] = 0.25 * fit;
    v[FM_STAR_AEROBIC] = 0.25 * fit;
    v[FM_STAR_GOALKEEPING] = 0.25 * gk;
    v[FM_STAR_TACTICS] = 0.25 * tac;
    v[FM_STAR_BALL_CONTROL] = 0.20 * tec + 0.05 * men;
    v[FM_STAR_DEFENDING] = 0.20 * def + 0.05 * tac;
    v[FM_STAR_ATTACKING] = 0.20 * att + 0.05 * tac;
    v[FM_STAR_SHOOTING] = 0.20 * tec + 0.05 * att;
    v[FM_STAR_SET_PIECES] = 0.15 * tec + 0.05 * att + 0.05 * men;
    /* SPEC 3.11 : Round(x + 1e-9), donc les demis vont vers le haut ; 0 à 5 */
    for (k = 0; k < FM_STAR_COUNT; k++) {
        double s = floor(v[k] + 1e-9 + 0.5);
        out[k] = (uint8_t)(s < 0 ? 0 : s > 5 ? 5 : s);
    }
}
