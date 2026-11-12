/* Lecture de lang_db.dat (SPEC 3.9) : noms traduits des clubs et des nations. */
#include "fmcore.h"
#include "reader.h"

#include <stdlib.h>
#include <string.h>

typedef struct {
    uint32_t uid, idx;
} uid_idx;

static int cmp_uid(const void *a, const void *b)
{
    uint32_t x = ((const uid_idx *)a)->uid, y = ((const uid_idx *)b)->uid;
    return (x > y) - (x < y);
}

/* Index trié UID -> rang, pour un tableau d'éléments dont l'UID est le premier champ */
static uid_idx *build_index(const void *items, size_t n, size_t stride)
{
    uid_idx *ix = malloc((n ? n : 1) * sizeof *ix);
    size_t i;

    if (!ix)
        return NULL;
    for (i = 0; i < n; i++) {
        memcpy(&ix[i].uid, (const uint8_t *)items + i * stride, sizeof(uint32_t));
        ix[i].idx = (uint32_t)i;
    }
    qsort(ix, n, sizeof *ix, cmp_uid);
    return ix;
}

static long find(const uid_idx *ix, size_t n, uint32_t uid)
{
    uid_idx key, *hit;
    key.uid = uid;
    hit = bsearch(&key, ix, n, sizeof *ix, cmp_uid);
    return hit ? (long)hit->idx : -1;
}

static void set(fm_str *dst, fm_str src)
{
    if (src.n) /* libellé vide : on garde le précédent */
        *dst = src;
}

/* Parcourt les sections d'une langue jusqu'aux nations incluses (SPEC 3.9).
 * a = NULL : simple mesure, rien n'est appliqué. */
static void parse_lang(fm_rd *r, fm_db *db, fm_arena *a, const uid_idx *cix, const uid_idx *nix)
{
    uint32_t i, j, n, k;
    long hit;

    /* Villes : uid, nom, 1 octet, libellé, 1 octet */
    n = rd_u32(r);
    for (i = 0; i < n && !r->err; i++) {
        rd_skip(r, 4);
        rd_skip_str(r);
        rd_skip(r, 1);
        rd_skip_str(r);
        rd_skip(r, 1);
    }
    /* Clubs : uid, nom long, 1 octet, nom court, 1 octet, puis 3 libellés séparés par 1 octet */
    n = rd_u32(r);
    for (i = 0; i < n && !r->err; i++) {
        uint32_t uid = rd_u32(r);
        fm_str lname = rd_str(r, a), sname;
        rd_skip(r, 1);
        sname = rd_str(r, a);
        rd_skip(r, 1);
        for (j = 0; j < 3; j++) {
            rd_skip_str(r);
            if (j < 2)
                rd_skip(r, 1);
        }
        if (a && (hit = find(cix, db->n_clubs, uid)) >= 0) {
            set(&db->clubs[hit].name, lname);
            set(&db->clubs[hit].short_name, sname);
        }
    }
    /* Continents : uid, libellé, 1 octet, 3 libellés, 1 octet, libellé, 1 octet, u8 k, k libellés */
    n = rd_u32(r);
    for (i = 0; i < n && !r->err; i++) {
        rd_skip(r, 4);
        rd_skip_str(r);
        rd_skip(r, 1);
        rd_skip_str(r);
        rd_skip_str(r);
        rd_skip_str(r);
        rd_skip(r, 1);
        rd_skip_str(r);
        rd_skip(r, 1);
        k = rd_u8(r);
        for (j = 0; j < k; j++)
            rd_skip_str(r);
    }
    /* Blessures : uid, libellé, 1 octet, libellé, 1 octet */
    n = rd_u32(r);
    for (i = 0; i < n && !r->err; i++) {
        rd_skip(r, 4);
        rd_skip_str(r);
        rd_skip(r, 1);
        rd_skip_str(r);
        rd_skip(r, 1);
    }
    /* Nations : uid, nom, 1 octet, nom court, 1 octet, code, adjectif, u8 k, k déclinaisons */
    n = rd_u32(r);
    for (i = 0; i < n && !r->err; i++) {
        uint32_t uid = rd_u32(r);
        fm_str name = rd_str(r, a), sname, code, adj;
        rd_skip(r, 1);
        sname = rd_str(r, a);
        rd_skip(r, 1);
        code = rd_str(r, a);
        adj = rd_str(r, a);
        k = rd_u8(r);
        for (j = 0; j < k; j++)
            rd_skip_str(r);
        if (a && (hit = find(nix, db->n_nations, uid)) >= 0) {
            fm_nation *na = &db->nations[hit];
            set(&na->name, name);
            set(&na->short_name, sname);
            set(&na->code, code);
            set(&na->adjective, adj);
        }
    }
    /* Récompenses, stades, divers, compétitions : non utilisés */
}

static int apply_one(fm_db *db, fm_bytes f, size_t start, const uid_idx *cix, const uid_idx *nix)
{
    fm_rd r = { f.p, f.n, start, 0 };
    fm_arena a;
    fm_block *blk;

    /* 1re passe : mesure (chaque caractère occupe 2 octets dans le fichier) */
    parse_lang(&r, db, NULL, NULL, NULL);
    if (r.err)
        return FM_ERR_FORMAT;
    a.cap = (r.pos - start) / 2 + 1;
    a.used = 0;
    blk = malloc(sizeof *blk + a.cap * sizeof(uint16_t));
    if (!blk)
        return FM_ERR_IO;
    a.buf = blk->data;
    /* 2e passe : application */
    r.pos = start;
    parse_lang(&r, db, &a, cix, nix);
    blk->next = db->priv;
    db->priv = blk;
    return r.err ? FM_ERR_FORMAT : FM_OK;
}

int fm_langdb_apply(fm_db *db, const char *path, uint32_t lang)
{
    static const uint8_t magic[6] = { 0x02, 0x01, 't', 'a', 'd', '.' };
    fm_bytes f;
    fm_rd r;
    size_t off_en = 0, off_lang = 0;
    uint32_t i, n;
    uid_idx *cix, *nix;
    int err;

    err = fm_map(path, &f);
    if (err)
        return err;
    /* SPEC 3.9 : 02 01 "tad." u16 version, 1 octet, u8 n, n × (u32 langue, u32 offset), absolu = offset + 9 */
    r.p = f.p;
    r.n = f.n;
    r.pos = 9;
    r.err = 0;
    if (f.n < 10 || memcmp(f.p, magic, 6) != 0) {
        fm_unmap(&f);
        return FM_ERR_FORMAT;
    }
    n = rd_u8(&r);
    for (i = 0; i < n && !r.err; i++) {
        uint32_t id = rd_u32(&r), off = rd_u32(&r);
        if ((size_t)off + 9 >= f.n)
            r.err = 1;
        if (id == FM_LANG_ENGLISH)
            off_en = (size_t)off + 9;
        if (id == lang)
            off_lang = (size_t)off + 9;
    }
    if (r.err || !off_en) {
        fm_unmap(&f);
        return r.err ? FM_ERR_FORMAT : FM_ERR_NOTFOUND;
    }

    cix = build_index(db->clubs, db->n_clubs, sizeof *db->clubs);
    nix = build_index(db->nations, db->n_nations, sizeof *db->nations);
    if (!cix || !nix) {
        err = FM_ERR_IO;
    } else {
        /* SPEC 3.9 : l'anglais sert de repli */
        err = apply_one(db, f, off_en, cix, nix);
        if (!err && off_lang && off_lang != off_en)
            err = apply_one(db, f, off_lang, cix, nix);
    }
    free(cix);
    free(nix);
    fm_unmap(&f);
    return err;
}
