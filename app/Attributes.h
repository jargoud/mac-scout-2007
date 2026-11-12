/* Groupes d'attributs des joueurs (SPEC 3.6) : offset objet PlayingData et libellé. */
#import <Foundation/Foundation.h>

typedef struct {
    NSString *title;
    int count;
    uint8_t off[14];
    NSString *labels[14];
} FMAttrGroup;

static const FMAttrGroup FMAttrGroups[] = {
    { @"Technique", 14,
      { 0x39, 0x1E, 0x1F, 0x20, 0x34, 0x41, 0x21, 0x22, 0x3C, 0x23, 0x25, 0x26, 0x27, 0x35 },
      { @"Corners", @"Centres", @"Dribble", @"Finition", @"Contrôle", @"Coups francs", @"Jeu de tête", @"Tirs de loin",
        @"Touches longues", @"Marquage", @"Passes", @"Penalties", @"Tacles", @"Technique" } },
    { @"Gardien", 11,
      { 0x2A, 0x2B, 0x2C, 0x3D, 0x29, 0x2D, 0x31, 0x33, 0x3E, 0x3F, 0x2E },
      { @"Jeu aérien", @"Autorité dans la surface", @"Communication", @"Excentricité", @"Prise de balle", @"Dégagements",
        @"Face-à-face", @"Réflexes", @"Sorties", @"Tendance à boxer", @"Relances à la main" } },
    { @"Mental", 14,
      { 0x4B, 0x2F, 0x49, 0x52, 0x53, 0x28, 0x30, 0x51, 0x38, 0x46, 0x24, 0x32, 0x3A, 0x3B },
      { @"Agressivité", @"Anticipation", @"Bravoure", @"Sang-froid", @"Concentration", @"Créativité", @"Décisions",
        @"Détermination", @"Flair", @"Influence", @"Appels de balle", @"Placement", @"Collectif", @"Volume de jeu" } },
    { @"Physique", 8,
      { 0x40, 0x4C, 0x48, 0x45, 0x50, 0x44, 0x43, 0x42 },
      { @"Accélération", @"Agilité", @"Équilibre", @"Détente", @"Condition naturelle", @"Vitesse", @"Endurance", @"Puissance" } },
    { @"Cachés", 5,
      { 0x4A, 0x47, 0x4D, 0x4E, 0x4F },
      { @"Régularité", @"Vice", @"Grands matchs", @"Fragilité", @"Polyvalence" } },
};
enum { FM_GROUP_TECH, FM_GROUP_GK, FM_GROUP_MENTAL, FM_GROUP_PHYS, FM_GROUP_HIDDEN, FM_GROUP_COUNT };

static NSString *const FMTraitLabels[8] = { @"Adaptabilité", @"Ambition", @"Loyauté", @"Pression", @"Professionnalisme",
                                            @"Fair-play", @"Tempérament", @"Controverse" };

/* SPEC 3.7 : attributs où une valeur basse est meilleure (excentricité, tendance à boxer, vice, fragilité) */
static inline BOOL FMAttrLowerIsBetter(uint8_t off)
{
    return off == 0x3D || off == 0x3F || off == 0x47 || off == 0x4E;
}

static inline int FMAttr20(uint8_t v)
{
    return (v + 2) / 5; /* SPEC 3.6 : affichage = arrondi de v / 5 */
}
