/* Shortlists FM 2006 .slf (SPEC 3.12) et conversion des montants (SPEC 3.10). */
#include "fmcore.h"

#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* SPEC 3.12 : 02 01 "fls." uint16 1, 20 octets non interprétés, uint32 n à 0x1C, n UID, 1 octet 0.
 * À l'écriture, les 20 octets reprennent ceux de references/shortlist.slf. */
static const uint8_t slf_head[0x1C] = {
    0x02, 0x01, 'f', 'l', 's', '.', 0x01, 0x00,
    0x00, 0x01, 0xC2, 0xA8, 0x8B, 0x00, 0x04, 0x00, 0x00, 0x00, 0x6A, 0x00,
    0x64, 0x00, 0x6A, 0x00, 0x64, 0x00, 0x00, 0x00
};

int fm_slf_load(const char *path, uint32_t **uids, size_t *n)
{
    fm_bytes f;
    uint32_t count, i;
    int err = fm_map(path, &f);

    *uids = NULL;
    *n = 0;
    if (err)
        return err;
    if (f.n < 0x20 || memcmp(f.p, slf_head, 8) != 0) {
        fm_unmap(&f);
        return FM_ERR_FORMAT;
    }
    count = (uint32_t)f.p[0x1C] | (uint32_t)f.p[0x1D] << 8 | (uint32_t)f.p[0x1E] << 16 | (uint32_t)f.p[0x1F] << 24;
    if (count > (f.n - 0x20) / 4) {
        fm_unmap(&f);
        return FM_ERR_FORMAT;
    }
    *uids = malloc((count ? count : 1) * sizeof **uids);
    if (!*uids) {
        fm_unmap(&f);
        return FM_ERR_IO;
    }
    for (i = 0; i < count; i++) {
        const uint8_t *p = f.p + 0x20 + 4 * (size_t)i;
        (*uids)[i] = (uint32_t)p[0] | (uint32_t)p[1] << 8 | (uint32_t)p[2] << 16 | (uint32_t)p[3] << 24;
    }
    *n = count;
    fm_unmap(&f);
    return FM_OK;
}

int fm_slf_save(const char *path, const uint32_t *uids, size_t n)
{
    FILE *f;
    size_t i;
    int ok;
    uint8_t b[4];

    if (n > 0xFFFFFFFFu)
        return FM_ERR_FORMAT;
    f = fopen(path, "wb");
    if (!f)
        return FM_ERR_IO;
    ok = fwrite(slf_head, 1, sizeof slf_head, f) == sizeof slf_head;
    for (i = 0; i <= n && ok; i++) { /* i = 0 : le nombre, puis les UID */
        uint32_t v = i == 0 ? (uint32_t)n : uids[i - 1];
        b[0] = (uint8_t)v;
        b[1] = (uint8_t)(v >> 8);
        b[2] = (uint8_t)(v >> 16);
        b[3] = (uint8_t)(v >> 24);
        ok = fwrite(b, 1, 4, f) == 4;
    }
    ok = ok && fputc(0, f) == 0;
    return fclose(f) == 0 && ok ? FM_OK : FM_ERR_IO;
}

int64_t fm_money(int64_t pounds, float rate)
{
    /* SPEC 3.10 : affiché = montant × taux, arrondi à la dizaine */
    return (int64_t)floor((double)pounds * rate / 10 + 0.5) * 10;
}
