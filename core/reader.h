/* Lecture séquentielle little-endian, octet par octet, avec contrôle de bornes.
 * Interne au cœur. Toute lecture hors limites positionne `err` (collant) et renvoie 0. */
#ifndef FM_READER_H
#define FM_READER_H

#include "fmcore.h"

#include <string.h>

typedef struct {
    const uint8_t *p;
    size_t n, pos;
    int err;
} fm_rd;

/* Zone de chaînes UTF-16 recopiées (alignées), détenue par la base. */
typedef struct {
    uint16_t *buf;
    size_t used, cap;
} fm_arena;

/* Blocs d'arène chaînés depuis fm_db.priv (game_db, puis chaque lang_db appliqué). */
typedef struct fm_block {
    struct fm_block *next;
    uint16_t data[];
} fm_block;

static inline int rd_need(fm_rd *r, size_t k)
{
    if (r->err || r->n - r->pos < k) {
        r->err = 1;
        r->pos = r->n;
        return 0;
    }
    return 1;
}

static inline void rd_skip(fm_rd *r, size_t k)
{
    if (rd_need(r, k))
        r->pos += k;
}

static inline uint8_t rd_u8(fm_rd *r)
{
    return rd_need(r, 1) ? r->p[r->pos++] : 0;
}

static inline int8_t rd_s8(fm_rd *r)
{
    return (int8_t)rd_u8(r);
}

static inline uint16_t rd_u16(fm_rd *r)
{
    uint16_t v;
    if (!rd_need(r, 2))
        return 0;
    v = (uint16_t)(r->p[r->pos] | r->p[r->pos + 1] << 8);
    r->pos += 2;
    return v;
}

static inline uint32_t rd_u32(fm_rd *r)
{
    uint32_t v;
    if (!rd_need(r, 4))
        return 0;
    v = (uint32_t)r->p[r->pos] | (uint32_t)r->p[r->pos + 1] << 8 |
        (uint32_t)r->p[r->pos + 2] << 16 | (uint32_t)r->p[r->pos + 3] << 24;
    r->pos += 4;
    return v;
}

static inline int32_t rd_s32(fm_rd *r)
{
    return (int32_t)rd_u32(r);
}

static inline float rd_f32(fm_rd *r)
{
    uint32_t v = rd_u32(r);
    float f;
    memcpy(&f, &v, sizeof f);
    return f;
}

/* SPEC A.1 : ARR8/16/32(k) = compteur puis n × k octets ignorés */
static inline void rd_skip_n(fm_rd *r, uint32_t n, size_t k)
{
    if (k && n > (r->n - r->pos) / k)
        r->err = 1, r->pos = r->n;
    else
        rd_skip(r, (size_t)n * k);
}
static inline void rd_arr8(fm_rd *r, size_t k) { rd_skip_n(r, rd_u8(r), k); }
static inline void rd_arr16(fm_rd *r, size_t k) { rd_skip_n(r, rd_u16(r), k); }
static inline void rd_arr32(fm_rd *r, size_t k) { rd_skip_n(r, rd_u32(r), k); }

/* SPEC A.1 : STR = s32 n ; si n > 0, n caractères UTF-16LE puis 0x0000 */
static inline uint32_t rd_str_len(fm_rd *r)
{
    int32_t n = rd_s32(r);
    if (n <= 0)
        return 0;
    if (r->n - r->pos < 2 || (size_t)n > (r->n - r->pos - 2) / 2) {
        r->err = 1;
        r->pos = r->n;
        return 0;
    }
    return (uint32_t)n;
}

static inline void rd_skip_str(fm_rd *r)
{
    uint32_t n = rd_str_len(r);
    if (n)
        rd_skip(r, 2 * (size_t)n + 2);
}

/* Lit une chaîne et la recopie dans l'arène (NULL : chaîne ignorée). */
static inline fm_str rd_str(fm_rd *r, fm_arena *a)
{
    fm_str s = { NULL, 0 };
    uint32_t i, n = rd_str_len(r);

    if (!n || r->err)
        return s;
    if (a && a->cap - a->used >= n) {
        s.s = a->buf + a->used;
        s.n = n;
        for (i = 0; i < n; i++)
            a->buf[a->used + i] = (uint16_t)(r->p[r->pos + 2 * i] | r->p[r->pos + 2 * i + 1] << 8);
        a->used += n;
    }
    rd_skip(r, 2 * (size_t)n + 2);
    return s;
}

#endif
