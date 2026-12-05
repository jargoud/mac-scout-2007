#import "Preferences.h"

NSString *const FMPrefsChangedNotification = @"FMPrefsChanged";

@implementation Preferences {
    NSTextField *_saves, *_shortlists, *_langDB;
    NSPopUpButton *_nameLang, *_currency, *_wage;
}

static NSTextField *Label(NSString *s, NSRect r, BOOL right)
{
    NSTextField *t = [[NSTextField alloc] initWithFrame:r];
    t.stringValue = s;
    t.alignment = right ? NSRightTextAlignment : NSLeftTextAlignment;
    t.bezeled = NO;
    t.drawsBackground = NO;
    t.editable = NO;
    t.selectable = !right;
    [t.cell setLineBreakMode:NSLineBreakByTruncatingMiddle];
    return t;
}

- (NSButton *)button:(NSString *)title frame:(NSRect)r action:(SEL)action
{
    NSButton *b = [[NSButton alloc] initWithFrame:r];
    b.title = title;
    b.bezelStyle = NSRoundedBezelStyle;
    b.target = self;
    b.action = action;
    [self.window.contentView addSubview:b];
    return b;
}

- (instancetype)init
{
    NSWindow *w = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 620, 310)
                                              styleMask:NSTitledWindowMask | NSClosableWindowMask
                                                backing:NSBackingStoreBuffered
                                                  defer:NO];
    NSView *c = w.contentView;
    NSTextField *note;

    self = [super initWithWindow:w];
    w.title = @"Préférences";

    [c addSubview:Label(@"Dossier des sauvegardes :", NSMakeRect(10, 268, 180, 17), YES)];
    _saves = Label(@"", NSMakeRect(196, 268, 290, 17), NO);
    [c addSubview:_saves];
    [self button:@"Choisir…" frame:NSMakeRect(490, 260, 120, 32) action:@selector(chooseSaves:)];

    [c addSubview:Label(@"Dossier des shortlists :", NSMakeRect(10, 228, 180, 17), YES)];
    _shortlists = Label(@"", NSMakeRect(196, 228, 290, 17), NO);
    [c addSubview:_shortlists];
    [self button:@"Choisir…" frame:NSMakeRect(490, 220, 120, 32) action:@selector(chooseShortlists:)];

    [c addSubview:Label(@"Base de langues :", NSMakeRect(10, 188, 180, 17), YES)];
    _langDB = Label(@"", NSMakeRect(196, 188, 290, 17), NO);
    [c addSubview:_langDB];
    [self button:@"Choisir…" frame:NSMakeRect(490, 180, 120, 32) action:@selector(chooseLangDB:)];

    [c addSubview:Label(@"Langue des noms :", NSMakeRect(10, 148, 180, 17), YES)];
    _nameLang = [[NSPopUpButton alloc] initWithFrame:NSMakeRect(194, 142, 220, 26) pullsDown:NO];
    _nameLang.target = self;
    _nameLang.action = @selector(nameLangChanged:);
    [c addSubview:_nameLang];

    [c addSubview:Label(@"Devise :", NSMakeRect(10, 108, 180, 17), YES)];
    _currency = [[NSPopUpButton alloc] initWithFrame:NSMakeRect(194, 102, 300, 26) pullsDown:NO];
    _currency.target = self;
    _currency.action = @selector(currencyChanged:);
    [c addSubview:_currency];

    /* salaires du jeu en livres par semaine ; au mois : × 52 / 12 */
    [c addSubview:Label(@"Salaire :", NSMakeRect(10, 68, 180, 17), YES)];
    _wage = [[NSPopUpButton alloc] initWithFrame:NSMakeRect(194, 62, 220, 26) pullsDown:NO];
    [_wage addItemsWithTitles:@[ @"Par semaine", @"Par mois" ]];
    _wage.target = self;
    _wage.action = @selector(wageChanged:);
    [c addSubview:_wage];

    note = Label(@"Les noms de clubs et de nations viennent de lang_db.dat (dossier data du jeu). "
                 @"Un changement recharge la partie en cours.", NSMakeRect(20, 14, 580, 32), NO);
    note.font = [NSFont systemFontOfSize:11];
    note.textColor = [NSColor secondaryLabelColor];
    [note.cell setLineBreakMode:NSLineBreakByWordWrapping];
    [c addSubview:note];
    [w center];
    return self;
}

/* SPEC 3.9 : en-tête de lang_db.dat, n paires (langue, offset) à partir de l'octet 10 */
- (void)fillLanguages
{
    NSUserDefaults *def = [NSUserDefaults standardUserDefaults];
    NSString *path = [def stringForKey:@"langDB"];
    NSFileHandle *fh = path ? [NSFileHandle fileHandleForReadingAtPath:path] : nil;
    NSData *head = [fh readDataOfLength:10 + 8 * 255];
    const uint8_t *b = head.bytes;
    NSInteger current = [def objectForKey:@"nameLang"] ? [def integerForKey:@"nameLang"] : FM_LANG_FRENCH;
    NSUInteger i, n;

    [fh closeFile];
    [_nameLang removeAllItems];
    _langDB.stringValue = path ?: @"Aucune (noms anglais de la sauvegarde)";
    if (head.length < 10 || memcmp(b, "\x02\x01tad.", 6) != 0) {
        [_nameLang addItemWithTitle:@"—"];
        _nameLang.enabled = NO;
        return;
    }
    n = b[9];
    for (i = 0; i < n && 10 + 8 * i + 4 <= head.length; i++) {
        uint32_t lid = (uint32_t)b[10 + 8 * i] | (uint32_t)b[11 + 8 * i] << 8 | (uint32_t)b[12 + 8 * i] << 16 |
                      (uint32_t)b[13 + 8 * i] << 24;
        /* seules les langues 8 et 10 sont identifiées (SPEC 3.9) */
        NSString *title = lid == FM_LANG_FRENCH ? @"Français" : lid == FM_LANG_ENGLISH ? @"Anglais"
                                                                                    : [NSString stringWithFormat:@"Langue %u", lid];
        [_nameLang addItemWithTitle:title];
        _nameLang.lastItem.tag = lid;
    }
    _nameLang.enabled = YES;
    [_nameLang selectItemWithTag:current];
}

- (void)showWithData:(FMData *)data
{
    NSUserDefaults *def = [NSUserDefaults standardUserDefaults];
    NSInteger chosen = [def integerForKey:@"currencyUID"];
    NSMutableArray *items = [NSMutableArray array];
    size_t i;

    _saves.stringValue = [def stringForKey:@"savesFolder"] ?: @"Non défini";
    _shortlists.stringValue = [def stringForKey:@"shortlistsFolder"] ?: @"Non défini";
    [_wage selectItemAtIndex:[def boolForKey:@"wagePerMonth"] ? 1 : 0];
    [self fillLanguages];
    [_currency removeAllItems];
    if (!data) {
        [_currency addItemWithTitle:@"Chargez une partie pour choisir"];
        _currency.enabled = NO;
    } else {
        for (i = 0; i < data.db->n_currencies; i++) {
            const fm_currency *c = &data.db->currencies[i];
            NSString *sym = [FMData string:c->symbol];
            [items addObject:@{ @"t" : sym.length ? [NSString stringWithFormat:@"%@ (%@)", [FMData string:c->name], sym]
                                                  : [FMData string:c->name],
                                @"u" : @(c->uid), @"euro" : @([sym isEqualToString:@"€"]) }];
        }
        [items sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
            return [a[@"t"] localizedStandardCompare:b[@"t"]];
        }];
        for (NSDictionary *it in items) {
            [_currency addItemWithTitle:it[@"t"]];
            _currency.lastItem.tag = [it[@"u"] integerValue];
            if (chosen ? [it[@"u"] integerValue] == chosen : [it[@"euro"] boolValue])
                [_currency selectItem:_currency.lastItem];
        }
        _currency.enabled = YES;
    }
    [self showWindow:nil];
}

- (void)changed
{
    [[NSNotificationCenter defaultCenter] postNotificationName:FMPrefsChangedNotification object:self];
}

- (void)chooseSaves:(id)sender
{
    NSOpenPanel *p = [NSOpenPanel openPanel];
    p.canChooseDirectories = YES;
    p.canChooseFiles = NO;
    [p beginSheetModalForWindow:self.window completionHandler:^(NSInteger r) {
        if (r != NSFileHandlingPanelOKButton)
            return;
        [[NSUserDefaults standardUserDefaults] setObject:p.URL.path forKey:@"savesFolder"];
        self->_saves.stringValue = p.URL.path;
    }];
}

- (void)chooseShortlists:(id)sender
{
    NSOpenPanel *p = [NSOpenPanel openPanel];
    p.canChooseDirectories = YES;
    p.canChooseFiles = NO;
    [p beginSheetModalForWindow:self.window completionHandler:^(NSInteger r) {
        if (r != NSFileHandlingPanelOKButton)
            return;
        [[NSUserDefaults standardUserDefaults] setObject:p.URL.path forKey:@"shortlistsFolder"];
        self->_shortlists.stringValue = p.URL.path;
    }];
}

- (void)chooseLangDB:(id)sender
{
    NSOpenPanel *p = [NSOpenPanel openPanel];
    p.allowedFileTypes = @[ @"dat" ];
    p.message = @"Choisissez lang_db.dat (dossier data de Football Manager 2007).";
    [p beginSheetModalForWindow:self.window completionHandler:^(NSInteger r) {
        if (r != NSFileHandlingPanelOKButton)
            return;
        [[NSUserDefaults standardUserDefaults] setObject:p.URL.path forKey:@"langDB"];
        [self fillLanguages];
        [self changed];
    }];
}

- (void)nameLangChanged:(id)sender
{
    [[NSUserDefaults standardUserDefaults] setInteger:_nameLang.selectedTag forKey:@"nameLang"];
    [self changed];
}

- (void)currencyChanged:(id)sender
{
    [[NSUserDefaults standardUserDefaults] setInteger:_currency.selectedTag forKey:@"currencyUID"];
    [self changed];
}

- (void)wageChanged:(id)sender
{
    [[NSUserDefaults standardUserDefaults] setBool:_wage.indexOfSelectedItem == 1 forKey:@"wagePerMonth"];
    [self changed];
}

@end
