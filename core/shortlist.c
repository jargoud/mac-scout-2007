/* Shortlists FM 2006 .slf (SPEC 3.12) et conversion des montants (SPEC 3.10). */
#include "fmcore.h"

#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* SPEC 3.12 : 02 01 "fls." uint16 1, 00 01, uint32 identifiant de la partie, uint32 L à 0x0E,
 * nom (L × UTF-16), uint16 0, uint32 n, n UID, 1 octet 0. */
static const uint8_t slf_head[0x0A] = { 0x02, 0x01, 'f', 'l', 's', '.', 0x01, 0x00, 0x00, 0x01 };

static uint32_t le32(const uint8_t *p)
{
    return (uint32_t)p[0] | (uint32_t)p[1] << 8 | (uint32_t)p[2] << 16 | (uint32_t)p[3] << 24;
}

int fm_slf_load(const char *path, uint32_t **uids, size_t *n)
{
    fm_bytes f;
    uint32_t count, len, i;
    size_t off;
    int err = fm_map(path, &f);

    *uids = NULL;
    *n = 0;
    if (err)
        return err;
    if (f.n < 0x12 || memcmp(f.p, slf_head, 8) != 0) {
        fm_unmap(&f);
        return FM_ERR_FORMAT;
    }
    len = le32(f.p + 0x0E);
    off = 0x12 + 2 * (size_t)len + 2; /* nombre de joueurs, après le nom */
    if (len > (f.n - 0x12) / 2 || off + 4 > f.n) {
        fm_unmap(&f);
        return FM_ERR_FORMAT;
    }
    count = le32(f.p + off);
    off += 4;
    if (count > (f.n - off) / 4) {
        fm_unmap(&f);
        return FM_ERR_FORMAT;
    }
    *uids = malloc((count ? count : 1) * sizeof **uids);
    if (!*uids) {
        fm_unmap(&f);
        return FM_ERR_IO;
    }
    for (i = 0; i < count; i++)
        (*uids)[i] = le32(f.p + off + 4 * (size_t)i);
    *n = count;
    fm_unmap(&f);
    return FM_OK;
}

static int put32(FILE *f, uint32_t v)
{
    uint8_t b[4] = { (uint8_t)v, (uint8_t)(v >> 8), (uint8_t)(v >> 16), (uint8_t)(v >> 24) };
    return fwrite(b, 1, 4, f) == 4;
}

int fm_slf_save(const char *path, uint32_t game_id, const uint16_t *name, size_t len, const uint32_t *uids, size_t n)
{
    FILE *f;
    size_t i;
    int ok;

    if (n > 0xFFFFFFFFu || len > 0xFFFFFFFFu)
        return FM_ERR_FORMAT;
    f = fopen(path, "wb");
    if (!f)
        return FM_ERR_IO;
    ok = fwrite(slf_head, 1, sizeof slf_head, f) == sizeof slf_head && put32(f, game_id) && put32(f, (uint32_t)len);
    for (i = 0; i < len && ok; i++)
        ok = fputc(name[i] & 0xFF, f) != EOF && fputc(name[i] >> 8, f) != EOF;
    ok = ok && fputc(0, f) != EOF && fputc(0, f) != EOF && put32(f, (uint32_t)n);
    for (i = 0; i < n && ok; i++)
        ok = put32(f, uids[i]);
    ok = ok && fputc(0, f) == 0;
    return fclose(f) == 0 && ok ? FM_OK : FM_ERR_IO;
}

int64_t fm_money(int64_t pounds, float rate)
{
    /* SPEC 3.10 : affiché = montant × taux, arrondi à la dizaine */
    return (int64_t)floor((double)pounds * rate / 10 + 0.5) * 10;
}
