#define _POSIX_C_SOURCE 200809L
#include "fmcore.h"

#include <fcntl.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <unistd.h>

int fm_map(const char *path, fm_bytes *out)
{
    struct stat st;
    void *m;
    int fd = open(path, O_RDONLY);

    out->p = NULL;
    out->n = 0;
    if (fd < 0)
        return FM_ERR_IO;
    if (fstat(fd, &st) != 0 || st.st_size <= 0) {
        close(fd);
        return FM_ERR_IO;
    }
    m = mmap(NULL, (size_t)st.st_size, PROT_READ, MAP_PRIVATE, fd, 0);
    close(fd);
    if (m == MAP_FAILED)
        return FM_ERR_IO;
    out->p = m;
    out->n = (size_t)st.st_size;
    return FM_OK;
}

void fm_unmap(fm_bytes *b)
{
    if (b->p)
        munmap((void *)b->p, b->n);
    b->p = NULL;
    b->n = 0;
}

static uint32_t u32_at(const uint8_t *p)
{
    return (uint32_t)p[0] | (uint32_t)p[1] << 8 | (uint32_t)p[2] << 16 | (uint32_t)p[3] << 24;
}

/* SPEC 3.5 : nom UTF-16 = uint32 longueur en caractères, caractères, 0x0000 final.
 * Avance *pos ; si `ascii` est fourni, ajoute le nom (caractères < 0x80 seulement) à
 * partir de ascii[*alen]. Renvoie 0 si tronqué. */
static int read_name(fm_bytes b, size_t *pos, char *ascii, size_t cap, size_t *alen)
{
    size_t n, i;

    if (b.n - *pos < 4)
        return 0;
    n = u32_at(b.p + *pos);
    *pos += 4;
    if (b.n - *pos < 2 || n > (b.n - *pos - 2) / 2)
        return 0;
    for (i = 0; i < n; i++) {
        unsigned c = b.p[*pos + 2 * i] | b.p[*pos + 2 * i + 1] << 8;
        if (*alen < cap)
            ascii[(*alen)++] = c < 0x80 ? (char)c : '?';
        else
            *alen = cap + 1; /* trop long : ne pourra pas correspondre */
    }
    *pos += 2 * n + 2;
    return 1;
}

int fm_container_find(fm_bytes save, const char *name, fm_bytes *out)
{
    /* SPEC 3.5 : 02 01 " mf." uint32 4, puis les entrées */
    static const uint8_t magic[6] = { 0x02, 0x01, ' ', 'm', 'f', '.' };
    size_t pos = 10, want = strlen(name);
    char buf[256];

    if (save.n < 10 || memcmp(save.p, magic, 6) != 0)
        return FM_ERR_FORMAT;

    while (pos < save.n) {
        size_t alen = 0, size;
        uint8_t type;

        /* SPEC 3.5 : uint32 marqueur 0x075BCD15, uint8 type */
        if (save.n - pos < 5 || u32_at(save.p + pos) != 0x075BCD15u)
            return FM_ERR_FORMAT;
        type = save.p[pos + 4];
        pos += 5;
        if (type == 1) /* fin de dossier */
            continue;
        if (type != 0 && type != 2)
            return FM_ERR_FORMAT;
        if (!read_name(save, &pos, buf, sizeof buf, &alen))
            return FM_ERR_FORMAT;
        if (type == 0) /* début de dossier */
            continue;
        /* type 2 : extension, uint32 taille, données */
        if (!read_name(save, &pos, buf, sizeof buf, &alen) || save.n - pos < 4)
            return FM_ERR_FORMAT;
        size = u32_at(save.p + pos);
        pos += 4;
        if (size > save.n - pos)
            return FM_ERR_FORMAT;
        if (alen == want && memcmp(buf, name, want) == 0) {
            out->p = save.p + pos;
            out->n = size;
            return FM_OK;
        }
        pos += size;
    }
    return FM_ERR_NOTFOUND;
}
