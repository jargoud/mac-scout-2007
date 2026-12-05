#import "MainWindow.h"
#include <math.h>
#import "FMData.h"
#import "DetailWindow.h"
#import "SearchSheet.h"
#import "CompareWindow.h"
#import "RatingEditor.h"
#import "Preferences.h"

enum { LIST_PLAYERS, LIST_STAFF, LIST_CLUBS, LIST_COUNT };

/* Colonnes : identifiant (= clé de ligne), titre, largeur, genre (s texte, i entier, r note, m montant, d date) */
static NSArray *Columns(int list)
{
    switch (list) {
    case LIST_PLAYERS:
        return @[ @[ @"sl", @"★", @22, @"s" ], @[ @"name", @"Nom", @180, @"s" ], @[ @"age", @"Âge", @40, @"i" ], @[ @"nation", @"Nation", @110, @"s" ],
                  @[ @"club", @"Club", @150, @"s" ], @[ @"positions", @"Postes", @110, @"s" ], @[ @"best", @"Note", @60, @"r" ],
                  @[ @"ca", @"CA", @40, @"i" ], @[ @"pa", @"PA", @40, @"i" ], @[ @"value", @"Valeur", @100, @"m" ],
                  @[ @"sale", @"Valeur de vente", @100, @"m" ], @[ @"wage", @"Salaire", @80, @"m" ],
                  @[ @"contractEnd", @"Fin de contrat", @90, @"d" ], @[ @"status", @"Statut", @110, @"s" ] ];
    case LIST_STAFF:
        return @[ @[ @"sl", @"★", @22, @"s" ], @[ @"name", @"Nom", @180, @"s" ], @[ @"age", @"Âge", @40, @"i" ], @[ @"nation", @"Nation", @110, @"s" ],
                  @[ @"club", @"Club", @150, @"s" ], @[ @"job", @"Poste", @130, @"s" ], @[ @"ca", @"CA", @40, @"i" ],
                  @[ @"pa", @"PA", @40, @"i" ], @[ @"manager", @"Manager", @65, @"r" ], @[ @"assistant", @"Adjoint", @65, @"r" ],
                  @[ @"coach", @"Entraîneur", @70, @"r" ], @[ @"scout", @"Recruteur", @70, @"r" ], @[ @"physio", @"Kiné", @60, @"r" ],
                  @[ @"chairman", @"Président", @70, @"r" ], @[ @"wage", @"Salaire", @80, @"m" ],
                  @[ @"contractEnd", @"Fin de contrat", @90, @"d" ] ];
    default:
        return @[ @[ @"name", @"Nom", @200, @"s" ], @[ @"nation", @"Nation", @110, @"s" ],
                  @[ @"reputation", @"Réputation", @70, @"i" ], @[ @"founded", @"Fondation", @70, @"i" ],
                  @[ @"capacity", @"Capacité", @70, @"i" ], @[ @"balance", @"Solde", @110, @"m" ],
                  @[ @"transferRemaining", @"Budget transferts", @110, @"m" ], @[ @"wageBudget", @"Budget salaires", @110, @"m" ] ];
    }
}

/* ---- Icônes de la barre d'outils : dessinées au trait, même style et même taille (modèles monochromes) ---- */

static NSImage *Icon(NSString *ident)
{
    void (^draw)(NSBezierPath *) = nil;

    if ([ident isEqualToString:@"open"] || [ident isEqualToString:@"openSL"])
        draw = ^(NSBezierPath *p) { /* dossier */
            [p moveToPoint:NSMakePoint(2, 3.5)];
            [p lineToPoint:NSMakePoint(16, 3.5)];
            [p lineToPoint:NSMakePoint(16, 12.5)];
            [p lineToPoint:NSMakePoint(8.5, 12.5)];
            [p lineToPoint:NSMakePoint(7, 14.5)];
            [p lineToPoint:NSMakePoint(2, 14.5)];
            [p closePath];
        };
    else if ([ident isEqualToString:@"reload"])
        draw = ^(NSBezierPath *p) { /* flèche circulaire dans le sens horaire : arc de 300°, pointe en haut */
            const double end = 105 * M_PI / 180, r = 6;
            NSPoint e = NSMakePoint(9 + r * cos(end), 9 + r * sin(end));
            double t = end - M_PI / 2 + 0.3; /* direction moyenne de l'arc sur la longueur de la pointe */
            [p appendBezierPathWithArcWithCenter:NSMakePoint(9, 9) radius:r startAngle:45 endAngle:105 clockwise:YES];
            [p moveToPoint:NSMakePoint(e.x - 3.5 * cos(t - 0.65), e.y - 3.5 * sin(t - 0.65))];
            [p lineToPoint:e];
            [p lineToPoint:NSMakePoint(e.x - 3.5 * cos(t + 0.65), e.y - 3.5 * sin(t + 0.65))];
        };
    else if ([ident isEqualToString:@"export"] || [ident isEqualToString:@"saveSL"])
        draw = ^(NSBezierPath *p) { /* bac et flèche vers le haut */
            [p moveToPoint:NSMakePoint(4, 9)];
            [p lineToPoint:NSMakePoint(4, 3)];
            [p lineToPoint:NSMakePoint(14, 3)];
            [p lineToPoint:NSMakePoint(14, 9)];
            [p moveToPoint:NSMakePoint(9, 6)];
            [p lineToPoint:NSMakePoint(9, 16)];
            [p moveToPoint:NSMakePoint(6, 13)];
            [p lineToPoint:NSMakePoint(9, 16)];
            [p lineToPoint:NSMakePoint(12, 13)];
        };
    else if ([ident isEqualToString:@"importSL"])
        draw = ^(NSBezierPath *p) { /* bac et flèche vers le bas */
            [p moveToPoint:NSMakePoint(4, 9)];
            [p lineToPoint:NSMakePoint(4, 3)];
            [p lineToPoint:NSMakePoint(14, 3)];
            [p lineToPoint:NSMakePoint(14, 9)];
            [p moveToPoint:NSMakePoint(9, 16)];
            [p lineToPoint:NSMakePoint(9, 6)];
            [p moveToPoint:NSMakePoint(6, 9)];
            [p lineToPoint:NSMakePoint(9, 6)];
            [p lineToPoint:NSMakePoint(12, 9)];
        };
    else if ([ident isEqualToString:@"advanced"])
        draw = ^(NSBezierPath *p) { /* loupe */
            [p appendBezierPathWithOvalInRect:NSMakeRect(2.5, 6.5, 9, 9)];
            [p moveToPoint:NSMakePoint(10.3, 7.7)];
            [p lineToPoint:NSMakePoint(15.5, 2.5)];
        };
    else if ([ident isEqualToString:@"showAll"])
        draw = ^(NSBezierPath *p) { /* croix cerclée */
            [p appendBezierPathWithOvalInRect:NSMakeRect(2, 2, 14, 14)];
            [p moveToPoint:NSMakePoint(6.5, 6.5)];
            [p lineToPoint:NSMakePoint(11.5, 11.5)];
            [p moveToPoint:NSMakePoint(6.5, 11.5)];
            [p lineToPoint:NSMakePoint(11.5, 6.5)];
        };
    else if ([ident isEqualToString:@"onlySL"])
        draw = ^(NSBezierPath *p) { /* étoile, comme la colonne ★ */
            int k;
            for (k = 0; k < 10; k++) {
                double a = M_PI / 2 + k * M_PI / 5, r = k % 2 ? 3.2 : 7.5;
                NSPoint pt = NSMakePoint(9 + r * cos(a), 8.6 + r * sin(a));
                if (k == 0)
                    [p moveToPoint:pt];
                else
                    [p lineToPoint:pt];
            }
            [p closePath];
        };
    else if ([ident isEqualToString:@"myClub"])
        draw = ^(NSBezierPath *p) { /* écusson */
            [p moveToPoint:NSMakePoint(9, 2)];
            [p curveToPoint:NSMakePoint(3, 11) controlPoint1:NSMakePoint(5, 4) controlPoint2:NSMakePoint(3, 7)];
            [p lineToPoint:NSMakePoint(3, 15)];
            [p lineToPoint:NSMakePoint(15, 15)];
            [p lineToPoint:NSMakePoint(15, 11)];
            [p curveToPoint:NSMakePoint(9, 2) controlPoint1:NSMakePoint(15, 7) controlPoint2:NSMakePoint(13, 4)];
            [p closePath];
        };
    else if ([ident isEqualToString:@"addSL"] || [ident isEqualToString:@"removeSL"]) {
        BOOL add = [ident isEqualToString:@"addSL"];
        draw = ^(NSBezierPath *p) { /* plus ou moins */
            [p moveToPoint:NSMakePoint(3, 9)];
            [p lineToPoint:NSMakePoint(15, 9)];
            if (add) {
                [p moveToPoint:NSMakePoint(9, 3)];
                [p lineToPoint:NSMakePoint(9, 15)];
            }
        };
    } else if ([ident isEqualToString:@"compare"])
        draw = ^(NSBezierPath *p) { /* deux colonnes */
            [p appendBezierPathWithRoundedRect:NSMakeRect(2, 3, 6, 12) xRadius:1.5 yRadius:1.5];
            [p appendBezierPathWithRoundedRect:NSMakeRect(10, 3, 6, 12) xRadius:1.5 yRadius:1.5];
        };
    if (!draw)
        return nil;
    {
        NSImage *img = [NSImage imageWithSize:NSMakeSize(18, 18) flipped:NO drawingHandler:^BOOL(NSRect r) {
            NSBezierPath *p = [NSBezierPath bezierPath];
            p.lineWidth = 1.5;
            p.lineCapStyle = NSRoundLineCapStyle;
            p.lineJoinStyle = NSRoundLineJoinStyle;
            [[NSColor blackColor] setStroke];
            draw(p);
            [p stroke];
            return YES;
        }];
        img.template = YES;
        return img;
    }
}

static NSString *const ListNames[LIST_COUNT] = { @"joueurs", @"membres du staff", @"clubs" };

@implementation MainWindow {
    FMData *_data;
    NSTableView *_tables[LIST_COUNT];
    NSScrollView *_scrolls[LIST_COUNT];
    NSMutableArray *_shown[LIST_COUNT];
    FMRowFilter _filter[LIST_COUNT];     /* résultat de la dernière recherche, nil : tout */
    SearchSheet *_sheets[LIST_COUNT];    /* gardées pour conserver les critères saisis */
    NSMutableOrderedSet *_shortlist;     /* « Ma shortlist » : UID, mémorisés dans les préférences */
    BOOL _onlyShortlist, _onlyMyClub;    /* filtres exclusifs l'un de l'autre */
    NSButton *_shortlistButton, *_myClubButton, *_searchButton; /* boutons à deux états : enfoncés quand le filtre est actif */
    NSToolbarItem *_myClubItem; /* son libellé suit l'état du bouton */
    int32_t _loanClub;          /* mon club pour la couleur des prêts, mis à jour à chaque actualisation ; -1 : aucun */
    int _list;
    NSSegmentedControl *_selector;
    NSSearchField *_search;
    NSTextField *_status;
    NSProgressIndicator *_spinner;
    NSNumberFormatter *_money, *_rating;
    NSDateFormatter *_date;
}

- (instancetype)init
{
    NSWindow *w = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 1240, 680)
                                              styleMask:NSTitledWindowMask | NSClosableWindowMask |
                                                        NSMiniaturizableWindowMask | NSResizableWindowMask
                                                backing:NSBackingStoreBuffered
                                                  defer:NO];
    NSToolbar *tb;
    NSView *content = w.contentView;
    int k;

    self = [super initWithWindow:w];
    w.title = @"Mac Scout 2007";
    _shortlist = [NSMutableOrderedSet orderedSetWithArray:[[NSUserDefaults standardUserDefaults] arrayForKey:@"myShortlist"] ?: @[]];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(addFromDetail:)
                                                 name:FMAddToShortlistNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(compareFromDetail:)
                                                 name:FMCompareWithSelectionNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(showSquad:)
                                                 name:FMShowSquadNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(setMyClub:)
                                                 name:FMSetMyClubNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(rtnChanged:)
                                                 name:FMRtnChangedNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(prefsChanged:)
                                                 name:FMPrefsChangedNotification object:nil];
    w.minSize = NSMakeSize(640, 320);
    [w center];
    w.frameAutosaveName = @"main";
    /* la barre d'outils complète demande environ 1 240 points : on élargit une fenêtre mémorisée trop étroite */
    if (w.frame.size.width < 1240 && w.screen.visibleFrame.size.width >= 1240) {
        NSRect f = w.frame;
        f.size.width = 1240;
        f.origin.x = MAX(NSMinX(w.screen.visibleFrame), MIN(f.origin.x, NSMaxX(w.screen.visibleFrame) - 1240));
        [w setFrame:f display:NO];
    }

    _rating = [NSNumberFormatter new];
    _rating.numberStyle = NSNumberFormatterDecimalStyle;
    _rating.minimumFractionDigits = _rating.maximumFractionDigits = 2;
    _date = [NSDateFormatter new];
    _date.dateFormat = @"dd.MM.yyyy";
    _date.timeZone = [NSTimeZone timeZoneForSecondsFromGMT:0];

    /* Barre d'état */
    _status = [[NSTextField alloc] initWithFrame:NSMakeRect(8, 3, 900, 17)];
    _status.bezeled = NO;
    _status.drawsBackground = NO;
    _status.editable = NO;
    _status.selectable = NO;
    _status.font = [NSFont systemFontOfSize:11];
    _status.autoresizingMask = NSViewWidthSizable;
    _status.stringValue = @"Aucune partie chargée. Fichier > Charger une partie… (⌘O)";
    [content addSubview:_status];
    _spinner = [[NSProgressIndicator alloc] initWithFrame:NSMakeRect(1100 - 24, 3, 16, 16)];
    _spinner.style = NSProgressIndicatorSpinningStyle;
    _spinner.controlSize = NSSmallControlSize;
    _spinner.displayedWhenStopped = NO;
    _spinner.autoresizingMask = NSViewMinXMargin;
    [content addSubview:_spinner];

    for (k = 0; k < LIST_COUNT; k++)
        [self buildTable:k in:content];
    [self showListIndex:(int)[[NSUserDefaults standardUserDefaults] integerForKey:@"list"]];

    /* Barre d'outils */
    _selector = [NSSegmentedControl new];
    _selector.segmentCount = LIST_COUNT;
    [_selector setLabel:@"Joueurs" forSegment:0];
    [_selector setLabel:@"Staff" forSegment:1];
    [_selector setLabel:@"Clubs" forSegment:2];
    _selector.target = self;
    _selector.action = @selector(showList:);
    [_selector sizeToFit];
    _selector.selectedSegment = _list;
    _search = [[NSSearchField alloc] initWithFrame:NSMakeRect(0, 0, 200, 22)];
    _search.target = self;
    _search.action = @selector(filter:);
    [_search.cell setPlaceholderString:@"Recherche par nom"];
    /* identifiant changé : la disposition enregistrée par l'ancienne barre est ignorée */
    tb = [[NSToolbar alloc] initWithIdentifier:@"main4"];
    tb.delegate = self;
    if (@available(macOS 10.14, *)) /* sélecteur au milieu de la fenêtre ; sous 10.11, les espaces flexibles suffisent */
        tb.centeredItemIdentifier = @"lists";
    tb.displayMode = NSToolbarDisplayModeIconAndLabel;
    tb.allowsUserCustomization = YES;
    tb.autosavesConfiguration = YES;
    w.toolbar = tb;
    return self;
}

- (void)buildTable:(int)list in:(NSView *)content
{
    NSRect r = content.bounds;
    NSScrollView *sv = [[NSScrollView alloc] initWithFrame:NSMakeRect(0, 22, r.size.width, r.size.height - 22)];
    NSTableView *tv = [[NSTableView alloc] initWithFrame:sv.bounds];
    NSMenu *headerMenu = [NSMenu new];

    for (NSArray *c in Columns(list)) {
        NSTableColumn *col = [[NSTableColumn alloc] initWithIdentifier:c[0]];
        NSString *kind = c[3];
        BOOL text = [kind isEqualToString:@"s"];
        col.title = c[1];
        col.width = [c[2] doubleValue];
        col.minWidth = 30;
        col.headerToolTip = c[1];
        /* Textes croissants d'abord, nombres décroissants d'abord */
        if (![c[0] isEqualToString:@"sl"])
            col.sortDescriptorPrototype = [NSSortDescriptor sortDescriptorWithKey:c[0] ascending:text
                                                                         selector:text ? @selector(localizedStandardCompare:) : @selector(compare:)];
        else
            col.headerToolTip = @"Dans ma shortlist";
        if (!text) {
            [col.dataCell setAlignment:NSRightTextAlignment];
            [col.headerCell setAlignment:NSRightTextAlignment];
        }
        if ([kind isEqualToString:@"r"])
            [col.dataCell setFormatter:_rating];
        else if ([kind isEqualToString:@"d"])
            [col.dataCell setFormatter:_date];
        else if ([kind isEqualToString:@"m"])
            [col.dataCell setFormatter:[self moneyFormatter]];
        [col.dataCell setLineBreakMode:NSLineBreakByTruncatingTail];
        [tv addTableColumn:col];
    }
    tv.usesAlternatingRowBackgroundColors = YES;
    tv.allowsMultipleSelection = YES;
    tv.columnAutoresizingStyle = NSTableViewNoColumnAutoresizing;
    tv.dataSource = self;
    tv.delegate = self;
    tv.target = self;
    tv.doubleAction = @selector(openRow:);
    headerMenu.delegate = self;
    tv.headerView.menu = headerMenu;
    /* SPEC 3ter : largeur, ordre et visibilité des colonnes mémorisés */
    tv.autosaveName = [NSString stringWithFormat:@"list%d", list];
    tv.autosaveTableColumns = YES;
    if (!tv.sortDescriptors.count) { /* tri initial : meilleure note, note de manager, réputation */
        NSString *key = list == LIST_PLAYERS ? @"best" : list == LIST_STAFF ? @"manager" : @"reputation";
        tv.sortDescriptors = @[ [tv tableColumnWithIdentifier:key].sortDescriptorPrototype ];
    }

    sv.documentView = tv;
    sv.hasVerticalScroller = YES;
    sv.hasHorizontalScroller = YES;
    sv.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    sv.hidden = YES;
    [content addSubview:sv];
    _tables[list] = tv;
    _scrolls[list] = sv;
    _shown[list] = [NSMutableArray array];
}

- (NSNumberFormatter *)moneyFormatter
{
    if (!_money) {
        _money = [NSNumberFormatter new];
        _money.numberStyle = NSNumberFormatterDecimalStyle;
        _money.maximumFractionDigits = 0;
    }
    return _money;
}

/* ---- Listes ---- */

- (IBAction)showList:(id)sender
{
    NSInteger tag = sender == _selector ? _selector.selectedSegment : [sender tag];
    [self showListIndex:(int)tag];
}

- (void)showListIndex:(int)list
{
    int k;
    if (list < 0 || list >= LIST_COUNT)
        list = LIST_PLAYERS;
    _list = list;
    for (k = 0; k < LIST_COUNT; k++)
        _scrolls[k].hidden = k != list;
    _selector.selectedSegment = list;
    [[NSUserDefaults standardUserDefaults] setInteger:list forKey:@"list"];
    [self.window makeFirstResponder:_tables[list]];
    [self refresh:list];
}

- (NSArray *)allRows:(int)list
{
    return list == LIST_PLAYERS ? _data.players : list == LIST_STAFF ? _data.staff : _data.clubs;
}

/* Filtre (recherche rapide) puis tri, pour une liste */
- (void)refresh:(int)list
{
    NSString *q = _search.stringValue;
    NSMutableArray *rows = _shown[list];

    [rows removeAllObjects];
    FMRowFilter f = _filter[list];
    int32_t club = _onlyMyClub ? [self myClub] : -1;
    _loanClub = [self myClub];
    for (NSDictionary *r in [self allRows:list])
        if ((!q.length || [r[@"name"] rangeOfString:q options:NSCaseInsensitiveSearch | NSDiacriticInsensitiveSearch].location != NSNotFound) &&
            (!f || f(r)) && (!_onlyShortlist || list == LIST_CLUBS || [_shortlist containsObject:r[@"uid"]]) &&
            (club < 0 || (list == LIST_CLUBS ? [r[@"idx"] intValue] == club : [self person:r inClub:club])))
            [rows addObject:r];
    [rows sortUsingDescriptors:_tables[list].sortDescriptors];
    [_tables[list] reloadData];
    [self updateStatus];
}

- (void)filter:(id)sender
{
    [self refresh:_list];
}

- (void)updateStatus
{
    int32_t club = [self myClub];
    BOOL sl = _onlyShortlist && _list != LIST_CLUBS, mc = _onlyMyClub && club >= 0, found = _filter[_list] != nil;
    NSString *base = sl ? @"ma shortlist" : mc ? [@"mon club, " stringByAppendingString:[FMData string:_data.db->clubs[club].name]] : nil;
    NSString *mode = base && found ? [base stringByAppendingString:@", filtrée par la recherche"]
                   : base ? base : found ? @"résultat de recherche" : @"tous";

    _shortlistButton.state = sl ? NSOnState : NSOffState;
    _myClubButton.state = mc ? NSOnState : NSOffState;
    _myClubButton.enabled = _myClubItem.enabled = club >= 0; /* grisé tant qu'aucun club de la partie n'est défini comme mon club */
    _searchButton.state = found ? NSOnState : NSOffState;
    if (!_data)
        return;
    _status.stringValue = [NSString stringWithFormat:@"%@  —  %lu %@  —  Affichage : %@  —  %@",
                                                     _data.path.lastPathComponent, (unsigned long)_shown[_list].count,
                                                     ListNames[_list], mode, [FMData stringFromDate:_data.db->game_date]];
}

/* Bouton de barre d'outils à deux états (NSToolbarItem n'a pas d'état affiché) */
/* Tous les boutons d'icône de la barre ont la même forme et la même taille d'image (18 points) */
- (NSButton *)toolButton:(NSImage *)image action:(SEL)action toggle:(BOOL)toggle
{
    NSButton *b = [[NSButton alloc] initWithFrame:NSMakeRect(0, 0, 40, 25)];
    NSImage *img = [image copy];
    img.size = NSMakeSize(18, 18);
    b.buttonType = toggle ? NSPushOnPushOffButton : NSMomentaryPushInButton;
    b.bezelStyle = NSTexturedRoundedBezelStyle;
    b.image = img;
    b.imagePosition = NSImageOnly;
    b.target = self;
    b.action = action;
    return b;
}

- (NSButton *)toggleButton:(NSString *)image action:(SEL)action
{
    return [self toolButton:[NSImage imageNamed:image] action:action toggle:YES];
}

- (NSInteger)numberOfRowsInTableView:(NSTableView *)tv
{
    int k;
    for (k = 0; k < LIST_COUNT; k++)
        if (tv == _tables[k])
            return (NSInteger)_shown[k].count;
    return 0;
}

- (id)tableView:(NSTableView *)tv objectValueForTableColumn:(NSTableColumn *)col row:(NSInteger)row
{
    int k;
    for (k = 0; k < LIST_COUNT; k++)
        if (tv == _tables[k]) {
            NSDictionary *r = _shown[k][(NSUInteger)row];
            if ([col.identifier isEqualToString:@"sl"])
                return [_shortlist containsObject:r[@"uid"]] ? @"★" : @"";
            return r[col.identifier];
        }
    return nil;
}

/* Joueur prêté : 0 non, 1 prêté, 2 prêt qui concerne mon club (prêté par lui ou à lui) */
- (int)loanKind:(NSTableView *)tv row:(NSInteger)row person:(const fm_person **)pp
{
    const fm_person *p;
    if (tv != _tables[LIST_PLAYERS] || row < 0 || (NSUInteger)row >= _shown[LIST_PLAYERS].count)
        return 0;
    p = &_data.db->people[[_shown[LIST_PLAYERS][(NSUInteger)row][@"idx"] unsignedLongValue]];
    if (pp)
        *pp = p;
    if (p->club < 0 || p->employer_club < 0 || p->club == p->employer_club)
        return 0;
    return _loanClub >= 0 && (p->club == _loanClub || p->employer_club == _loanClub) ? 2 : 1;
}

/* Couleur du texte des joueurs prêtés : bleu, orange si mon club est concerné ; couleur normale sur la ligne sélectionnée */
- (void)tableView:(NSTableView *)tv willDisplayCell:(id)cell forTableColumn:(NSTableColumn *)col row:(NSInteger)row
{
    int loan;
    if (![cell isKindOfClass:[NSTextFieldCell class]])
        return;
    loan = [tv isRowSelected:row] ? 0 : [self loanKind:tv row:row person:NULL];
    [cell setTextColor:loan == 2 ? [NSColor systemOrangeColor] : loan == 1 ? [NSColor systemBlueColor] : [NSColor controlTextColor]];
}

- (NSString *)tableView:(NSTableView *)tv toolTipForCell:(NSCell *)cell rect:(NSRectPointer)rect tableColumn:(NSTableColumn *)col
                    row:(NSInteger)row mouseLocation:(NSPoint)mouse
{
    const fm_person *p = NULL;
    if (![self loanKind:tv row:row person:&p])
        return nil;
    return [NSString stringWithFormat:@"Prêté par %@ à %@", [_data clubName:p->club], [_data clubName:p->employer_club]];
}

- (void)tableView:(NSTableView *)tv sortDescriptorsDidChange:(NSArray *)old
{
    int k;
    for (k = 0; k < LIST_COUNT; k++)
        if (tv == _tables[k]) {
            [_shown[k] sortUsingDescriptors:tv.sortDescriptors];
            [tv reloadData];
        }
}

/* Clic droit sur l'en-tête : afficher ou masquer les colonnes */
- (void)menuNeedsUpdate:(NSMenu *)menu
{
    NSTableView *tv = _tables[_list];
    [menu removeAllItems];
    for (NSTableColumn *col in tv.tableColumns) {
        NSMenuItem *it = [menu addItemWithTitle:col.title action:@selector(toggleColumn:) keyEquivalent:@""];
        it.target = self;
        it.representedObject = col;
        it.state = col.hidden ? NSOffState : NSOnState;
    }
}

- (void)toggleColumn:(NSMenuItem *)item
{
    NSTableColumn *col = item.representedObject;
    NSUInteger visible = 0;
    for (NSTableColumn *c in _tables[_list].tableColumns)
        visible += !c.hidden;
    if (!col.hidden && visible <= 1)
        return;
    col.hidden = !col.hidden;
}

/* ---- Chargement ---- */

- (void)loadPath:(NSString *)path completion:(void (^)(BOOL ok))done
{
    _status.stringValue = [NSString stringWithFormat:@"Chargement de %@…", path.lastPathComponent];
    [_spinner startAnimation:nil];
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NSString *error = nil;
        FMData *d = [FMData loadPath:path error:&error];
        dispatch_async(dispatch_get_main_queue(), ^{
            int k;
            [self->_spinner stopAnimation:nil];
            if (!d) {
                NSAlert *a = [NSAlert new];
                a.messageText = [NSString stringWithFormat:@"Impossible de charger « %@ ».", path.lastPathComponent];
                a.informativeText = error;
                [a beginSheetModalForWindow:self.window completionHandler:nil];
                [self updateStatus];
                if (!self->_data)
                    self->_status.stringValue = @"Aucune partie chargée.";
                if (done)
                    done(NO);
                return;
            }
            self->_data = d;
            for (k = 0; k < LIST_COUNT; k++) { /* filtres et critères liés à l'ancienne partie */
                self->_filter[k] = nil;
                self->_sheets[k] = nil;
            }
            [[NSUserDefaults standardUserDefaults] setObject:path forKey:@"lastSave"];
            [[NSDocumentController sharedDocumentController] noteNewRecentDocumentURL:[NSURL fileURLWithPath:path]];
            [self moneyFormatter].positiveSuffix = [@" " stringByAppendingString:d.currencySymbol];
            [self moneyFormatter].negativeSuffix = [@" " stringByAppendingString:d.currencySymbol];
            self.window.title = path.lastPathComponent; /* nom de la sauvegarde, à gauche de la barre */
            for (k = 0; k < LIST_COUNT; k++) {
                /* unité des salaires (préférence wagePerMonth) dans la bulle d'en-tête */
                [self->_tables[k] tableColumnWithIdentifier:@"wage"].headerToolTip = [@"Salaire / " stringByAppendingString:d.wageUnit];
                [self->_tables[k] tableColumnWithIdentifier:@"wageBudget"].headerToolTip = [@"Budget salaires / " stringByAppendingString:d.wageUnit];
                [self refresh:k];
            }
            [self updateStatus];
            if (done)
                done(YES);
        });
    });
}

- (IBAction)openDocument:(id)sender
{
    NSOpenPanel *p = [NSOpenPanel openPanel];
    NSString *last = [[NSUserDefaults standardUserDefaults] stringForKey:@"lastSave"];
    NSString *folder = [[NSUserDefaults standardUserDefaults] stringForKey:@"savesFolder"] ?: last.stringByDeletingLastPathComponent;
    p.allowedFileTypes = @[ @"fm", @"qfm" ];
    p.message = @"Choisissez une sauvegarde Football Manager 2007.";
    if (folder)
        p.directoryURL = [NSURL fileURLWithPath:folder];
    [p beginSheetModalForWindow:self.window completionHandler:^(NSInteger result) {
        if (result == NSFileHandlingPanelOKButton)
            [self loadPath:p.URL.path completion:nil];
    }];
}

- (IBAction)reloadLast:(id)sender
{
    NSString *last = [[NSUserDefaults standardUserDefaults] stringForKey:@"lastSave"];
    if (last)
        [self loadPath:last completion:nil];
    else
        [self openDocument:sender];
}

- (IBAction)chooseLangDB:(id)sender
{
    NSOpenPanel *p = [NSOpenPanel openPanel];
    p.allowedFileTypes = @[ @"dat" ];
    p.message = @"Choisissez lang_db.dat (dossier data du jeu) pour les noms en français.";
    [p beginSheetModalForWindow:self.window completionHandler:^(NSInteger result) {
        if (result != NSFileHandlingPanelOKButton)
            return;
        [[NSUserDefaults standardUserDefaults] setObject:p.URL.path forKey:@"langDB"];
        if (self->_data)
            [self loadPath:self->_data.path completion:nil];
    }];
}

/* ---- Préférences et poids des notes ---- */

- (FMData *)data
{
    return _data;
}

- (void)rtnChanged:(NSNotification *)n
{
    fm_rtn rtn;
    [FMData storedRtn:&rtn];
    [_data applyRtn:&rtn];
    [self refresh:LIST_PLAYERS];
}

/* Joueurs et staff d'un club : sous contrat avec lui ou employés par une de ses équipes */
- (BOOL)person:(NSDictionary *)r inClub:(int32_t)club
{
    const fm_person *p = &_data.db->people[[r[@"idx"] unsignedLongValue]];
    return p->club == club || p->employer_club == club;
}

- (void)showSquad:(NSNotification *)n
{
    int32_t club = [n.userInfo[@"club"] intValue];
    FMRowFilter f = ^BOOL(NSDictionary *r) {
        return [self person:r inClub:club];
    };
    if (!_data)
        return;
    _filter[LIST_PLAYERS] = f;
    _filter[LIST_STAFF] = f;
    _onlyShortlist = NO;
    _onlyMyClub = NO;
    _search.stringValue = @"";
    [self refresh:LIST_STAFF];
    [self showListIndex:LIST_PLAYERS];
    [self.window makeKeyAndOrderFront:nil];
}

- (void)prefsChanged:(NSNotification *)n
{
    if (_data)
        [self loadPath:_data.path completion:^(BOOL ok) {
            if (ok) /* fiches ouvertes : mêmes index dans la partie rechargée */
                [DetailWindow reloadAllWithData:self->_data];
        }];
}

/* ---- Ma shortlist (SPEC 3ter, 3.12) ---- */

- (NSArray *)selectedRows
{
    NSMutableArray *out = [NSMutableArray array];
    [_tables[_list].selectedRowIndexes enumerateIndexesUsingBlock:^(NSUInteger i, BOOL *stop) {
        [out addObject:self->_shown[self->_list][i]];
    }];
    return out;
}

- (void)shortlistChanged
{
    [[NSUserDefaults standardUserDefaults] setObject:_shortlist.array forKey:@"myShortlist"];
    [self refresh:LIST_PLAYERS];
    [self refresh:LIST_STAFF];
}

- (IBAction)addToShortlist:(id)sender
{
    if (_list == LIST_CLUBS)
        return;
    for (NSDictionary *r in [self selectedRows])
        [_shortlist addObject:r[@"uid"]];
    [self shortlistChanged];
}

- (IBAction)removeFromShortlist:(id)sender
{
    if (_list == LIST_CLUBS)
        return;
    for (NSDictionary *r in [self selectedRows])
        [_shortlist removeObject:r[@"uid"]];
    [self shortlistChanged];
}

- (IBAction)clearShortlist:(id)sender
{
    NSAlert *a = [NSAlert new];
    a.messageText = @"Vider ma shortlist ?";
    a.informativeText = [NSString stringWithFormat:@"%lu personnes seront retirées. Enregistrez-la d'abord si vous voulez la garder.",
                                                   (unsigned long)_shortlist.count];
    [a addButtonWithTitle:@"Vider"];
    [a addButtonWithTitle:@"Annuler"];
    [a beginSheetModalForWindow:self.window completionHandler:^(NSModalResponse r) {
        if (r != NSAlertFirstButtonReturn)
            return;
        [self->_shortlist removeAllObjects];
        [self shortlistChanged];
    }];
}

- (IBAction)toggleShortlist:(id)sender
{
    _onlyShortlist = !_onlyShortlist;
    if (_onlyShortlist)
        _onlyMyClub = NO;
    if (_onlyShortlist && _list == LIST_CLUBS)
        [self showListIndex:LIST_PLAYERS];
    [self refresh:LIST_PLAYERS];
    [self refresh:LIST_STAFF];
}

/* ---- Mon club : UID mémorisé dans les préférences ---- */

/* Indice du club dans la partie chargée, -1 si aucun ou absent de la partie */
- (int32_t)myClub
{
    NSInteger uid = [[NSUserDefaults standardUserDefaults] integerForKey:@"myClub"];
    size_t i;
    for (i = 0; uid && _data && i < _data.db->n_clubs; i++)
        if (_data.db->clubs[i].uid == (uint32_t)uid)
            return (int32_t)i;
    return -1;
}

- (void)setMyClub:(NSNotification *)n
{
    [[NSUserDefaults standardUserDefaults] setObject:n.userInfo[@"uid"] forKey:@"myClub"];
    [self refreshAll];
}

- (void)refreshAll
{
    int k;
    for (k = 0; k < LIST_COUNT; k++)
        [self refresh:k];
}

- (IBAction)toggleMyClub:(id)sender
{
    if ([self myClub] < 0)
        return;
    _onlyMyClub = !_onlyMyClub;
    if (_onlyMyClub)
        _onlyShortlist = NO;
    [self refreshAll];
}

/* replace : ouvrir (remplace ma shortlist) ; sinon importer (ajoute) */
- (BOOL)readShortlist:(NSString *)path replace:(BOOL)replace
{
    uint32_t *uids;
    size_t n, i;
    if (fm_slf_load(path.fileSystemRepresentation, &uids, &n) != FM_OK) {
        NSAlert *a = [NSAlert new];
        a.messageText = [NSString stringWithFormat:@"« %@ » n'est pas une shortlist FM lisible.", path.lastPathComponent];
        [a beginSheetModalForWindow:self.window completionHandler:nil];
        return NO;
    }
    if (replace)
        [_shortlist removeAllObjects];
    for (i = 0; i < n; i++)
        [_shortlist addObject:@(uids[i])];
    free(uids);
    [self shortlistChanged];
    return YES;
}

- (void)chooseShortlist:(BOOL)replace
{
    NSOpenPanel *p = [NSOpenPanel openPanel];
    NSString *folder = [[NSUserDefaults standardUserDefaults] stringForKey:@"shortlistsFolder"];
    p.allowedFileTypes = @[ @"slf" ];
    p.message = replace ? @"La shortlist choisie remplacera « Ma shortlist »." : @"La shortlist choisie sera ajoutée à « Ma shortlist ».";
    if (folder)
        p.directoryURL = [NSURL fileURLWithPath:folder];
    [p beginSheetModalForWindow:self.window completionHandler:^(NSInteger r) {
        if (r == NSFileHandlingPanelOKButton && [self readShortlist:p.URL.path replace:replace] && !self->_onlyShortlist)
            [self toggleShortlist:nil];
    }];
}

- (IBAction)openShortlist:(id)sender
{
    [self chooseShortlist:YES];
}

- (IBAction)importShortlist:(id)sender
{
    [self chooseShortlist:NO];
}

/* Enregistre des UID en .slf (SPEC 3.12) via un panneau d'enregistrement */
- (void)saveUIDs:(NSArray *)list name:(NSString *)name
{
    NSSavePanel *p = [NSSavePanel savePanel];
    NSString *folder = [[NSUserDefaults standardUserDefaults] stringForKey:@"shortlistsFolder"];
    p.allowedFileTypes = @[ @"slf" ];
    p.nameFieldStringValue = name;
    if (!_data) { /* SPEC 3.12 : l'identifiant de la partie vient de la sauvegarde chargée */
        NSAlert *a = [NSAlert new];
        a.messageText = @"Chargez d'abord la sauvegarde de la partie : le jeu n'importe que les shortlists de la même partie.";
        [a beginSheetModalForWindow:self.window completionHandler:nil];
        return;
    }
    if (folder)
        p.directoryURL = [NSURL fileURLWithPath:folder];
    uint32_t gameID = _data.db->game_id;
    [p beginSheetModalForWindow:self.window completionHandler:^(NSInteger r) {
        NSUInteger i, n = list.count;
        uint32_t *uids;
        NSString *title = p.URL.lastPathComponent.stringByDeletingPathExtension; /* nom affiché par le jeu */
        unichar *chars;
        int err;
        if (r != NSFileHandlingPanelOKButton)
            return;
        uids = malloc((n ? n : 1) * sizeof *uids);
        for (i = 0; i < n; i++)
            uids[i] = [list[i] unsignedIntValue];
        chars = malloc((title.length ? title.length : 1) * sizeof *chars);
        [title getCharacters:chars range:NSMakeRange(0, title.length)];
        err = fm_slf_save(p.URL.path.fileSystemRepresentation, gameID, chars, title.length, uids, n);
        free(chars);
        if (err != FM_OK)
            NSBeep();
        free(uids);
    }];
}

- (IBAction)saveShortlist:(id)sender
{
    [self saveUIDs:_shortlist.array name:@"Ma shortlist.slf"];
}

/* Liste affichée (par exemple un résultat de recherche) : enregistrée en .slf ou ajoutée à ma shortlist */
- (NSArray *)shownUIDs
{
    return _list == LIST_CLUBS ? @[] : [_shown[_list] valueForKey:@"uid"];
}

- (IBAction)saveShownAsShortlist:(id)sender
{
    [self saveUIDs:[self shownUIDs] name:@"Recherche.slf"];
}

- (IBAction)addShownToShortlist:(id)sender
{
    [_shortlist addObjectsFromArray:[self shownUIDs]];
    [self shortlistChanged];
}

- (void)addFromDetail:(NSNotification *)n
{
    [_shortlist addObject:n.userInfo[@"uid"]];
    [self shortlistChanged];
}

/* ---- Comparaison ---- */

- (void)compareIndex:(size_t)a with:(size_t)b
{
    [CompareWindow compare:a with:b data:_data];
}

- (NSWindow *)compareUIDs:(NSArray *)uids
{
    long found[2] = { -1, -1 };
    size_t i;
    int k;
    for (k = 0; k < 2 && k < (int)uids.count; k++)
        for (i = 0; i < _data.db->n_people; i++)
            if (_data.db->people[i].uid == (uint32_t)[uids[k] longLongValue])
                found[k] = (long)i;
    if (found[0] < 0 || found[1] < 0)
        return nil;
    return [CompareWindow compare:(size_t)found[0] with:(size_t)found[1] data:_data].window;
}

- (IBAction)compare:(id)sender
{
    NSArray *rows = _list == LIST_PLAYERS ? [self selectedRows] : @[];
    if (rows.count != 2) {
        NSAlert *a = [NSAlert new];
        a.messageText = @"Sélectionnez deux joueurs dans la liste des joueurs (⌘-clic), puis cliquez sur Comparer.";
        [a beginSheetModalForWindow:self.window completionHandler:nil];
        return;
    }
    [self compareIndex:[rows[0][@"idx"] unsignedLongValue] with:[rows[1][@"idx"] unsignedLongValue]];
}

- (void)compareFromDetail:(NSNotification *)n
{
    NSIndexSet *sel = _tables[LIST_PLAYERS].selectedRowIndexes;
    if (sel.count != 1) {
        NSAlert *a = [NSAlert new];
        a.messageText = @"Sélectionnez d'abord, dans la liste des joueurs, le joueur avec lequel comparer.";
        [a runModal];
        return;
    }
    [self compareIndex:[n.userInfo[@"idx"] unsignedLongValue]
                  with:[_shown[LIST_PLAYERS][sel.firstIndex][@"idx"] unsignedLongValue]];
}

/* ---- Export (SPEC 3ter : CSV, TXT, HTML) ---- */

static NSString *HTMLEscape(NSString *s)
{
    return [[[s stringByReplacingOccurrencesOfString:@"&" withString:@"&amp;"]
        stringByReplacingOccurrencesOfString:@"<" withString:@"&lt;"] stringByReplacingOccurrencesOfString:@">" withString:@"&gt;"];
}

/* Format déduit de l'extension : csv (« ; », Excel), txt (tabulations) ou html */
- (BOOL)exportTo:(NSString *)path
{
    NSString *ext = path.pathExtension.lowercaseString;
    BOOL csv = [ext isEqualToString:@"csv"], html = [ext isEqualToString:@"html"] || [ext isEqualToString:@"htm"];
    NSMutableArray *cols = [NSMutableArray array];
    NSMutableString *out = [NSMutableString string];
    NSString *(^cell)(NSString *) = ^NSString *(NSString *s) {
        if (html)
            return [NSString stringWithFormat:@"<td>%@</td>", HTMLEscape(s)];
        if (csv)
            return [NSString stringWithFormat:@"\"%@\"", [s stringByReplacingOccurrencesOfString:@"\"" withString:@"\"\""]];
        return [[s stringByReplacingOccurrencesOfString:@"\t" withString:@" "] stringByReplacingOccurrencesOfString:@"\n" withString:@" "];
    };
    NSString *sep = html ? @"" : csv ? @";" : @"\t";
    NSMutableArray *line = [NSMutableArray array];

    for (NSTableColumn *c in _tables[_list].tableColumns)
        if (!c.hidden && ![c.identifier isEqualToString:@"sl"])
            [cols addObject:c];
    if (html)
        [out appendFormat:@"<!DOCTYPE html>\n<html><head><meta charset=\"utf-8\"><title>%@</title></head><body>\n<table border=\"1\">\n<tr>",
                          HTMLEscape(self.window.title)];
    for (NSTableColumn *c in cols)
        [line addObject:html ? [NSString stringWithFormat:@"<th>%@</th>", HTMLEscape(c.title)] : cell(c.title)];
    [out appendString:[line componentsJoinedByString:sep]];
    [out appendString:html ? @"</tr>\n" : @"\r\n"];
    for (NSDictionary *r in _shown[_list]) {
        [line removeAllObjects];
        for (NSTableColumn *c in cols) {
            id v = r[c.identifier];
            NSFormatter *f = [c.dataCell formatter];
            [line addObject:cell(v ? (f ? [f stringForObjectValue:v] : [v description]) : @"")];
        }
        if (html)
            [out appendString:@"<tr>"];
        [out appendString:[line componentsJoinedByString:sep]];
        [out appendString:html ? @"</tr>\n" : @"\r\n"];
    }
    if (html)
        [out appendString:@"</table>\n</body></html>\n"];
    if (csv) /* BOM : Excel reconnaît l'UTF-8 */
        [out insertString:@"\uFEFF" atIndex:0];
    return [out writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:NULL];
}

- (IBAction)exportList:(id)sender
{
    NSSavePanel *p = [NSSavePanel savePanel];
    NSPopUpButton *format = [[NSPopUpButton alloc] initWithFrame:NSMakeRect(0, 0, 220, 26) pullsDown:NO];
    static NSString *const exts[3] = { @"csv", @"txt", @"html" };
    [format addItemsWithTitles:@[ @"CSV (tableur)", @"Texte (tabulations)", @"HTML" ]];
    format.target = self;
    format.action = @selector(exportFormatChanged:);
    p.accessoryView = format;
    p.allowedFileTypes = @[ @"csv" ];
    p.nameFieldStringValue = [NSString stringWithFormat:@"%@.csv", [ListNames[_list] capitalizedString]];
    [p beginSheetModalForWindow:self.window completionHandler:^(NSInteger r) {
        NSString *path;
        if (r != NSFileHandlingPanelOKButton)
            return;
        path = [p.URL.path.stringByDeletingPathExtension stringByAppendingPathExtension:exts[format.indexOfSelectedItem]];
        if (![self exportTo:path])
            NSBeep();
    }];
}

- (void)exportFormatChanged:(NSPopUpButton *)sender
{
    static NSString *const exts[3] = { @"csv", @"txt", @"html" };
    NSSavePanel *p = (NSSavePanel *)sender.window;
    NSString *ext = exts[sender.indexOfSelectedItem];
    p.allowedFileTypes = @[ ext ];
    p.nameFieldStringValue = [p.nameFieldStringValue.stringByDeletingPathExtension stringByAppendingPathExtension:ext];
}

/* ---- Recherches (SPEC 3ter) ---- */

- (SearchSheet *)sheet
{
    if (!_sheets[_list])
        _sheets[_list] = [[SearchSheet alloc] initWithList:_list data:_data];
    return _sheets[_list];
}

- (IBAction)search:(id)sender
{
    int list = _list;
    [self updateStatus]; /* le clic a basculé le bouton : on lui rend l'état réel du filtre */
    if (!_data)
        return;
    [[self sheet] beginForWindow:self.window completion:^(FMRowFilter f) {
        if (!f)
            return;
        self->_filter[list] = f;
        [self refresh:list];
    }];
}

- (IBAction)showAll:(id)sender
{
    _filter[_list] = nil;
    _search.stringValue = @"";
    if (_onlyMyClub || _onlyShortlist) { /* filtres communs à toutes les listes */
        _onlyMyClub = NO;
        _onlyShortlist = NO;
        [self refreshAll];
    } else
        [self refresh:_list];
}

- (NSWindow *)openSearchSheet
{
    [self search:nil];
    return _sheets[_list].window;
}

- (void)applyCriteria:(NSDictionary *)values
{
    _filter[_list] = [[self sheet] filterWithValues:values];
    [self refresh:_list];
}

- (BOOL)validateMenuItem:(NSMenuItem *)item
{
    if (item.action == @selector(search:) || item.action == @selector(exportList:) || item.action == @selector(compare:))
        return _data != nil;
    if (item.action == @selector(addToShortlist:) || item.action == @selector(removeFromShortlist:))
        return _data && _list != LIST_CLUBS && _tables[_list].selectedRowIndexes.count;
    if (item.action == @selector(toggleShortlist:))
        item.state = _onlyShortlist ? NSOnState : NSOffState;
    if (item.action == @selector(saveShownAsShortlist:) || item.action == @selector(addShownToShortlist:))
        return _data && _list != LIST_CLUBS && _shown[_list].count;
    if (item.action == @selector(clearShortlist:) || item.action == @selector(saveShortlist:))
        return _shortlist.count > 0;
    if (item.action == @selector(showAll:))
        return _filter[_list] != nil || _search.stringValue.length || _onlyMyClub || _onlyShortlist;
    if (item.action == @selector(showList:))
        item.state = item.tag == _list ? NSOnState : NSOffState;
    return YES;
}

/* ---- Barre d'outils ---- */

- (NSArray *)toolbarDefaultItemIdentifiers:(NSToolbar *)tb
{
    /* fichier et comparaison à gauche du sélecteur, filtres, mon club et shortlist à droite */
    return @[ NSToolbarFlexibleSpaceItemIdentifier, @"open", @"reload", @"export", @"compare", @"lists", @"advanced", @"showAll",
              @"myClub", @"onlySL", @"addSL", NSToolbarFlexibleSpaceItemIdentifier, @"search" ];
}

- (NSArray *)toolbarAllowedItemIdentifiers:(NSToolbar *)tb
{
    return @[ @"open", @"reload", @"lists", @"advanced", @"showAll", @"search", @"export", @"myClub", @"onlySL", @"addSL", @"removeSL",
              @"compare", @"openSL", @"importSL", @"saveSL", NSToolbarFlexibleSpaceItemIdentifier, NSToolbarSpaceItemIdentifier ];
}

- (NSToolbarItem *)toolbar:(NSToolbar *)tb itemForItemIdentifier:(NSString *)ident willBeInsertedIntoToolbar:(BOOL)flag
{
    NSToolbarItem *it = [[NSToolbarItem alloc] initWithItemIdentifier:ident];
    it.target = self;
    if ([ident isEqualToString:@"open"]) {
        it.label = @"Charger";
        it.toolTip = @"Charger une partie";
        it.image = [NSImage imageNamed:NSImageNameFolder];
        it.action = @selector(openDocument:);
    } else if ([ident isEqualToString:@"reload"]) {
        it.label = @"Recharger";
        it.toolTip = @"Recharger la dernière partie";
        it.image = [NSImage imageNamed:NSImageNameRefreshTemplate];
        it.action = @selector(reloadLast:);
    } else if ([ident isEqualToString:@"export"]) {
        it.label = @"Exporter";
        it.toolTip = @"Exporter la liste affichée (CSV, TXT, HTML)";
        it.image = [NSImage imageNamed:NSImageNameShareTemplate];
        it.action = @selector(exportList:);
    } else if ([ident isEqualToString:@"onlySL"]) {
        it.label = @"Ma shortlist";
        it.toolTip = @"Afficher seulement ma shortlist (⌘L) ; bouton enfoncé : shortlist affichée";
        _shortlistButton = [self toggleButton:NSImageNameBookmarksTemplate action:@selector(toggleShortlist:)];
        it.view = _shortlistButton;
        it.minSize = it.maxSize = _shortlistButton.frame.size;
    } else if ([ident isEqualToString:@"myClub"]) {
        it.label = @"Mon club";
        it.toolTip = @"Afficher seulement mon club, ses joueurs ou son staff (à définir depuis la fiche d'un club) ; bouton enfoncé : mon club affiché";
        _myClubButton = [self toggleButton:NSImageNameHomeTemplate action:@selector(toggleMyClub:)];
        it.view = _myClubButton;
        it.autovalidates = NO; /* état géré par updateStatus, comme le bouton */
        it.enabled = _myClubButton.enabled = [self myClub] >= 0;
        _myClubItem = it;
        it.minSize = it.maxSize = _myClubButton.frame.size;
    } else if ([ident isEqualToString:@"addSL"]) {
        it.label = @"Ajouter";
        it.toolTip = @"Ajouter la sélection à ma shortlist (⌘D)";
        it.image = [NSImage imageNamed:NSImageNameAddTemplate];
        it.action = @selector(addToShortlist:);
    } else if ([ident isEqualToString:@"removeSL"]) {
        it.label = @"Retirer";
        it.toolTip = @"Retirer la sélection de ma shortlist";
        it.image = [NSImage imageNamed:NSImageNameRemoveTemplate];
        it.action = @selector(removeFromShortlist:);
    } else if ([ident isEqualToString:@"compare"]) {
        it.label = @"Comparer";
        it.toolTip = @"Comparer les deux joueurs sélectionnés (⌘K)";
        it.image = [NSImage imageNamed:NSImageNameColumnViewTemplate];
        it.action = @selector(compare:);
    } else if ([ident isEqualToString:@"openSL"] || [ident isEqualToString:@"importSL"] || [ident isEqualToString:@"saveSL"]) {
        BOOL open = [ident isEqualToString:@"openSL"], import = [ident isEqualToString:@"importSL"];
        it.label = open ? @"Ouvrir" : import ? @"Importer" : @"Enregistrer";
        it.toolTip = open ? @"Ouvrir une shortlist .slf" : import ? @"Importer une shortlist .slf" : @"Enregistrer ma shortlist en .slf";
        it.image = [NSImage imageNamed:open ? NSImageNameFolder : import ? NSImageNameFolderSmart : NSImageNameMultipleDocuments];
        it.action = open ? @selector(openShortlist:) : import ? @selector(importShortlist:) : @selector(saveShortlist:);
    } else if ([ident isEqualToString:@"advanced"]) {
        it.label = @"Rechercher";
        it.toolTip = @"Recherche avancée dans la liste affichée (⇧⌘F) ; bouton enfoncé : résultat de recherche affiché";
        _searchButton = [self toggleButton:NSImageNameRevealFreestandingTemplate action:@selector(search:)];
        it.view = _searchButton;
        it.minSize = it.maxSize = _searchButton.frame.size;
    } else if ([ident isEqualToString:@"showAll"]) {
        it.label = @"Tout afficher";
        it.toolTip = @"Retirer la recherche en cours";
        it.image = [NSImage imageNamed:NSImageNameStopProgressFreestandingTemplate];
        it.action = @selector(showAll:);
    } else if ([ident isEqualToString:@"lists"]) {
        it.label = @"";
        it.paletteLabel = @"Liste";
        it.view = _selector;
        it.minSize = it.maxSize = _selector.frame.size;
    } else if ([ident isEqualToString:@"search"]) {
        it.label = @"";
        it.paletteLabel = @"Recherche";
        it.view = _search;
        it.minSize = NSMakeSize(150, 22);
        it.maxSize = NSMakeSize(220, 22);
    }
    if (Icon(ident)) { /* icône dessinée à la place de l'image système */
        if ([it.view isKindOfClass:[NSButton class]])
            ((NSButton *)it.view).image = Icon(ident);
        else
            it.image = Icon(ident);
    }
    if (it.image && !it.view) { /* même rendu que les boutons à deux états */
        NSButton *b = [self toolButton:it.image action:it.action toggle:NO];
        b.toolTip = it.toolTip;
        it.view = b;
        it.minSize = it.maxSize = b.frame.size;
    }
    return it;
}

/* ---- Fiches ---- */

- (void)openRow:(NSTableView *)tv
{
    NSInteger row = tv.clickedRow;
    NSDictionary *r;
    if (row < 0 || !_data)
        return;
    r = _shown[_list][(NSUInteger)row];
    if (_list == LIST_CLUBS)
        [DetailWindow showClub:[r[@"idx"] unsignedLongValue] data:_data];
    else
        [DetailWindow showPerson:[r[@"idx"] unsignedLongValue] data:_data];
}

- (NSWindowController *)openUID:(uint32_t)uid
{
    size_t i;
    for (i = 0; _data && i < _data.db->n_people; i++)
        if (_data.db->people[i].uid == uid)
            return [DetailWindow showPerson:i data:_data];
    for (i = 0; _data && i < _data.db->n_clubs; i++)
        if (_data.db->clubs[i].uid == uid)
            return [DetailWindow showClub:i data:_data];
    return nil;
}

/* ---- Vérification ---- */

- (BOOL)snapshotTo:(NSString *)pngPath
{
    return FMSnapshotWindow(self.window, pngPath);
}

@end
