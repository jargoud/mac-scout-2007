#import "RatingEditor.h"
#import "FMData.h"

NSString *const FMRtnChangedNotification = @"FMRtnChanged";

/* SPEC 3.7 : colonnes du .rtn, dans l'ordre du fichier */
static NSString *const Criteria[64] = {
    @"Poids du poste (Weight)", @"Niveau actuel (CA)",
    @"Corners", @"Centres", @"Dribble", @"Finition", @"Contrôle", @"Coups francs", @"Jeu de tête", @"Tirs de loin",
    @"Touches longues", @"Marquage", @"Passes", @"Penalties", @"Tacles", @"Technique",
    @"Pied gauche", @"Pied droit",
    @"Agressivité", @"Anticipation", @"Bravoure", @"Sang-froid", @"Concentration", @"Régularité", @"Créativité",
    @"Décisions", @"Détermination", @"Vice ⁻", @"Flair", @"Grands matchs", @"Influence", @"Appels de balle",
    @"Placement", @"Collectif", @"Volume de jeu",
    @"Accélération", @"Agilité", @"Équilibre", @"Fragilité ⁻", @"Détente", @"Condition naturelle", @"Vitesse",
    @"Endurance", @"Puissance", @"Polyvalence",
    @"Jeu aérien", @"Autorité dans la surface", @"Communication", @"Excentricité ⁻", @"Prise de balle", @"Dégagements",
    @"Face-à-face", @"Réflexes", @"Sorties", @"Tendance à boxer ⁻", @"Relances à la main",
    @"Adaptabilité", @"Ambition", @"Controverse ⁻", @"Loyauté", @"Pression", @"Professionnalisme", @"Fair-play", @"Tempérament"
};
static NSString *const Rows[FM_RT_COUNT] = { @"GK", @"SW", @"CB", @"FB", @"WB", @"DM", @"M", @"AM", @"W", @"FS", @"TS" };

@implementation RatingEditor {
    fm_rtn _rtn;
    NSTableView *_table;
    NSTextField *_status;
}

- (instancetype)init
{
    NSWindow *w = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 820, 640)
                                              styleMask:NSTitledWindowMask | NSClosableWindowMask | NSResizableWindowMask |
                                                        NSMiniaturizableWindowMask
                                                backing:NSBackingStoreBuffered
                                                  defer:NO];
    NSScrollView *sv = [[NSScrollView alloc] initWithFrame:NSMakeRect(0, 52, 820, 588)];
    NSTableColumn *col;
    NSNumberFormatter *f = [NSNumberFormatter new];
    NSArray *buttons = @[ @[ @"Ouvrir…", @"open:" ], @[ @"Enregistrer…", @"save:" ], @[ @"Valeurs par défaut", @"defaults:" ],
                          @[ @"Appliquer", @"apply:" ] ];
    CGFloat x = 12;
    int k;

    self = [super initWithWindow:w];
    w.title = @"Éditeur de notes des joueurs";
    w.minSize = NSMakeSize(600, 300);
    w.frameAutosaveName = @"ratingEditor";
    [FMData storedRtn:&_rtn];

    f.numberStyle = NSNumberFormatterNoStyle;
    f.allowsFloats = NO;
    f.minimum = @(-128);
    f.maximum = @127; /* poids signés sur un octet */
    _table = [[NSTableView alloc] initWithFrame:sv.bounds];
    _table.columnAutoresizingStyle = NSTableViewNoColumnAutoresizing; /* avant l'ajout des colonnes : pas d'étirement */
    _table.intercellSpacing = NSMakeSize(6, 2); /* espacement récent de 17 points : les 11 postes ne tiendraient pas */
    col = [[NSTableColumn alloc] initWithIdentifier:@"criterion"];
    col.title = @"Critère (⁻ : plus bas = meilleur)";
    col.width = 230;
    col.resizingMask = NSTableColumnUserResizingMask;
    col.editable = NO;
    [_table addTableColumn:col];
    for (k = 0; k < FM_RT_COUNT; k++) {
        col = [[NSTableColumn alloc] initWithIdentifier:[NSString stringWithFormat:@"%d", k]];
        col.title = Rows[k];
        col.width = 46;
        col.resizingMask = NSTableColumnUserResizingMask;
        [col.headerCell setAlignment:NSRightTextAlignment];
        [col.dataCell setAlignment:NSRightTextAlignment];
        [col.dataCell setFormatter:f];
        [_table addTableColumn:col];
    }
    _table.usesAlternatingRowBackgroundColors = YES;
    _table.dataSource = self;
    sv.documentView = _table;
    for (NSTableColumn *c in _table.tableColumns) /* largeurs fixées après l'insertion dans la vue défilante */
        c.width = [c.identifier isEqualToString:@"criterion"] ? 210 : 48;
    sv.hasVerticalScroller = YES;
    sv.hasHorizontalScroller = YES;
    sv.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    [w.contentView addSubview:sv];

    for (NSArray *b in buttons) {
        NSButton *btn = [[NSButton alloc] initWithFrame:NSMakeRect(x, 10, 150, 32)];
        btn.title = b[0];
        btn.bezelStyle = NSRoundedBezelStyle;
        btn.target = self;
        btn.action = NSSelectorFromString(b[1]);
        if ([b[1] isEqualToString:@"apply:"])
            btn.keyEquivalent = @"\r";
        [w.contentView addSubview:btn];
        x += 156;
    }
    _status = [[NSTextField alloc] initWithFrame:NSMakeRect(x + 6, 18, 820 - x - 18, 17)];
    _status.bezeled = NO;
    _status.drawsBackground = NO;
    _status.editable = NO;
    _status.font = [NSFont systemFontOfSize:11];
    _status.textColor = [NSColor secondaryLabelColor];
    _status.autoresizingMask = NSViewWidthSizable;
    [w.contentView addSubview:_status];
    [w center];
    return self;
}

- (NSInteger)numberOfRowsInTableView:(NSTableView *)tv
{
    return 64;
}

- (id)tableView:(NSTableView *)tv objectValueForTableColumn:(NSTableColumn *)col row:(NSInteger)row
{
    if ([col.identifier isEqualToString:@"criterion"])
        return Criteria[row];
    return @(_rtn.w[col.identifier.intValue][row]);
}

- (void)tableView:(NSTableView *)tv setObjectValue:(id)v forTableColumn:(NSTableColumn *)col row:(NSInteger)row
{
    _rtn.w[col.identifier.intValue][row] = (int8_t)[v intValue];
    _status.stringValue = @"Modifié : cliquez sur Appliquer pour recalculer les notes.";
}

- (void)reload:(NSString *)status
{
    [_table reloadData];
    _status.stringValue = status;
}

- (void)open:(id)sender
{
    NSOpenPanel *p = [NSOpenPanel openPanel];
    p.allowedFileTypes = @[ @"rtn" ];
    [p beginSheetModalForWindow:self.window completionHandler:^(NSInteger r) {
        fm_rtn t;
        if (r != NSFileHandlingPanelOKButton)
            return;
        if (fm_rtn_load(&t, p.URL.path.fileSystemRepresentation) != FM_OK) {
            NSAlert *a = [NSAlert new];
            a.messageText = [NSString stringWithFormat:@"« %@ » n'est pas un fichier de notes .rtn valide.", p.URL.lastPathComponent];
            [a beginSheetModalForWindow:self.window completionHandler:nil];
            return;
        }
        self->_rtn = t;
        [self reload:[NSString stringWithFormat:@"%@ chargé : cliquez sur Appliquer.", p.URL.lastPathComponent]];
    }];
}

- (void)save:(id)sender
{
    NSSavePanel *p = [NSSavePanel savePanel];
    p.allowedFileTypes = @[ @"rtn" ];
    p.nameFieldStringValue = @"Mes notes.rtn";
    [p beginSheetModalForWindow:self.window completionHandler:^(NSInteger r) {
        if (r != NSFileHandlingPanelOKButton)
            return;
        if (fm_rtn_save(&self->_rtn, p.URL.path.fileSystemRepresentation) != FM_OK)
            NSBeep();
        else
            self->_status.stringValue = [NSString stringWithFormat:@"Enregistré : %@", p.URL.lastPathComponent];
    }];
}

- (void)defaults:(id)sender
{
    fm_rtn_defaults(&_rtn);
    [self reload:@"Valeurs par défaut de Genie Scout : cliquez sur Appliquer."];
}

- (void)apply:(id)sender
{
    fm_rtn def;
    fm_rtn_defaults(&def);
    [self.window makeFirstResponder:nil]; /* valide la cellule en cours d'édition */
    if (memcmp(&def, &_rtn, sizeof def) == 0)
        [[NSUserDefaults standardUserDefaults] removeObjectForKey:@"rtn"];
    else
        [[NSUserDefaults standardUserDefaults] setObject:[NSData dataWithBytes:_rtn.w length:sizeof _rtn.w] forKey:@"rtn"];
    [[NSNotificationCenter defaultCenter] postNotificationName:FMRtnChangedNotification object:self];
    _status.stringValue = @"Notes recalculées.";
}

@end
