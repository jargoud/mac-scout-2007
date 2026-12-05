#import "FMData.h"

static NSString *Str(fm_str s)
{
    return s.n ? [NSString stringWithCharacters:s.s length:s.n] : @"";
}

static NSDate *Date(fm_date d)
{
    static NSCalendar *cal;
    static dispatch_once_t once;
    NSDateComponents *c;

    if (!d.year)
        return nil;
    dispatch_once(&once, ^{
        cal = [[NSCalendar alloc] initWithCalendarIdentifier:NSCalendarIdentifierGregorian];
        cal.timeZone = [NSTimeZone timeZoneForSecondsFromGMT:0];
    });
    c = [NSDateComponents new];
    c.year = d.year;
    c.month = d.month;
    c.day = d.day;
    return [cal dateFromComponents:c];
}

static NSNumber *Age(fm_date birth, fm_date now)
{
    int a;
    if (!birth.year || !now.year)
        return nil;
    a = now.year - birth.year;
    if (now.month < birth.month || (now.month == birth.month && now.day < birth.day))
        a--;
    return @(a);
}

/* SPEC A.7.5 : libellés des postes */
static NSString *JobName(uint8_t job)
{
    switch (job) {
    case 0: return @"";
    case 1: return @"Joueur";
    case 2: case 36: return @"Entraîneur";
    case 3: return @"Joueur / Entraîneur";
    case 4: return @"Président";
    case 6: return @"Directeur";
    case 8: return @"Directeur général";
    case 10: return @"Directeur sportif";
    case 12: return @"Kiné";
    case 14: return @"Recruteur";
    case 16: return @"Manager";
    case 17: return @"Joueur / Manager";
    case 20: return @"Adjoint";
    case 21: return @"Joueur / Adjoint";
    case 22: return @"Consultant";
    case 24: return @"General manager";
    case 26: return @"Préparateur physique";
    case 27: return @"Joueur / Préparateur physique";
    case 34: return @"Entraîneur des gardiens";
    case 35: return @"Joueur / Entraîneur des gardiens";
    case 38: return @"Manager des jeunes";
    case 39: return @"Joueur / Manager des jeunes";
    case 48: return @"Entraîneur des jeunes";
    case 49: return @"Joueur / Entraîneur des jeunes";
    case 54: return @"Entraîneur équipe première";
    case 55: return @"Joueur / Entraîneur équipe première";
    case 148: case 162: return @"Manager intérimaire";
    default: return [NSString stringWithFormat:@"%u", job];
    }
}

/* Postes maîtrisés : familiarité ≥ 15, ou ≥ 10 si aucun n'atteint 15 (SPEC A.4.7).
 * ponytail: liste simple « DC, DR » au lieu du libellé compacté « D RC » de l'original. */
static NSString *Positions(const fm_person *p)
{
    static NSString *const names[FM_POS_COUNT] = { @"GK", @"SW", @"FR", @"DL", @"DC", @"DR", @"DM", @"ML",
                                                   @"MC", @"MR", @"AML", @"AMC", @"AMR", @"ST", @"WBL", @"WBR" };
    NSMutableArray *out = [NSMutableArray array];
    int k, min = 10;

    for (k = 0; k < FM_POS_COUNT; k++)
        if (k != FM_POS_FR && p->pos[k] >= 15)
            min = 15;
    for (k = 0; k < FM_POS_COUNT; k++)
        if (k != FM_POS_FR && p->pos[k] >= min)
            [out addObject:names[k]];
    return [out componentsJoinedByString:@", "];
}

@implementation FMData {
    fm_db *_db;
    fm_rtn _rtn;
}

- (const fm_rtn *)rtn
{
    return &_rtn;
}

+ (NSString *)string:(fm_str)s
{
    return Str(s);
}

+ (NSString *)jobName:(uint8_t)job
{
    return JobName(job);
}

+ (NSString *)positionsOf:(const fm_person *)p
{
    return Positions(p);
}

+ (NSString *)transferStatus:(uint8_t)flags full:(BOOL)full
{
    static const uint8_t bits[] = { FM_TR_LISTED, FM_TR_LOAN_LISTED, FM_TR_LISTED_REQUEST, FM_TR_UNAVAILABLE, FM_TR_LOAN_UNAVAILABLE };
    static NSString *const longs[] = { @"Sur la liste des transferts", @"Sur la liste des prêts", @"Liste des transferts (à sa demande)",
                                       @"Indisponible pour un transfert", @"Indisponible pour un prêt" };
    static NSString *const shorts[] = { @"Transferts", @"Prêts", @"Transferts (demande)", @"Indisp. transfert", @"Indisp. prêt" };
    NSMutableArray *a = [NSMutableArray array];
    size_t k;
    for (k = 0; k < sizeof bits; k++)
        if (flags & bits[k])
            [a addObject:full ? longs[k] : shorts[k]];
    return [a componentsJoinedByString:@", "];
}

- (NSNumber *)ageOf:(fm_date)birth
{
    return Age(birth, _db->game_date);
}

- (NSString *)personName:(const fm_person *)p
{
    return p->common.n ? Str(p->common) : [NSString stringWithFormat:@"%@ %@", Str(p->first), Str(p->last)];
}

- (NSString *)moneyString:(int64_t)pounds
{
    static NSNumberFormatter *f;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        f = [NSNumberFormatter new];
        f.numberStyle = NSNumberFormatterDecimalStyle;
        f.maximumFractionDigits = 0;
    });
    return [NSString stringWithFormat:@"%@ %@", [f stringFromNumber:@(fm_money(pounds, _rate))], _currencySymbol];
}

- (int64_t)wagePounds:(int64_t)poundsPerWeek
{
    return _wagePerMonth ? poundsPerWeek * 52 / 12 : poundsPerWeek;
}

- (NSString *)wageString:(int64_t)poundsPerWeek
{
    return [NSString stringWithFormat:@"%@ / %@", [self moneyString:[self wagePounds:poundsPerWeek]], [self wageUnit]];
}

- (NSString *)wageUnit
{
    return _wagePerMonth ? @"mois" : @"semaine";
}

- (void)dealloc
{
    fm_db_free(_db);
}

+ (NSString *)stringFromDate:(fm_date)d
{
    return d.year ? [NSString stringWithFormat:@"%02u.%02u.%u", d.day, d.month, d.year] : @"";
}

- (NSString *)clubName:(int32_t)idx
{
    return idx >= 0 && (size_t)idx < _db->n_clubs ? Str(_db->clubs[idx].name) : @"";
}

- (NSString *)nationName:(int32_t)idx
{
    return idx >= 0 && (size_t)idx < _db->n_nations ? Str(_db->nations[idx].name) : @"";
}

- (NSNumber *)money:(int64_t)pounds
{
    return @(fm_money(pounds, _rate));
}

/* Champs communs aux joueurs et au staff */
- (NSMutableDictionary *)personRow:(const fm_person *)p index:(size_t)i
{
    NSMutableDictionary *r = [NSMutableDictionary dictionary];
    NSString *name = [self personName:p];
    int32_t club = p->club >= 0 ? p->club : p->employer_club;

    r[@"idx"] = @(i);
    r[@"uid"] = @(p->uid);
    r[@"name"] = name;
    [r setValue:Age(p->birth, _db->game_date) forKey:@"age"]; /* nil : clé absente */
    r[@"nation"] = [self nationName:p->nation];
    r[@"club"] = [self clubName:club];
    if (p->club >= 0) {
        r[@"wage"] = [self money:[self wagePounds:p->wage]];
        [r setValue:Date(p->contract_end) forKey:@"contractEnd"];
    }
    return r;
}

/* Meilleure note actuelle, tous postes confondus (SPEC 3.7, 3ter) */
static double BestRating(const fm_person *p, const fm_rtn *rtn)
{
    double g[FM_RT_COUNT], best = 0;
    int k;
    fm_player_ratings(p, rtn, g);
    for (k = 0; k < FM_POS_COUNT; k++)
        if (fm_pos_rating_row[k] >= 0)
            best = MAX(best, fm_position_rating(g[fm_pos_rating_row[k]], p->pos[k]));
    return MAX(best, fm_position_rating(g[FM_RT_TS], p->pos[FM_POS_ST]));
}

+ (BOOL)storedRtn:(fm_rtn *)rtn
{
    NSData *d = [[NSUserDefaults standardUserDefaults] dataForKey:@"rtn"];
    fm_rtn_defaults(rtn);
    if (d.length != sizeof rtn->w)
        return NO;
    memcpy(rtn->w, d.bytes, sizeof rtn->w);
    return YES;
}

- (void)applyRtn:(const fm_rtn *)rtn
{
    _rtn = *rtn;
    for (NSMutableDictionary *r in _players)
        r[@"best"] = @(BestRating(&_db->people[[r[@"idx"] unsignedLongValue]], &_rtn));
}

+ (instancetype)loadPath:(NSString *)path error:(NSString **)error
{
    NSUserDefaults *def = [NSUserDefaults standardUserDefaults];
    NSString *langDB = [def stringForKey:@"langDB"];
    uint32_t lang = [def objectForKey:@"nameLang"] ? (uint32_t)[def integerForKey:@"nameLang"] : FM_LANG_FRENCH;
    uint32_t currency = (uint32_t)[def integerForKey:@"currencyUID"]; /* 0 : euro */
    FMData *d = [FMData new];
    size_t i;
    int err, k;
    NSMutableArray *players = [NSMutableArray array], *staff = [NSMutableArray array], *clubs = [NSMutableArray array];

    d->_db = fm_db_open(path.fileSystemRepresentation, &err);
    if (!d->_db) {
        *error = err == FM_ERR_IO ? @"Fichier illisible." : @"Ce fichier n'est pas une sauvegarde FM 2007 reconnue.";
        return nil;
    }
    d->_path = [path copy];
    d->_wagePerMonth = [def boolForKey:@"wagePerMonth"];
    if (langDB.length && fm_langdb_apply(d->_db, langDB.fileSystemRepresentation, lang) != FM_OK)
        NSLog(@"lang_db.dat non appliqué : %@", langDB);

    /* Devise choisie dans les préférences, par défaut l'euro (SPEC 3.10) ; à défaut les livres de la sauvegarde */
    d->_rate = 1;
    d->_currencySymbol = @"£";
    for (i = 0; i < d->_db->n_currencies; i++) {
        const fm_currency *c = &d->_db->currencies[i];
        NSString *sym = Str(c->symbol);
        if (currency ? c->uid == currency : [sym isEqualToString:@"€"]) {
            d->_rate = c->rate;
            d->_currencySymbol = sym.length ? sym : Str(c->name);
            break;
        }
    }

    [self storedRtn:&d->_rtn];
    for (i = 0; i < d->_db->n_people; i++) {
        const fm_person *p = &d->_db->people[i];
        if (p->is_player) {
            NSMutableDictionary *r = [d personRow:p index:i];
            r[@"positions"] = Positions(p);
            r[@"ca"] = @(p->player.ca);
            r[@"pa"] = @(p->player.pa);
            r[@"best"] = @(BestRating(p, &d->_rtn));
            r[@"value"] = [d money:p->value];
            r[@"sale"] = [d money:p->sale_value];
            r[@"status"] = p->club >= 0 ? [FMData transferStatus:p->transfer_flags full:NO] : @"";
            [players addObject:r];
        }
        if (p->is_staff) {
            NSMutableDictionary *r = [d personRow:p index:i];
            double st[FM_ST_COUNT];
            static NSString *const keys[FM_ST_COUNT] = { @"manager", @"assistant", @"coach", @"scout", @"physio", @"chairman" };
            fm_staff_ratings(p, st);
            r[@"job"] = JobName(p->job);
            r[@"ca"] = @(p->staff.ca);
            r[@"pa"] = @(p->staff.pa);
            for (k = 0; k < FM_ST_COUNT; k++)
                r[keys[k]] = @(st[k]);
            [staff addObject:r];
        }
    }
    for (i = 0; i < d->_db->n_clubs; i++) {
        const fm_club *c = &d->_db->clubs[i];
        NSMutableDictionary *r = [NSMutableDictionary dictionary];
        r[@"idx"] = @(i);
        r[@"name"] = Str(c->name);
        r[@"nation"] = [d nationName:c->nation];
        r[@"reputation"] = @(c->reputation);
        if (c->founded)
            r[@"founded"] = @(c->founded);
        r[@"capacity"] = @(c->capacity);
        r[@"transferRemaining"] = [d money:c->transfer_remaining];
        if (c->has_finances) {
            r[@"balance"] = [d money:c->balance];
            r[@"wageBudget"] = [d money:[d wagePounds:c->wage_budget]];
        }
        [clubs addObject:r];
    }
    d->_players = players;
    d->_staff = staff;
    d->_clubs = clubs;
    return d;
}

@end
