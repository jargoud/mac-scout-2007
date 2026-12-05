#import "SearchSheet.h"

enum { LIST_PLAYERS, LIST_STAFF, LIST_CLUBS };

@interface FMFormView : NSView
@end
@implementation FMFormView
- (BOOL)isFlipped
{
    return YES;
}
@end

static BOOL InRange(double v, NSNumber *min, NSNumber *max)
{
    return (!min || v >= min.doubleValue) && (!max || v <= max.doubleValue);
}

static NSString *const PosNames[FM_POS_COUNT] = { @"GK", @"SW", @"FR", @"DL", @"DC", @"DR", @"DM", @"ML",
                                                  @"MC", @"MR", @"AML", @"AMC", @"AMR", @"ST", @"WBL", @"WBR" };

@implementation SearchSheet {
    int _list;
    FMData *_data;
    NSMutableDictionary *_ctl;     /* clé → contrôle */
    NSArray<NSNumber *> *_nations; /* index de nation dans l'ordre du menu (après « Toutes ») */
    NSArray<NSString *> *_jobs;
    NSNumberFormatter *_num;
    FMFormView *_view;
    CGFloat _y, _maxH; /* _maxH : hauteur du plus grand onglet */
    void (^_done)(FMRowFilter);
}

/* ---- Construction du formulaire ---- */

- (void)startTab
{
    _view = [[FMFormView alloc] initWithFrame:NSMakeRect(0, 0, 560, 400)];
    _y = 16;
}

- (NSTextField *)label:(NSString *)s
{
    NSTextField *t = [[NSTextField alloc] initWithFrame:NSMakeRect(10, _y + 3, 190, 17)];
    t.stringValue = s;
    t.alignment = NSRightTextAlignment;
    t.bezeled = NO;
    t.drawsBackground = NO;
    t.editable = NO;
    t.selectable = NO;
    [_view addSubview:t];
    return t;
}

- (NSTextField *)field:(NSString *)key x:(CGFloat)x width:(CGFloat)w numeric:(BOOL)numeric
{
    NSTextField *f = [[NSTextField alloc] initWithFrame:NSMakeRect(x, _y, w, 22)];
    if (numeric)
        f.alignment = NSRightTextAlignment;
    [_view addSubview:f];
    _ctl[key] = f;
    return f;
}

- (void)text:(NSString *)label key:(NSString *)key
{
    [self label:label];
    [self field:key x:210 width:240 numeric:NO];
    _y += 30;
}

/* min et max ; unit : texte après le champ max (« € », « % »…) */
- (void)range:(NSString *)label key:(NSString *)key unit:(NSString *)unit
{
    NSTextField *to;
    [self label:label];
    [self field:[key stringByAppendingString:@"_min"] x:210 width:90 numeric:YES];
    to = [[NSTextField alloc] initWithFrame:NSMakeRect(304, _y + 3, 20, 17)];
    to.stringValue = @"à";
    to.alignment = NSCenterTextAlignment;
    to.bezeled = NO;
    to.drawsBackground = NO;
    to.editable = NO;
    [_view addSubview:to];
    [self field:[key stringByAppendingString:@"_max"] x:328 width:90 numeric:YES];
    if (unit.length) {
        NSTextField *u = [[NSTextField alloc] initWithFrame:NSMakeRect(422, _y + 3, 40, 17)];
        u.stringValue = unit;
        u.bezeled = NO;
        u.drawsBackground = NO;
        u.editable = NO;
        [_view addSubview:u];
    }
    _y += 30;
}

- (void)popup:(NSString *)label key:(NSString *)key items:(NSArray *)items
{
    NSPopUpButton *p = [[NSPopUpButton alloc] initWithFrame:NSMakeRect(208, _y - 1, 246, 25) pullsDown:NO];
    [self label:label];
    [p addItemsWithTitles:items];
    [_view addSubview:p];
    _ctl[key] = p;
    _y += 30;
}

- (void)checks:(NSString *)label keys:(NSArray *)keys titles:(NSArray *)titles perRow:(int)perRow
{
    NSUInteger k;
    [self label:label];
    for (k = 0; k < keys.count; k++) {
        NSButton *b = [[NSButton alloc] initWithFrame:NSMakeRect(210 + (k % perRow) * 70, _y + (k / perRow) * 24, 70, 20)];
        b.buttonType = NSSwitchButton;
        b.title = titles[k];
        [_view addSubview:b];
        _ctl[keys[k]] = b;
    }
    _y += ((keys.count + perRow - 1) / perRow) * 24 + 8;
}

- (void)note:(NSString *)s
{
    NSTextField *t = [[NSTextField alloc] initWithFrame:NSMakeRect(20, _y, 520, 34)];
    t.stringValue = s;
    t.font = [NSFont systemFontOfSize:11];
    t.textColor = [NSColor secondaryLabelColor];
    t.bezeled = NO;
    t.drawsBackground = NO;
    t.editable = NO;
    [_view addSubview:t];
    _y += 40;
}

- (void)endTab:(NSString *)title in:(NSTabView *)tabs
{
    NSTabViewItem *it = [[NSTabViewItem alloc] initWithIdentifier:title];
    it.label = title;
    [_view setFrameSize:NSMakeSize(560, _y + 10)];
    _maxH = MAX(_maxH, _y + 10);
    it.view = [[FMFormView alloc] initWithFrame:NSZeroRect];
    [it.view addSubview:_view];
    [tabs addTabViewItem:it];
}

- (NSArray *)nationTitles
{
    NSMutableArray *idx = [NSMutableArray array], *titles = [NSMutableArray arrayWithObject:@"Toutes"];
    size_t i;
    for (i = 0; i < _data.db->n_nations; i++)
        [idx addObject:@(i)];
    [idx sortUsingComparator:^NSComparisonResult(NSNumber *a, NSNumber *b) {
        return [[self->_data nationName:a.intValue] localizedStandardCompare:[self->_data nationName:b.intValue]];
    }];
    for (NSNumber *n in idx)
        [titles addObject:[_data nationName:n.intValue]];
    _nations = idx;
    return titles;
}

- (instancetype)initWithList:(int)list data:(FMData *)data
{
    static NSString *const contract[] = { @"Indifférent", @"Sans contrat", @"Contrat professionnel", @"Prêt", @"Essai", @"Contrat de ligue" };
    NSWindow *w = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 600, 560) styleMask:NSTitledWindowMask
                                                backing:NSBackingStoreBuffered defer:NO];
    NSTabView *tabs = [[NSTabView alloc] initWithFrame:NSMakeRect(10, 50, 580, 500)];
    NSButton *ok = [[NSButton alloc] initWithFrame:NSMakeRect(480, 10, 110, 32)];
    NSButton *cancel = [[NSButton alloc] initWithFrame:NSMakeRect(370, 10, 110, 32)];
    NSButton *reset = [[NSButton alloc] initWithFrame:NSMakeRect(10, 10, 140, 32)];
    NSArray *nations;
    NSMutableArray *pos = [NSMutableArray arrayWithObject:@"Meilleur poste"], *posKeys = [NSMutableArray array], *posTitles = [NSMutableArray array];
    int k;

    self = [super initWithWindow:w];
    _list = list;
    _data = data;
    _ctl = [NSMutableDictionary dictionary];
    _num = [NSNumberFormatter new];
    _num.numberStyle = NSNumberFormatterDecimalStyle;
    _num.lenient = YES;
    nations = [self nationTitles];
    for (k = 0; k < FM_POS_COUNT; k++)
        if (k != FM_POS_FR) {
            [pos addObject:PosNames[k]];
            [posKeys addObject:[@"pos_" stringByAppendingString:PosNames[k]]];
            [posTitles addObject:PosNames[k]];
        }

    if (list == LIST_PLAYERS) {
        [self startTab];
        [self text:@"Nom contient" key:@"name"];
        [self text:@"Club contient" key:@"club"];
        [self range:@"Âge" key:@"age" unit:@"ans"];
        [self popup:@"Nationalité" key:@"nation" items:nations];
        [self popup:@"Pays du club" key:@"country" items:nations];
        [self popup:@"Note au poste" key:@"ratingPos" items:pos];
        [self range:@"Note" key:@"rating" unit:@"%"];
        [self range:@"Niveau actuel (CA)" key:@"ca" unit:@""];
        [self range:@"Potentiel (PA)" key:@"pa" unit:@""];
        [self range:@"Différence PA − CA" key:@"diff" unit:@""];
        [self range:@"Réputation nationale" key:@"repHome" unit:@""];
        [self range:@"Réputation actuelle" key:@"repCur" unit:@""];
        [self range:@"Réputation mondiale" key:@"repWorld" unit:@""];
        [self checks:@"Postes maîtrisés (≥ 15)" keys:posKeys titles:posTitles perRow:5];
        [self endTab:@"Général" in:tabs];

        [self startTab];
        [self popup:@"Type de contrat" key:@"contract" items:[NSArray arrayWithObjects:contract count:6]];
        [self checks:@"" keys:@[ @"bosman" ] titles:@[ @"Départ libre (contrat finissant dans les 6 mois)" ] perRow:1];
        [(NSButton *)_ctl[@"bosman"] setFrameSize:NSMakeSize(340, 20)];
        [self popup:@"Statut dans l'effectif" key:@"squad"
              items:@[ @"Indifférent", @"Indispensable", @"Important", @"Rotation", @"Remplaçant", @"Espoir", @"Jeune intéressant", @"Pas désiré" ]];
        [self range:@"Valeur" key:@"value" unit:data.currencySymbol];
        [self range:@"Valeur de vente" key:@"sale" unit:data.currencySymbol];
        [self range:[@"Salaire / " stringByAppendingString:data.wageUnit] key:@"wage" unit:data.currencySymbol];
        [self note:@"Non disponibles faute de décodage : région, ressortissant UE, regen, sélections et buts, division, clauses de libération, statut de transfert."];
        [self endTab:@"Contrat" in:tabs];
    } else if (list == LIST_STAFF) {
        static NSString *const stars[] = { @"Force", @"Aérobie", @"Gardiens", @"Tactique", @"Contrôle du ballon",
                                           @"Défense", @"Attaque", @"Tirs", @"Coups de pied arrêtés" };
        NSMutableSet *jobs = [NSMutableSet set];
        for (NSDictionary *r in data.staff)
            [jobs addObject:r[@"job"]];
        _jobs = [jobs.allObjects sortedArrayUsingSelector:@selector(localizedStandardCompare:)];
        [self startTab];
        [self text:@"Nom contient" key:@"name"];
        [self text:@"Club contient" key:@"club"];
        [self range:@"Âge" key:@"age" unit:@"ans"];
        [self popup:@"Nationalité" key:@"nation" items:nations];
        [self popup:@"Pays du club" key:@"country" items:nations];
        [self popup:@"Poste" key:@"job" items:[@[ @"Tous" ] arrayByAddingObjectsFromArray:_jobs]];
        [self popup:@"Type de contrat" key:@"contract" items:[NSArray arrayWithObjects:contract count:6]];
        [self range:[@"Salaire / " stringByAppendingString:data.wageUnit] key:@"wage" unit:data.currencySymbol];
        [self range:@"Niveau actuel (CA)" key:@"ca" unit:@""];
        [self range:@"Potentiel (PA)" key:@"pa" unit:@""];
        [self range:@"Meilleure note" key:@"best" unit:@"%"];
        [self range:@"Réputation nationale" key:@"repHome" unit:@""];
        [self range:@"Réputation actuelle" key:@"repCur" unit:@""];
        [self range:@"Réputation mondiale" key:@"repWorld" unit:@""];
        [self endTab:@"Général" in:tabs];

        [self startTab];
        for (k = 0; k < FM_STAR_COUNT; k++)
            [self popup:stars[k] key:[NSString stringWithFormat:@"star%d", k]
                  items:@[ @"Indifférent", @"★ au moins", @"★★ au moins", @"★★★ au moins", @"★★★★ au moins", @"★★★★★" ]];
        [self endTab:@"Étoiles d'entraînement" in:tabs];
    } else {
        [self startTab];
        [self text:@"Nom contient" key:@"name"];
        [self popup:@"Nation" key:@"nation" items:nations];
        [self range:@"Réputation" key:@"reputation" unit:@""];
        [self endTab:@"Général" in:tabs];
        [self startTab];
        [self range:@"Affluence moyenne" key:@"attAvg" unit:@""];
        [self range:@"Capacité du stade" key:@"capacity" unit:@""];
        [self endTab:@"Affluence et capacité" in:tabs];
        [self startTab];
        [self range:@"Entraînement" key:@"training" unit:@""];
        [self range:@"Jeunes" key:@"youth" unit:@""];
        [self endTab:@"Installations" in:tabs];
        [self startTab];
        [self range:@"Solde" key:@"balance" unit:data.currencySymbol];
        [self range:@"Budget transferts restant" key:@"transfer" unit:data.currencySymbol];
        [self range:[@"Budget salaires / " stringByAppendingString:data.wageUnit] key:@"wageBudget" unit:data.currencySymbol];
        [self note:@"Solde et budget salaires ne sont connus que pour les clubs aux finances détaillées."];
        [self endTab:@"Finances" in:tabs];
    }

    /* fenêtre ajustée au plus grand onglet : rien ne déborde, quel que soit le nombre de critères */
    [w setContentSize:NSMakeSize(600, 50 + _maxH + 50)];
    tabs.frame = NSMakeRect(10, 50, 580, _maxH + 44);
    [w.contentView addSubview:tabs];
    ok.title = @"Rechercher";
    ok.bezelStyle = NSRoundedBezelStyle;
    ok.keyEquivalent = @"\r";
    ok.target = self;
    ok.action = @selector(ok:);
    cancel.title = @"Annuler";
    cancel.bezelStyle = NSRoundedBezelStyle;
    cancel.keyEquivalent = @"\033";
    cancel.target = self;
    cancel.action = @selector(cancel:);
    reset.title = @"Effacer les critères";
    reset.bezelStyle = NSRoundedBezelStyle;
    reset.target = self;
    reset.action = @selector(reset:);
    [w.contentView addSubview:ok];
    [w.contentView addSubview:cancel];
    [w.contentView addSubview:reset];
    return self;
}

/* ---- Feuille ---- */

- (void)beginForWindow:(NSWindow *)parent completion:(void (^)(FMRowFilter))done
{
    _done = done;
    [parent beginSheet:self.window completionHandler:nil];
}

- (void)finish:(FMRowFilter)f
{
    void (^done)(FMRowFilter) = _done;
    _done = nil;
    [self.window.sheetParent endSheet:self.window];
    if (done)
        done(f);
}

- (void)ok:(id)sender
{
    [self finish:[self filter]];
}

- (void)cancel:(id)sender
{
    [self finish:nil];
}

- (void)reset:(id)sender
{
    for (id c in _ctl.allValues) {
        if ([c isKindOfClass:[NSPopUpButton class]])
            [c selectItemAtIndex:0];
        else if ([c isKindOfClass:[NSButton class]])
            [c setState:NSOffState];
        else
            [c setStringValue:@""];
    }
}

- (FMRowFilter)filterWithValues:(NSDictionary *)values
{
    [self reset:nil];
    [values enumerateKeysAndObjectsUsingBlock:^(NSString *key, id v, BOOL *stop) {
        id c = self->_ctl[key];
        if ([c isKindOfClass:[NSPopUpButton class]])
            [c selectItemWithTitle:[v description]];
        else if ([c isKindOfClass:[NSButton class]])
            [c setState:[v boolValue] ? NSOnState : NSOffState];
        else
            [c setStringValue:[v description]];
    }];
    return [self filter];
}

/* ---- Lecture des critères ---- */

- (NSNumber *)num:(NSString *)key
{
    NSString *s = [[_ctl[key] stringValue] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
    return s.length ? [_num numberFromString:s] : nil;
}

- (NSInteger)choice:(NSString *)key
{
    return [_ctl[key] indexOfSelectedItem];
}

/* Index de nation choisi, -1 : toutes */
- (int)nation:(NSString *)key
{
    NSInteger i = [self choice:key];
    return i > 0 ? _nations[(NSUInteger)i - 1].intValue : -1;
}

- (FMRowFilter)filter
{
    fm_db *db = _data.db;
    FMData *data = _data;
    float rate = _data.rate;
    NSString *name = [[_ctl[@"name"] stringValue] copy];
    NSString *club = [[_ctl[@"club"] stringValue] copy]; /* club du contrat, sinon de l'employeur */
    int nation = [self nation:@"nation"];
    NSNumber *ageMin = [self num:@"age_min"], *ageMax = [self num:@"age_max"];
    int contractChoice = _ctl[@"contract"] ? (int)[self choice:@"contract"] : 0;
    static const int contractTypes[] = { -2, -1, 0, 1, 2, 5 }; /* -2 indifférent, -1 sans contrat */
    int contract = contractTypes[contractChoice];

    /* Critères communs aux personnes */
    BOOL (^personOK)(NSDictionary *, const fm_person *) = ^BOOL(NSDictionary *r, const fm_person *p) {
        if (name.length && [r[@"name"] rangeOfString:name options:NSCaseInsensitiveSearch | NSDiacriticInsensitiveSearch].location == NSNotFound)
            return NO;
        if (club.length && [r[@"club"] rangeOfString:club options:NSCaseInsensitiveSearch | NSDiacriticInsensitiveSearch].location == NSNotFound)
            return NO;
        if ((ageMin || ageMax) && !InRange([r[@"age"] doubleValue], ageMin, ageMax))
            return NO;
        if (nation >= 0 && p->nation != nation)
            return NO;
        if (contract == -1 && p->club >= 0)
            return NO;
        if (contract >= 0 && (p->club < 0 || p->contract_type != contract))
            return NO;
        return YES;
    };

    if (_list == LIST_CLUBS) {
        NSNumber *repMin = [self num:@"reputation_min"], *repMax = [self num:@"reputation_max"];
        NSNumber *attMin = [self num:@"attAvg_min"], *attMax = [self num:@"attAvg_max"];
        NSNumber *capMin = [self num:@"capacity_min"], *capMax = [self num:@"capacity_max"];
        NSNumber *trMin = [self num:@"training_min"], *trMax = [self num:@"training_max"];
        NSNumber *yoMin = [self num:@"youth_min"], *yoMax = [self num:@"youth_max"];
        NSNumber *balMin = [self num:@"balance_min"], *balMax = [self num:@"balance_max"];
        NSNumber *tfMin = [self num:@"transfer_min"], *tfMax = [self num:@"transfer_max"];
        NSNumber *wbMin = [self num:@"wageBudget_min"], *wbMax = [self num:@"wageBudget_max"];
        return ^BOOL(NSDictionary *r) {
            const fm_club *c = &db->clubs[[r[@"idx"] unsignedLongValue]];
            if (name.length && [r[@"name"] rangeOfString:name options:NSCaseInsensitiveSearch | NSDiacriticInsensitiveSearch].location == NSNotFound)
                return NO;
            if (nation >= 0 && c->nation != nation)
                return NO;
            if (!InRange(c->reputation, repMin, repMax) || !InRange(c->att_avg, attMin, attMax) ||
                !InRange(c->capacity, capMin, capMax) || !InRange(c->training, trMin, trMax) || !InRange(c->youth, yoMin, yoMax) ||
                !InRange(fm_money(c->transfer_remaining, rate), tfMin, tfMax))
                return NO;
            if ((balMin || balMax || wbMin || wbMax) &&
                (!c->has_finances || !InRange(fm_money(c->balance, rate), balMin, balMax) ||
                 !InRange(fm_money([data wagePounds:c->wage_budget], rate), wbMin, wbMax)))
                return NO;
            return YES;
        };
    }

    {
        int country = [self nation:@"country"];
        NSNumber *caMin = [self num:@"ca_min"], *caMax = [self num:@"ca_max"];
        NSNumber *paMin = [self num:@"pa_min"], *paMax = [self num:@"pa_max"];
        NSNumber *rhMin = [self num:@"repHome_min"], *rhMax = [self num:@"repHome_max"];
        NSNumber *rcMin = [self num:@"repCur_min"], *rcMax = [self num:@"repCur_max"];
        NSNumber *rwMin = [self num:@"repWorld_min"], *rwMax = [self num:@"repWorld_max"];
        NSNumber *wMin = [self num:@"wage_min"], *wMax = [self num:@"wage_max"];
        BOOL (^countryOK)(const fm_person *) = ^BOOL(const fm_person *p) {
            int32_t club = p->club >= 0 ? p->club : p->employer_club;
            return country < 0 || (club >= 0 && db->clubs[club].nation == country);
        };
        BOOL (^moneyOK)(const fm_person *, NSNumber *, NSNumber *) = ^BOOL(const fm_person *p, NSNumber *mn, NSNumber *mx) {
            return (!mn && !mx) || (p->club >= 0 && InRange(fm_money([data wagePounds:p->wage], rate), mn, mx));
        };

        if (_list == LIST_STAFF) {
            NSInteger job = [self choice:@"job"];
            NSString *jobName = job > 0 ? _jobs[(NSUInteger)job - 1] : nil;
            NSNumber *bMin = [self num:@"best_min"], *bMax = [self num:@"best_max"];
            struct { uint8_t v[FM_STAR_COUNT]; } minStars; /* un tableau nu ne peut pas être capturé par un bloc */
            BOOL anyStar = NO;
            int k;
            for (k = 0; k < FM_STAR_COUNT; k++) {
                minStars.v[k] = (uint8_t)[self choice:[NSString stringWithFormat:@"star%d", k]];
                anyStar |= minStars.v[k] > 0;
            }
            return ^BOOL(NSDictionary *r) {
                const fm_person *p = &db->people[[r[@"idx"] unsignedLongValue]];
                double st[FM_ST_COUNT], best = 0;
                uint8_t s[FM_STAR_COUNT];
                int i;
                if (!personOK(r, p) || !countryOK(p) || !moneyOK(p, wMin, wMax))
                    return NO;
                if (jobName && ![r[@"job"] isEqualToString:jobName])
                    return NO;
                if (!InRange(p->staff.ca, caMin, caMax) || !InRange(p->staff.pa, paMin, paMax) ||
                    !InRange(p->staff.rep_home, rhMin, rhMax) || !InRange(p->staff.rep_current, rcMin, rcMax) ||
                    !InRange(p->staff.rep_world, rwMin, rwMax))
                    return NO;
                if (bMin || bMax) {
                    fm_staff_ratings(p, st);
                    for (i = 0; i < FM_ST_COUNT; i++)
                        best = MAX(best, st[i]);
                    if (!InRange(best, bMin, bMax))
                        return NO;
                }
                if (anyStar) {
                    fm_staff_stars(p, s);
                    for (i = 0; i < FM_STAR_COUNT; i++)
                        if (s[i] < minStars.v[i])
                            return NO;
                }
                return YES;
            };
        }

        /* Joueurs */
        {
            NSInteger ratingPos = [self choice:@"ratingPos"]; /* 0 : meilleur poste, sinon poste (FR exclu) */
            int pos = ratingPos <= 0 ? -1 : (int)(ratingPos <= FM_POS_FR ? ratingPos - 1 : ratingPos);
            NSNumber *rMin = [self num:@"rating_min"], *rMax = [self num:@"rating_max"];
            NSNumber *dMin = [self num:@"diff_min"], *dMax = [self num:@"diff_max"];
            NSNumber *vMin = [self num:@"value_min"], *vMax = [self num:@"value_max"];
            NSNumber *sMin = [self num:@"sale_min"], *sMax = [self num:@"sale_max"];
            NSInteger squad = [self choice:@"squad"];
            BOOL bosman = [_ctl[@"bosman"] state] == NSOnState;
            fm_date gd = db->game_date;
            /* Départ libre : fin de contrat dans les 6 mois suivant la date de jeu */
            long limit = (gd.year + (gd.month + 6 > 12)) * 10000L + ((gd.month + 5) % 12 + 1) * 100L + gd.day;
            NSMutableArray *wanted = [NSMutableArray array];
            int k;
            for (k = 0; k < FM_POS_COUNT; k++)
                if (k != FM_POS_FR && [_ctl[[@"pos_" stringByAppendingString:PosNames[k]]] state] == NSOnState)
                    [wanted addObject:@(k)];
            return ^BOOL(NSDictionary *r) {
                const fm_person *p = &db->people[[r[@"idx"] unsignedLongValue]];
                if (!personOK(r, p) || !countryOK(p) || !moneyOK(p, wMin, wMax))
                    return NO;
                if (!InRange(p->player.ca, caMin, caMax) || !InRange(p->player.pa, paMin, paMax) ||
                    !InRange(p->player.pa - p->player.ca, dMin, dMax) ||
                    !InRange(p->player.rep_home, rhMin, rhMax) || !InRange(p->player.rep_current, rcMin, rcMax) ||
                    !InRange(p->player.rep_world, rwMin, rwMax) ||
                    !InRange(fm_money(p->value, rate), vMin, vMax) || !InRange(fm_money(p->sale_value, rate), sMin, sMax))
                    return NO;
                if (squad > 0 && (p->club < 0 || p->squad_status != squad))
                    return NO;
                if (bosman) {
                    fm_date e = p->contract_end;
                    if (p->club < 0 || !e.year || e.year * 10000L + e.month * 100L + e.day > limit)
                        return NO;
                }
                if (wanted.count) {
                    BOOL any = NO;
                    for (NSNumber *w in wanted)
                        any |= p->pos[w.intValue] >= 15;
                    if (!any)
                        return NO;
                }
                if (rMin || rMax) {
                    double v;
                    if (pos < 0) {
                        v = [r[@"best"] doubleValue];
                    } else {
                        double g[FM_RT_COUNT];
                        fm_player_ratings(p, data.rtn, g);
                        v = fm_position_rating(g[fm_pos_rating_row[pos]], p->pos[pos]);
                        if (pos == FM_POS_ST)
                            v = MAX(v, fm_position_rating(g[FM_RT_TS], p->pos[pos]));
                    }
                    if (!InRange(v, rMin, rMax))
                        return NO;
                }
                return YES;
            };
        }
    }
}

@end
