#import "DetailWindow.h"
#import "Attributes.h"

NSString *const FMAddToShortlistNotification = @"FMAddToShortlist";
NSString *const FMCompareWithSelectionNotification = @"FMCompareWithSelection";
NSString *const FMShowSquadNotification = @"FMShowSquad";
NSString *const FMSetMyClubNotification = @"FMSetMyClub";

BOOL FMSnapshotWindow(NSWindow *w, NSString *pngPath)
{
    NSView *v = w.contentView.superview;
    NSBitmapImageRep *rep;
    [v layoutSubtreeIfNeeded];
    [v displayIfNeeded];
    rep = [v bitmapImageRepForCachingDisplayInRect:v.bounds];
    [v cacheDisplayInRect:v.bounds toBitmapImageRep:rep];
    return [[rep representationUsingType:NSPNGFileType properties:@{}] writeToFile:pngPath atomically:YES];
}

/* ---- Mise en page : colonnes de sections « libellé … valeur » ---- */

@interface FMFlippedView : NSView
@end
@implementation FMFlippedView
- (BOOL)isFlipped
{
    return YES;
}
@end

static NSTextField *Text(NSString *s, NSFont *font, NSTextAlignment align)
{
    NSTextField *t = [[NSTextField alloc] initWithFrame:NSZeroRect];
    t.stringValue = s ?: @"";
    t.font = font;
    t.alignment = align;
    t.bezeled = NO;
    t.drawsBackground = NO;
    t.editable = NO;
    t.selectable = YES;
    [t.cell setLineBreakMode:NSLineBreakByTruncatingTail];
    return t;
}

static NSArray *Row(NSString *label, id value)
{
    return @[ label, value ?: @"" ];
}

/* Dégradé rouge (t = 0) → orange (0,5) → vert (1) ; teintes moyennes, lisibles sur fond clair comme sombre */
static NSColor *RatingColor(double t)
{
    static const CGFloat c[3][3] = { { 0.86, 0.24, 0.20 }, { 0.92, 0.55, 0.10 }, { 0.22, 0.66, 0.28 } };
    int i;
    t = MIN(MAX(t, 0), 1) * 2;
    i = t < 1 ? 0 : 1;
    t -= i;
    return [NSColor colorWithCalibratedRed:c[i][0] + (c[i + 1][0] - c[i][0]) * t green:c[i][1] + (c[i + 1][1] - c[i][1]) * t
                                      blue:c[i][2] + (c[i + 1][2] - c[i][2]) * t alpha:1];
}

/* ligne dont la valeur est colorée selon t (0 = mauvais, 1 = bon) ; la valeur reste écrite */
static NSArray *ColorRow(NSString *label, NSString *value, double t)
{
    return @[ label, value ?: @"", RatingColor(t) ];
}

static NSArray *Section(NSString *title, NSArray *rows)
{
    return @[ title, rows ];
}

/* columns : tableau de colonnes ; colonne = tableau de sections ; valeur = NSString ou NSView,
   3e élément facultatif : couleur de la valeur texte (ColorRow) */
static NSView *Layout(NSArray *columns, CGFloat colW)
{
    FMFlippedView *v = [[FMFlippedView alloc] initWithFrame:NSZeroRect];
    NSFont *bold = [NSFont boldSystemFontOfSize:12], *small = [NSFont systemFontOfSize:12];
    CGFloat x = 16, maxH = 0;

    for (NSArray *col in columns) {
        CGFloat y = 12;
        for (NSArray *sec in col) {
            NSTextField *h = Text(sec[0], bold, NSLeftTextAlignment);
            NSBox *line = [[NSBox alloc] initWithFrame:NSMakeRect(x, y + 19, colW, 1)];
            h.frame = NSMakeRect(x - 2, y, colW, 17);
            line.boxType = NSBoxSeparator;
            [v addSubview:h];
            [v addSubview:line];
            y += 24;
            for (NSArray *row in sec[1]) {
                NSTextField *l = Text(row[0], small, NSLeftTextAlignment);
                l.textColor = [NSColor secondaryLabelColor];
                l.frame = NSMakeRect(x - 2, y, colW * 0.62, 17);
                [v addSubview:l];
                if ([row[1] isKindOfClass:[NSView class]]) {
                    NSView *w = row[1];
                    [w setFrameOrigin:NSMakePoint(x + colW - w.frame.size.width, y)];
                    [v addSubview:w];
                    y += MAX(19, w.frame.size.height + 2);
                } else {
                    NSTextField *t = Text(row[1], [NSFont boldSystemFontOfSize:12], NSRightTextAlignment);
                    /* la valeur commence après le libellé : tronquée plutôt que superposée, texte entier en bulle */
                    CGFloat start = MIN(l.cell.cellSize.width + 8, colW * 0.62);
                    t.frame = NSMakeRect(x - 2 + start, y, colW - start + 4, 17);
                    if (t.cell.cellSize.width > t.frame.size.width)
                        t.toolTip = row[1];
                    if (row.count > 2)
                        t.textColor = row[2];
                    [v addSubview:t];
                    y += 19;
                }
            }
            y += 14;
        }
        maxH = MAX(maxH, y);
        x += colW + 22;
    }
    v.frame = NSMakeRect(0, 0, x - 6, maxH);
    return v;
}

static NSString *Rating(double v)
{
    static NSNumberFormatter *f;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        f = [NSNumberFormatter new];
        f.numberStyle = NSNumberFormatterDecimalStyle;
        f.minimumFractionDigits = f.maximumFractionDigits = 2;
    });
    return [f stringFromNumber:@(v)];
}

static NSString *Num(long v)
{
    return [NSNumberFormatter localizedStringFromNumber:@(v) numberStyle:NSNumberFormatterDecimalStyle];
}

static NSString *Percent(unsigned hundredths) /* 9880 → « 98,80 % » */
{
    return [Rating(hundredths / 100.0) stringByAppendingString:@" %"];
}

/* Attribut sur 100 affiché sur 20 (SPEC 3.6) */
static NSString *A20(uint8_t v)
{
    return [NSString stringWithFormat:@"%d", (v + 2) / 5];
}

static NSString *Stars(uint8_t n)
{
    NSMutableString *s = [NSMutableString string];
    int k;
    for (k = 0; k < 5; k++)
        [s appendString:k < n ? @"★" : @"☆"];
    return s;
}

static NSString *SquadStatus(int8_t s)
{
    static NSString *const names[] = { @"", @"Indispensable", @"Important", @"Rotation", @"Remplaçant",
                                       @"Espoir", @"Jeune intéressant", @"Pas désiré" };
    return s >= 1 && s <= 7 ? names[s] : s == -1 ? @"Non défini" : [NSString stringWithFormat:@"%d", s];
}

static NSString *ContractType(uint8_t t)
{
    return t == 0 ? @"Contrat professionnel" : t == 1 ? @"Prêt" : t == 2 ? @"Essai" : t == 5 ? @"Contrat de ligue" : @"";
}

static NSColor *Color555(uint16_t c)
{
    return [NSColor colorWithCalibratedRed:((c >> 10) & 31) / 31.0 green:((c >> 5) & 31) / 31.0 blue:(c & 31) / 31.0 alpha:1];
}

/* ---- Vues dessinées ---- */

/* Pastille de maillot : couleur principale entourée de la secondaire (SPEC 3ter) */
@interface FMKitView : NSView
@property (nonatomic) fm_kit kit;
@end
@implementation FMKitView
- (void)drawRect:(NSRect)r
{
    NSRect b = NSInsetRect(self.bounds, 1, 1);
    [Color555(self.kit.c1) setFill];
    [[NSBezierPath bezierPathWithOvalInRect:b] fill];
    [Color555(self.kit.c2) setFill];
    [[NSBezierPath bezierPathWithOvalInRect:NSInsetRect(b, 5, 5)] fill];
    [[NSColor grayColor] setStroke];
    [[NSBezierPath bezierPathWithOvalInRect:b] stroke];
}
@end

/* Terrain simplifié avec la familiarité de chaque poste (SPEC 3ter, onglet Postes) */
@interface FMPitchView : NSView
@property (nonatomic) const uint8_t *pos;
@end
@implementation FMPitchView
- (void)drawRect:(NSRect)r
{
    /* x : gauche → droite ; y : propre but → but adverse */
    static const CGFloat xy[FM_POS_COUNT][2] = {
        { .5, .07 }, { .5, .19 }, { -1, -1 }, { .15, .31 }, { .5, .31 }, { .85, .31 }, { .5, .45 }, { .15, .6 },
        { .5, .6 }, { .85, .6 }, { .15, .76 }, { .5, .76 }, { .85, .76 }, { .5, .91 }, { .12, .45 }, { .88, .45 }
    };
    NSRect b = NSInsetRect(self.bounds, 1, 1);
    NSBezierPath *lines = [NSBezierPath bezierPathWithRect:b];
    int k;

    [[NSColor colorWithCalibratedRed:.22 green:.55 blue:.25 alpha:1] setFill];
    NSRectFill(b);
    [lines moveToPoint:NSMakePoint(NSMinX(b), NSMidY(b))];
    [lines lineToPoint:NSMakePoint(NSMaxX(b), NSMidY(b))];
    [lines appendBezierPathWithOvalInRect:NSMakeRect(NSMidX(b) - 30, NSMidY(b) - 30, 60, 60)];
    [lines appendBezierPathWithRect:NSMakeRect(NSMidX(b) - 70, NSMinY(b), 140, 50)];
    [lines appendBezierPathWithRect:NSMakeRect(NSMidX(b) - 70, NSMaxY(b) - 50, 140, 50)];
    [[NSColor colorWithCalibratedWhite:1 alpha:.6] setStroke];
    [lines stroke];
    for (k = 0; k < FM_POS_COUNT; k++) {
        uint8_t f = self.pos ? self.pos[k] : 0;
        NSRect c;
        NSColor *fill;
        NSString *s;
        NSDictionary *attr;
        NSSize sz;
        if (xy[k][0] < 0)
            continue;
        c = NSMakeRect(NSMinX(b) + xy[k][0] * b.size.width - 16, NSMinY(b) + xy[k][1] * b.size.height - 16, 32, 32);
        fill = f >= 15 ? [NSColor colorWithCalibratedRed:.1 green:.75 blue:.2 alpha:1]
             : f >= 10 ? [NSColor colorWithCalibratedRed:.95 green:.8 blue:.1 alpha:1]
             : f >= 5 ? [NSColor colorWithCalibratedRed:.95 green:.5 blue:.1 alpha:1]
                      : [NSColor colorWithCalibratedWhite:.85 alpha:1];
        [fill setFill];
        [[NSBezierPath bezierPathWithOvalInRect:c] fill];
        [[NSColor whiteColor] setStroke];
        [[NSBezierPath bezierPathWithOvalInRect:c] stroke];
        s = [NSString stringWithFormat:@"%u", f];
        attr = @{ NSFontAttributeName : [NSFont boldSystemFontOfSize:12], NSForegroundColorAttributeName : [NSColor blackColor] };
        sz = [s sizeWithAttributes:attr];
        [s drawAtPoint:NSMakePoint(NSMidX(c) - sz.width / 2, NSMidY(c) - sz.height / 2) withAttributes:attr];
    }
}
@end

/* ---- Fenêtre ---- */

static NSMutableDictionary *OpenWindows;

static NSString *const PosNames[FM_POS_COUNT] = { @"GK", @"SW", @"FR", @"DL", @"DC", @"DR", @"DM", @"ML",
                                                  @"MC", @"MR", @"AML", @"AMC", @"AMR", @"ST", @"WBL", @"WBR" };
static NSString *const RowNames[FM_RT_COUNT] = { @"GK", @"SW", @"CB", @"FB", @"WB", @"DM", @"M", @"AM", @"W", @"FS", @"TS" };
static NSString *const StaffNames[FM_ST_COUNT] = { @"Manager", @"Adjoint", @"Entraîneur", @"Recruteur", @"Kiné", @"Président" };

@implementation DetailWindow {
    FMData *_data;
    NSString *_key;
    NSTabView *_tabs;
    long _person; /* index dans people, -1 pour un club */
    long _club;   /* index du club, fiche club seulement */
}

+ (DetailWindow *)windowForKey:(NSString *)key data:(FMData *)data
{
    DetailWindow *w = OpenWindows[key];
    if (w && w->_data == data) {
        [w showWindow:nil];
        return w;
    }
    return nil;
}

/* title, subtitle, onglets @[@[titre, vue], …] */
- (instancetype)initWithKey:(NSString *)key data:(FMData *)data title:(NSString *)title
                   subtitle:(NSString *)subtitle tabs:(NSArray *)tabs
{
    return [self initWithKey:key data:data title:title subtitle:subtitle tabs:tabs buttons:nil];
}

/* buttons : boutons du bas de la fenêtre, @[@[titre, sélecteur], …] */
- (instancetype)initWithKey:(NSString *)key data:(FMData *)data title:(NSString *)title
                   subtitle:(NSString *)subtitle tabs:(NSArray *)tabs buttons:(NSArray *)buttons
{
    NSSize size = NSMakeSize(420, 200);
    CGFloat bottom = buttons.count ? 44 : 0, bx = 14;
    NSWindow *w;
    NSView *content;
    NSTextField *t, *st;

    for (NSArray *tab in tabs) {
        NSView *v = tab[1];
        size.width = MAX(size.width, v.frame.size.width);
        size.height = MAX(size.height, v.frame.size.height);
    }
    size.width += 30;
    size.height += 64 + 46 + bottom;
    w = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, size.width, size.height)
                                    styleMask:NSTitledWindowMask | NSClosableWindowMask | NSMiniaturizableWindowMask
                                      backing:NSBackingStoreBuffered
                                        defer:NO];
    self = [super initWithWindow:w];
    _data = data;
    _key = key;
    w.title = title;
    content = w.contentView;

    t = Text(title, [NSFont boldSystemFontOfSize:17], NSCenterTextAlignment);
    t.frame = NSMakeRect(10, size.height - 34, size.width - 20, 22);
    st = Text(subtitle, [NSFont systemFontOfSize:12], NSCenterTextAlignment);
    st.textColor = [NSColor secondaryLabelColor];
    st.frame = NSMakeRect(10, size.height - 54, size.width - 20, 17);
    [content addSubview:t];
    [content addSubview:st];

    _tabs = [[NSTabView alloc] initWithFrame:NSMakeRect(6, 6 + bottom, size.width - 12, size.height - 64 - bottom)];
    for (NSArray *b in buttons) {
        NSButton *btn = [[NSButton alloc] initWithFrame:NSMakeRect(bx, 10, 230, 32)];
        btn.title = b[0];
        btn.bezelStyle = NSRoundedBezelStyle;
        btn.target = self;
        btn.action = NSSelectorFromString(b[1]);
        [content addSubview:btn];
        bx += 236;
    }
    for (NSArray *tab in tabs) {
        NSTabViewItem *it = [[NSTabViewItem alloc] initWithIdentifier:tab[0]];
        FMFlippedView *holder = [[FMFlippedView alloc] initWithFrame:NSZeroRect];
        it.label = tab[0];
        [holder addSubview:tab[1]];
        it.view = holder;
        [_tabs addTabViewItem:it];
    }
    [content addSubview:_tabs];
    [w cascadeTopLeftFromPoint:NSMakePoint(40, 40)];
    [w center];

    if (!OpenWindows)
        OpenWindows = [NSMutableDictionary dictionary];
    OpenWindows[key] = self;
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(closed:)
                                                 name:NSWindowWillCloseNotification object:w];
    [self showWindow:nil];
    return self;
}

- (void)closed:(NSNotification *)n
{
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    [OpenWindows removeObjectForKey:_key];
}

- (void)addToShortlist:(id)sender
{
    [[NSNotificationCenter defaultCenter] postNotificationName:FMAddToShortlistNotification object:self
                                                      userInfo:@{ @"uid" : @(_data.db->people[_person].uid) }];
}

- (void)compareWithSelection:(id)sender
{
    [[NSNotificationCenter defaultCenter] postNotificationName:FMCompareWithSelectionNotification object:self
                                                      userInfo:@{ @"idx" : @(_person) }];
}

- (void)showSquad:(id)sender
{
    [[NSNotificationCenter defaultCenter] postNotificationName:FMShowSquadNotification object:self
                                                      userInfo:@{ @"club" : @(_club) }];
}

- (void)setMyClub:(id)sender
{
    [[NSNotificationCenter defaultCenter] postNotificationName:FMSetMyClubNotification object:self
                                                      userInfo:@{ @"uid" : @(_data.db->clubs[_club].uid) }];
}

- (void)selectTab:(NSInteger)tab
{
    if (tab >= 0 && tab < _tabs.numberOfTabViewItems)
        [_tabs selectTabViewItemAtIndex:tab];
}

+ (void)reloadAllWithData:(FMData *)data
{
    for (DetailWindow *old in OpenWindows.allValues) {
        NSRect frame = old.window.frame;
        NSInteger tab = [old->_tabs indexOfTabViewItem:old->_tabs.selectedTabViewItem];
        long person = old->_person, club = old->_club;
        DetailWindow *w;
        [old close]; /* retire la fiche de OpenWindows */
        if (person >= 0 ? (size_t)person >= data.db->n_people : (size_t)club >= data.db->n_clubs)
            continue;
        w = person >= 0 ? [self showPerson:(size_t)person data:data] : [self showClub:(size_t)club data:data];
        [w.window setFrameTopLeftPoint:NSMakePoint(NSMinX(frame), NSMaxY(frame))];
        [w selectTab:tab];
    }
}

/* ---- Personnes ---- */

static NSArray *AttrRows(const fm_person *p, const uint8_t *offs, NSString *const *labels, int n)
{
    NSMutableArray *rows = [NSMutableArray array];
    int k;
    for (k = 0; k < n; k++) {
        /* 1 à 20 → t = (v − 1) / 19, inversé pour les attributs où une valeur basse est meilleure */
        double t = (FMAttr20(p->attr[offs[k] - 0x1E]) - 1) / 19.0;
        [rows addObject:ColorRow(labels[k], A20(p->attr[offs[k] - 0x1E]), FMAttrLowerIsBetter(offs[k]) ? 1 - t : t)];
    }
    return rows;
}

static NSArray *Group(const fm_person *p, int g)
{
    return AttrRows(p, FMAttrGroups[g].off, FMAttrGroups[g].labels, FMAttrGroups[g].count);
}

/* color : valeurs colorées (fiche joueur) ; 1 à 20, plus haut = mieux sauf la controverse (7), comme la comparaison */
static NSArray *TraitRows(const fm_person *p, BOOL color)
{
    NSMutableArray *rows = [NSMutableArray array];
    int k;
    for (k = 0; k < 8; k++) {
        NSString *v = [NSString stringWithFormat:@"%u", p->personality[k]];
        double t = (p->personality[k] - 1) / 19.0;
        [rows addObject:color ? ColorRow(FMTraitLabels[k], v, k != 7 ? t : 1 - t) : Row(FMTraitLabels[k], v)];
    }
    return rows;
}

- (NSArray *)contractRows:(const fm_person *)p
{
    NSMutableArray *rows;

    /* contrat futur conclu avec un autre club ; sa date n'est pas la date d'effet (SPEC A.7.2), non affichée */
    NSArray *future = p->future_club >= 0 ? @[ Row(@"Engagé avec", [_data clubName:p->future_club]) ] : @[];

    if (p->club < 0)
        return [@[ Row(@"Contrat", @"Aucun") ] arrayByAddingObjectsFromArray:future];
    rows = [@[ Row(@"Club", [_data clubName:p->club]), Row(@"Type", ContractType(p->contract_type)),
               Row(@"Salaire", [_data wageString:p->wage]),
               Row(@"Début", [FMData stringFromDate:p->contract_start]), Row(@"Fin", [FMData stringFromDate:p->contract_end]) ] mutableCopy];
    /* prêt : le contrat principal (Full) reste au club propriétaire, l'équipe employeuse est le club d'accueil */
    if (p->employer_club >= 0 && p->employer_club != p->club)
        [rows insertObject:Row(@"Prêté à", [_data clubName:p->employer_club]) atIndex:1];
    [rows addObjectsFromArray:future];
    return rows;
}

/* SPEC A.11 : statut de transfert du contrat principal, offres en cours */
- (NSArray *)marketRows:(const fm_person *)p
{
    NSString *status = [FMData transferStatus:p->transfer_flags full:YES];
    NSArray *rows = @[ Row(@"Statut de transfert", p->club < 0 ? @"" : status.length ? status : @"Disponibilité inconnue") ];
    if (p->offers)
        rows = [rows arrayByAddingObject:Row(@"Offres en cours", Num(p->offers))];
    return rows;
}

- (NSArray *)identityRows:(const fm_person *)p
{
    NSNumber *age = [_data ageOf:p->birth];
    NSString *full = [NSString stringWithFormat:@"%@ %@", [FMData string:p->first], [FMData string:p->last]];
    NSMutableArray *rows = [@[ Row(@"Nationalité", [_data nationName:p->nation]) ] mutableCopy], *others = [NSMutableArray array];
    int k;

    /* SPEC A.11 : autres nationalités (HIST) et ressortissant UE */
    for (k = 0; k < p->n_other_nations; k++)
        [others addObject:[_data nationName:p->other_nations[k]]];
    if (others.count)
        [rows addObject:Row(@"Autres nationalités", [others componentsJoinedByString:@", "])];
    [rows addObjectsFromArray:@[ Row(@"Ressortissant UE", p->is_eu ? @"Oui" : @"Non"), Row(@"Né le", [FMData stringFromDate:p->birth]),
                                 Row(@"Âge", age ? [NSString stringWithFormat:@"%@ ans", age] : @"") ]];
    /* nom complet seulement s'il diffère du nom usuel affiché */
    if (p->common.n && ![full isEqualToString:[FMData string:p->common]])
        [rows insertObject:Row(@"Nom complet", full) atIndex:0];
    return rows;
}

- (NSView *)playerProfile:(const fm_person *)p best:(NSString *)best
{
    NSMutableArray *ident = [[self identityRows:p] mutableCopy];

    [ident addObjectsFromArray:@[ Row(@"Postes", [FMData positionsOf:p]), Row(@"Taille", [NSString stringWithFormat:@"%u cm", p->height]),
                               Row(@"Poids", [NSString stringWithFormat:@"%u kg", p->weight]),
                               Row(@"Valeur", [_data moneyString:p->value]), Row(@"Valeur de vente", [_data moneyString:p->sale_value]),
                               Row(@"Salaire", p->club >= 0 ? [_data wageString:p->wage] : @"–"),
                               Row(@"Fin de contrat", [FMData stringFromDate:p->contract_end]) ]];
    return Layout(@[
        @[ Section(@"Identité", ident),
           Section(@"Niveau", @[ Row(@"Niveau actuel (CA)", Num(p->player.ca)), Row(@"Potentiel (PA)", Num(p->player.pa)),
                                 Row(@"Différence", Num(p->player.pa - p->player.ca)) ]),
           Section(@"Détails", @[ Row(@"Condition de match", Percent(p->match_exercise)), Row(@"Fatigue", Num(p->jadedness)),
                                  Row(@"Forme physique", Percent(p->fitness)), Row(@"Meilleure note", best) ]) ],
        @[ Section(@"Technique", Group(p, FM_GROUP_TECH)),
           Section(@"Réputation", @[ Row(@"Nationale", Num(p->player.rep_home)), Row(@"Actuelle", Num(p->player.rep_current)),
                                     Row(@"Mondiale", Num(p->player.rep_world)) ]) ],
        @[ Section(@"Gardien", Group(p, FM_GROUP_GK)) ],
        @[ Section(@"Mental", Group(p, FM_GROUP_MENTAL)), Section(@"Traits", TraitRows(p, YES)) ],
        @[ Section(@"Physique", Group(p, FM_GROUP_PHYS)), Section(@"Cachés", Group(p, FM_GROUP_HIDDEN)) ]
    ], 190);
}

/* Onglet Postes : familiarités et pieds, terrain, puis notes générales et par poste */
- (NSView *)playerPositions:(const fm_person *)p general:(const double *)g
{
    static const uint8_t feet[2] = { 0x36, 0x37 };
    static NSString *const feetL[2] = { @"Pied gauche", @"Pied droit" };
    NSMutableArray *rows = [NSMutableArray array];
    FMPitchView *pitch = [[FMPitchView alloc] initWithFrame:NSMakeRect(0, 0, 300, 420)];
    NSView *list;
    int k;

    for (k = 0; k < FM_POS_COUNT; k++)
        [rows addObject:Row(PosNames[k], [NSString stringWithFormat:@"%u", p->pos[k]])];
    pitch.pos = p->pos;
    list = Layout(@[ @[ Section(@"Familiarité (1 à 20)", rows), Section(@"Pieds", AttrRows(p, feet, feetL, 2)) ] ], 200);
    NSView *ratings = [self playerRatings:p general:g];
    [pitch setFrameOrigin:NSMakePoint(list.frame.size.width + 20, 16)];
    [list addSubview:pitch];
    [ratings setFrameOrigin:NSMakePoint(NSMaxX(pitch.frame) + 8, 0)];
    [list addSubview:ratings];
    [list setFrameSize:NSMakeSize(NSMaxX(ratings.frame), MAX(MAX(list.frame.size.height, NSMaxY(pitch.frame) + 16),
                                                            ratings.frame.size.height))];
    return list;
}

/* Note en % colorée. Théoriquement 0 à 100, mais sur une partie réelle (Espagne.fm, 14 893 joueurs) la meilleure
   note par joueur va de 28 à 93, 98 % entre 37 et 74 : dégradé étalé sur 30 → 80 (borné), les postes non
   familiers (notes divisées par deux, 15 à 25) restent en rouge. */
static NSArray *RatingRow(NSString *label, double v)
{
    return ColorRow(label, Rating(v), (v - 30) / 50);
}

- (NSView *)playerRatings:(const fm_person *)p general:(const double *)g
{
    NSMutableArray *gen = [NSMutableArray array], *pos = [NSMutableArray array];
    int k;
    for (k = 0; k < FM_RT_COUNT; k++)
        [gen addObject:RatingRow(RowNames[k], g[k])];
    for (k = 0; k < FM_POS_COUNT; k++) {
        if (fm_pos_rating_row[k] < 0)
            continue;
        if (k == FM_POS_ST) { /* SPEC 3.7 : ST → FS et TS */
            [pos addObject:RatingRow(@"ST (FS)", fm_position_rating(g[FM_RT_FS], p->pos[k]))];
            [pos addObject:RatingRow(@"ST (TS)", fm_position_rating(g[FM_RT_TS], p->pos[k]))];
        } else {
            [pos addObject:RatingRow(PosNames[k], fm_position_rating(g[fm_pos_rating_row[k]], p->pos[k]))];
        }
    }
    return Layout(@[ @[ Section(@"Notes générales (%)", gen) ], @[ Section(@"Notes par poste (%)", pos) ] ], 180);
}

/* Champ staff ramené sur 20 (SPEC 3.8) */
static NSString *S20(const fm_person *p, uint8_t off)
{
    uint8_t v = p->staff_attr[off - 0x0E];
    BOOL on100 = off == 0x1B || off == 0x21 || off == 0x23 || off >= 0x2A;
    return [NSString stringWithFormat:@"%d", on100 ? (v + 2) / 5 : v];
}

static NSArray *StaffRows(const fm_person *p, const uint8_t *offs, NSString *const *labels, int n)
{
    NSMutableArray *rows = [NSMutableArray array];
    int k;
    for (k = 0; k < n; k++)
        [rows addObject:Row(labels[k], S20(p, offs[k]))];
    return rows;
}

- (NSView *)staffProfile:(const fm_person *)p best:(NSString *)best
{
    static const uint8_t coach[9] = { 0x30, 0x23, 0x31, 0x32, 0x2C, 0x33, 0x34, 0x35, 0x1A };
    static NSString *const coachL[9] = { @"Attaque", @"Entraînement des gardiens", @"Défense", @"Condition physique",
                                         @"Gestion des hommes", @"Mental", @"Tactique", @"Technique", @"Travail avec les jeunes" };
    static const uint8_t ment[7] = { 0x1B, 0x2A, 0x2B, 0x12, 0x2D, 0x2E, 0x2F };
    static NSString *const mentL[7] = { @"Détermination", @"Jugement potentiel actuel", @"Jugement potentiel futur",
                                        @"Discipline", @"Motivation", @"Kinésithérapie", @"Connaissance tactique" };
    static NSString *const starL[FM_STAR_COUNT] = { @"Force", @"Aérobie", @"Gardiens", @"Tactique", @"Contrôle du ballon",
                                                    @"Défense", @"Attaque", @"Tirs", @"Coups de pied arrêtés" };
    NSMutableArray *ident = [[self identityRows:p] mutableCopy], *stars = [NSMutableArray array];
    NSMutableArray *mental = [NSMutableArray arrayWithObject:Row(@"Adaptabilité", [NSString stringWithFormat:@"%u", p->personality[0]])];
    uint8_t st[FM_STAR_COUNT];
    int k;

    fm_staff_stars(p, st);
    for (k = 0; k < FM_STAR_COUNT; k++)
        [stars addObject:Row(starL[k], Stars(st[k]))];
    [mental addObjectsFromArray:StaffRows(p, ment, mentL, 7)];
    [ident addObjectsFromArray:@[ Row(@"Poste", [FMData jobName:p->job]), Row(@"Meilleure note", best) ]];
    return Layout(@[
        @[ Section(@"Identité", ident), Section(@"Étoiles d'entraînement", stars) ],
        @[ Section(@"Entraînement", StaffRows(p, coach, coachL, 9)),
           Section(@"Réputation", @[ Row(@"Nationale", Num(p->staff.rep_home)), Row(@"Actuelle", Num(p->staff.rep_current)),
                                     Row(@"Mondiale", Num(p->staff.rep_world)) ]) ],
        @[ Section(@"Mental", mental),
           Section(@"Niveau", @[ Row(@"Niveau actuel (CA)", Num(p->staff.ca)), Row(@"Potentiel (PA)", Num(p->staff.pa)) ]),
           Section(@"Contrat", [self contractRows:p]) ]
    ], 230);
}

- (NSView *)staffHidden:(const fm_person *)p
{
    static const uint8_t tac[14] = { 0x0E, 0x11, 0x13, 0x15, 0x16, 0x18, 0x1E, 0x1F, 0x20, 0x22, 0x24, 0x25, 0x28, 0x29 };
    static NSString *const tacL[14] = { @"Attaque", @"Jeu direct", @"Rôles libres", @"Marquage", @"Hors-jeu", @"Pressing",
                                        @"Jeu en retrait", @"Meneur de jeu", @"Remplacements", @"Profondeur",
                                        @"Panache", @"Flexibilité", @"Tempo", @"Largeur" };
    static const uint8_t chair[4] = { 0x0F, 0x14, 0x17, 0x19 };
    static NSString *const chairL[4] = { @"Affaires", @"Ingérence", @"Patience", @"Ressources" };
    static const uint8_t other[6] = { 0x1C, 0x1D, 0x26, 0x27, 0x10, 0x21 };
    static NSString *const otherL[6] = { @"Achat de joueurs", @"Guerre psychologique", @"Rotation de l'effectif",
                                         @"Dureté des entraînements", @"Ancien : entraînement technique",
                                         @"Ancien : entraînement des joueurs de champ" };
    return Layout(@[ @[ Section(@"Préférences tactiques", StaffRows(p, tac, tacL, 14)) ],
                     @[ Section(@"Président", StaffRows(p, chair, chairL, 4)), Section(@"Autres", StaffRows(p, other, otherL, 6)) ],
                     @[ Section(@"Traits", TraitRows(p, NO)) ] ], 230);
}

+ (DetailWindow *)showPerson:(size_t)idx data:(FMData *)data
{
    NSString *key = [NSString stringWithFormat:@"p%zu", idx];
    const fm_person *p = &data.db->people[idx];
    NSMutableArray *tabs = [NSMutableArray array];
    NSString *club = [data clubName:p->club >= 0 ? p->club : p->employer_club], *title, *sub, *pbest = @"", *sbest = @"";
    NSNumber *age = [data ageOf:p->birth];
    double g[FM_RT_COUNT], st[FM_ST_COUNT];
    DetailWindow *w = [self windowForKey:key data:data];
    int k, b;

    if (w)
        return w;
    title = club.length ? [NSString stringWithFormat:@"%@ (%@)", [data personName:p], club] : [data personName:p];
    sub = [NSString stringWithFormat:@"%@, %@, %@ ans, UID %u",
                                     p->is_player ? [FMData positionsOf:p] : [FMData jobName:p->job],
                                     [data nationName:p->nation], age ?: @"?", p->uid];
    w = [DetailWindow alloc];
    w->_data = data; /* utilisé par les constructeurs d'onglets avant init */
    if (p->is_player) {
        double best = -1, v;
        NSString *where = @"";
        fm_player_ratings(p, data.rtn, g);
        for (k = 0; k < FM_POS_COUNT; k++) {
            if (fm_pos_rating_row[k] < 0)
                continue;
            v = fm_position_rating(g[fm_pos_rating_row[k]], p->pos[k]);
            if (v > best) {
                best = v;
                where = PosNames[k];
            }
        }
        pbest = [NSString stringWithFormat:@"%@ %% (%@)", Rating(best), where];
    }
    if (p->is_staff) {
        fm_staff_ratings(p, st);
        for (b = 0, k = 1; k < FM_ST_COUNT; k++)
            if (st[k] > st[b])
                b = k;
        sbest = [NSString stringWithFormat:@"%@ %% (%@)", Rating(st[b]), StaffNames[b]];
    }
    if (p->is_player) {
        [tabs addObject:@[ @"Profil", [w playerProfile:p best:pbest] ]];
        [tabs addObject:@[ @"Transfert", Layout(@[ @[ Section(@"Valeurs", @[ Row(@"Valeur", [data moneyString:p->value]),
                                                                              Row(@"Valeur de vente", [data moneyString:p->sale_value]) ]),
                                                     Section(@"Contrat", [w contractRows:p]),
                                                     Section(@"Effectif", @[ Row(@"Statut", p->club >= 0 ? SquadStatus(p->squad_status) : @"") ]),
                                                     Section(@"Marché", [w marketRows:p]) ] ], 380) ]];
        [tabs addObject:@[ @"Postes et notes", [w playerPositions:p general:g] ]];
    }
    if (p->is_staff) {
        NSMutableArray *rows = [NSMutableArray array];
        for (k = 0; k < FM_ST_COUNT; k++)
            [rows addObject:Row(StaffNames[k], Rating(st[k]))];
        [tabs addObject:@[ p->is_player ? @"Profil staff" : @"Profil", [w staffProfile:p best:sbest] ]];
        [tabs addObject:@[ @"Attributs cachés", [w staffHidden:p] ]];
        [tabs addObject:@[ p->is_player ? @"Notes staff" : @"Notes", Layout(@[ @[ Section(@"Notes (%)", rows) ] ], 260) ]];
    }
    w->_person = (long)idx;
    return [w initWithKey:key data:data title:title subtitle:sub tabs:tabs
                          buttons:p->is_player ? @[ @[ @"Ajouter à ma shortlist", @"addToShortlist:" ],
                                                    @[ @"Comparer avec la sélection", @"compareWithSelection:" ] ] : nil];
}

/* ---- Clubs ---- */

+ (DetailWindow *)showClub:(size_t)idx data:(FMData *)data
{
    NSString *key = [NSString stringWithFormat:@"c%zu", idx];
    const fm_club *c = &data.db->clubs[idx];
    DetailWindow *w = [self windowForKey:key data:data];
    NSMutableArray *fav = [NSMutableArray array], *fierce = [NSMutableArray array], *rivals = [NSMutableArray array];
    NSMutableArray *kits = [NSMutableArray array];
    int64_t squadValue = 0, wages = 0;
    double ages = 0;
    int nPlayers = 0, k;
    size_t i;
    static NSString *const kitL[3] = { @"Domicile", @"Extérieur", @"Troisième" };
    NSString *capacity, *wageBudget;

    if (w)
        return w;
    for (k = 0; k < c->n_favoured; k++)
        if (c->favoured[k] >= 0)
            [fav addObject:[data personName:&data.db->people[c->favoured[k]]]];
    for (k = 0; k < c->n_fierce_rivals; k++)
        [fierce addObject:[FMData string:data.db->clubs[c->fierce_rivals[k]].short_name]];
    for (k = 0; k < c->n_rivals; k++)
        [rivals addObject:[FMData string:data.db->clubs[c->rivals[k]].short_name]];
    /* SPEC 3.10 (vérifié sur les captures 26-27) :
     * valeur = joueurs sous contrat ; masse salariale = joueurs employés par une équipe du club ;
     * âge moyen = joueurs de l'équipe première, âges entiers */
    for (i = 0; i < data.db->n_people; i++) {
        const fm_person *p = &data.db->people[i];
        if (!p->is_player)
            continue;
        if (p->club == (int32_t)idx)
            squadValue += p->value;
        if (p->employer_club == (int32_t)idx) {
            wages += p->wage;
            if (p->first_team) {
                ages += [data ageOf:p->birth].doubleValue;
                nPlayers++;
            }
        }
    }
    for (k = 0; k < c->n_kits && k < 2; k++) {
        FMKitView *v = [[FMKitView alloc] initWithFrame:NSMakeRect(0, 0, 40, 40)];
        v.kit = c->kits[k];
        [kits addObject:Row(kitL[k], v)];
    }
    capacity = c->capacity ? [NSString stringWithFormat:@"%@%@", Num(c->capacity),
                                                        c->seats == c->capacity ? @", toutes assises" : @""] : @"";
    wageBudget = c->has_finances ? [NSString stringWithFormat:@"%@ (dont subvention jeunes : %@)",
                                                              [data wageString:c->wage_budget], [data moneyString:[data wagePounds:c->youth_grant]]] : @"–";

    w = [DetailWindow alloc];
    w->_data = data; /* utilisé par les constructeurs d'onglets avant init */
    w->_person = -1;
    w->_club = (long)idx;
    return [w initWithKey:key data:data title:[FMData string:c->name]
                 subtitle:[NSString stringWithFormat:@"%@, UID %u", [data nationName:c->nation], c->uid]
                     tabs:@[
                         @[ @"Informations", Layout(@[ @[ Section(@"Présentation", @[
                             Row(@"Nation", [data nationName:c->nation]), Row(@"Fondation", c->founded ? Num(c->founded) : @""),
                             Row(@"Statut", c->status == 1 ? @"Professionnel" : Num(c->status)),
                             Row(@"Réputation", Num(c->reputation)),
                             Row(@"Personnel favori", [fav componentsJoinedByString:@", "]),
                             Row(@"Rivaux acharnés", [fierce componentsJoinedByString:@", "]),
                             Row(@"Autres rivaux", [rivals componentsJoinedByString:@", "]),
                             Row(@"Manager", c->manager >= 0 ? [data personName:&data.db->people[c->manager]] : @""),
                             Row(@"Valeur de l'effectif", [data moneyString:squadValue]),
                             Row(@"Âge moyen de l'effectif", nPlayers ? [NSNumberFormatter localizedStringFromNumber:@(floor(ages * 10 / nPlayers) / 10) numberStyle:NSNumberFormatterDecimalStyle] : @""),
                             Row(@"Capacité du stade", capacity),
                             Row(@"Affluence min. / max.", [NSString stringWithFormat:@"%@ / %@", Num(c->att_min), Num(c->att_max)]),
                             Row(@"Affluence moyenne", Num(c->att_avg)),
                             Row(@"Installations d'entraînement", Num(c->training)),
                             Row(@"Installations des jeunes", Num(c->youth)) ]) ] ], 600) ],
                         @[ @"Finances et maillots", Layout(@[ @[
                             Section(@"Finances", @[
                                 Row(@"Budget transferts (saison)", c->has_finances && c->transfer_budget ? [data moneyString:c->transfer_budget] : @"–"),
                                 Row(@"Budget transferts (restant)", [data moneyString:c->transfer_remaining]),
                                 Row(@"Revenus des transferts réinvestis", c->has_finances ? [NSString stringWithFormat:@"%u %%", c->reinvest_pct] : @"–"),
                                 Row(@"Solde", c->has_finances ? [data moneyString:c->balance] : @"–") ]),
                             Section(@"Salaires", @[
                                 Row(@"Budget salaires", wageBudget),
                                 Row(@"Masse salariale actuelle", [data wageString:wages]),
                                 Row(@"Différence", c->has_finances ? [data wageString:c->wage_budget - wages] : @"–") ]),
                             Section(@"Maillots", kits) ] ], 600) ]
                     ]
                  buttons:@[ @[ @"Voir l'effectif et le staff", @"showSquad:" ],
                            @[ @"Définir comme mon club", @"setMyClub:" ] ]];
}

@end
