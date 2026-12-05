#import <Cocoa/Cocoa.h>
#import "MainWindow.h"
#import "DetailWindow.h"
#import "RatingEditor.h"
#import "Preferences.h"

@interface AppDelegate : NSObject <NSApplicationDelegate>
@end

@implementation AppDelegate {
    MainWindow *_main;
    RatingEditor *_ratings;
    Preferences *_prefs;
}

- (IBAction)showPreferences:(id)sender
{
    if (!_prefs)
        _prefs = [Preferences new];
    [_prefs showWithData:_main.data];
}

- (IBAction)showRatingEditor:(id)sender
{
    if (!_ratings)
        _ratings = [RatingEditor new];
    [_ratings showWindow:nil];
}

static NSMenuItem *Item(NSMenu *m, NSString *title, SEL action, NSString *key)
{
    return [m addItemWithTitle:title action:action keyEquivalent:key];
}

static NSMenu *Submenu(NSMenu *bar, NSString *title)
{
    NSMenuItem *top = [bar addItemWithTitle:title action:NULL keyEquivalent:@""];
    NSMenu *m = [[NSMenu alloc] initWithTitle:title];
    top.submenu = m;
    return m;
}

- (void)buildMenus
{
    NSMenu *bar = [NSMenu new], *m;
    NSMenuItem *it;
    int k;

    m = Submenu(bar, @"Mac Scout 2007");
    Item(m, @"À propos de Mac Scout 2007", @selector(orderFrontStandardAboutPanel:), @"");
    [m addItem:[NSMenuItem separatorItem]];
    Item(m, @"Préférences…", @selector(showPreferences:), @",");
    [m addItem:[NSMenuItem separatorItem]];
    Item(m, @"Masquer Mac Scout 2007", @selector(hide:), @"h");
    it = Item(m, @"Masquer les autres", @selector(hideOtherApplications:), @"h");
    it.keyEquivalentModifierMask = NSCommandKeyMask | NSAlternateKeyMask;
    Item(m, @"Tout afficher", @selector(unhideAllApplications:), @"");
    [m addItem:[NSMenuItem separatorItem]];
    Item(m, @"Quitter Mac Scout 2007", @selector(terminate:), @"q");

    m = Submenu(bar, @"Fichier");
    Item(m, @"Charger une partie…", @selector(openDocument:), @"o");
    Item(m, @"Recharger la dernière partie", @selector(reloadLast:), @"r");
    [m addItem:[NSMenuItem separatorItem]];
    Item(m, @"Exporter la liste affichée en tableau (CSV, TXT, HTML)…", @selector(exportList:), @"e");
    [m addItem:[NSMenuItem separatorItem]];
    Item(m, @"Éditeur de notes des joueurs…", @selector(showRatingEditor:), @"N");
    [m addItem:[NSMenuItem separatorItem]];
    Item(m, @"Fermer", @selector(performClose:), @"w");

    m = Submenu(bar, @"Édition");
    Item(m, @"Annuler", @selector(undo:), @"z");
    Item(m, @"Rétablir", @selector(redo:), @"Z");
    [m addItem:[NSMenuItem separatorItem]];
    Item(m, @"Couper", @selector(cut:), @"x");
    Item(m, @"Copier", @selector(copy:), @"c");
    Item(m, @"Coller", @selector(paste:), @"v");
    Item(m, @"Tout sélectionner", @selector(selectAll:), @"a");
    [m addItem:[NSMenuItem separatorItem]];
    Item(m, @"Rechercher", @selector(performFindPanelAction:), @"f").tag = NSFindPanelActionShowFindPanel;

    m = Submenu(bar, @"Listes");
    for (k = 0; k < 3; k++) {
        static NSString *const titles[3] = { @"Joueurs", @"Staff", @"Clubs" };
        it = Item(m, titles[k], @selector(showList:), [NSString stringWithFormat:@"%d", k + 1]);
        it.tag = k;
    }
    [m addItem:[NSMenuItem separatorItem]];
    Item(m, @"Rechercher…", @selector(search:), @"F");
    Item(m, @"Tout afficher", @selector(showAll:), @"");

    m = Submenu(bar, @"Shortlist");
    Item(m, @"Ajouter à ma shortlist", @selector(addToShortlist:), @"d");
    it = Item(m, @"Retirer de ma shortlist", @selector(removeFromShortlist:), @"d");
    it.keyEquivalentModifierMask = NSCommandKeyMask | NSAlternateKeyMask;
    Item(m, @"Afficher seulement ma shortlist", @selector(toggleShortlist:), @"l");
    Item(m, @"Vider ma shortlist…", @selector(clearShortlist:), @"");
    [m addItem:[NSMenuItem separatorItem]];
    Item(m, @"Ajouter toute la liste affichée à ma shortlist", @selector(addShownToShortlist:), @"");
    Item(m, @"Exporter la liste affichée en shortlist FM…", @selector(saveShownAsShortlist:), @"");
    [m addItem:[NSMenuItem separatorItem]];
    Item(m, @"Importer une shortlist FM…", @selector(openShortlist:), @"");
    Item(m, @"Ajouter une shortlist FM à ma shortlist…", @selector(importShortlist:), @"");
    Item(m, @"Exporter ma shortlist FM…", @selector(saveShortlist:), @"");
    [m addItem:[NSMenuItem separatorItem]];
    Item(m, @"Comparer deux joueurs", @selector(compare:), @"k");

    m = Submenu(bar, @"Fenêtre");
    Item(m, @"Placer dans le Dock", @selector(performMiniaturize:), @"m");
    Item(m, @"Réduire/agrandir", @selector(performZoom:), @"");
    NSApp.windowsMenu = m;

    NSApp.mainMenu = bar;
}

- (void)applicationDidFinishLaunching:(NSNotification *)n
{
    NSUserDefaults *def = [NSUserDefaults standardUserDefaults];
    /* Préférences de l'ancien identifiant (perso.fmgeniescout) reprises au premier lancement :
     * dernière partie, lang_db.dat, ma shortlist, poids des notes, colonnes. */
    NSDictionary *old = [def persistentDomainForName:@"perso.fmgeniescout"];
    if (old.count && ![def persistentDomainForName:[NSBundle mainBundle].bundleIdentifier].count)
        [def setPersistentDomain:old forName:[NSBundle mainBundle].bundleIdentifier];
    NSString *load = [def stringForKey:@"load"], *snapshot = [def stringForKey:@"snapshot"];

    [self buildMenus];
    _main = [MainWindow new];
    [_main showWindow:nil];
    [NSApp activateIgnoringOtherApps:YES];

    /* Vérification : MacScout2007 -load <save.fm> [-list 0|1|2] -snapshot <png> */
    if (load) {
        [_main loadPath:load completion:^(BOOL ok) {
            /* -list est lu par MainWindow (même clé que la liste mémorisée) */
            if (!snapshot)
                return;
            dispatch_async(dispatch_get_main_queue(), ^{
                /* -detail <UID> [-tab n] : capture de la fiche au lieu de la liste */
                NSWindowController *d = [def objectForKey:@"detail"]
                    ? [self->_main openUID:(uint32_t)[def integerForKey:@"detail"]] : nil;
                /* -criteria '{clé = valeur; …}' : recherche ; -sheet YES : capture de la feuille */
                NSWindow *target = d ? d.window : self->_main.window;
                if (d)
                    [(DetailWindow *)d selectTab:[def integerForKey:@"tab"]];
                if ([def dictionaryForKey:@"criteria"])
                    [self->_main applyCriteria:[def dictionaryForKey:@"criteria"]];
                /* -shortlistFile <slf> : ouvre la shortlist et n'affiche qu'elle ; -export <fichier> ; -compare "uidA,uidB" */
                if ([def stringForKey:@"shortlistFile"] && [self->_main readShortlist:[def stringForKey:@"shortlistFile"] replace:YES])
                    [self->_main toggleShortlist:nil];
                /* -myClub <UID> -onlyMyClub YES : n'affiche que mon club */
                if ([def boolForKey:@"onlyMyClub"])
                    [self->_main toggleMyClub:nil];
                if ([def stringForKey:@"export"])
                    [self->_main exportTo:[def stringForKey:@"export"]];
                /* -window ratings|prefs : capture de l'éditeur de notes ou des préférences */
                if ([[def stringForKey:@"window"] isEqualToString:@"ratings"]) {
                    [self showRatingEditor:nil];
                    target = self->_ratings.window;
                } else if ([[def stringForKey:@"window"] isEqualToString:@"prefs"]) {
                    [self showPreferences:nil];
                    target = self->_prefs.window;
                }
                if ([def stringForKey:@"compare"])
                    target = [self->_main compareUIDs:[[def stringForKey:@"compare"] componentsSeparatedByString:@","]];
                if ([def boolForKey:@"sheet"]) {
                    target = [self->_main openSearchSheet];
                    [(NSTabView *)target.contentView.subviews.firstObject selectTabViewItemAtIndex:[def integerForKey:@"tab"]];
                }
                /* laisse une demi-seconde à AppKit pour terminer l'affichage */
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC / 2), dispatch_get_main_queue(), ^{
                    FMSnapshotWindow(target, snapshot);
                    exit(0); /* mode vérification : une feuille ouverte empêcherait terminate: */
                });
            });
        }];
    }
}

- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)app
{
    return YES;
}

/* Ouverture d'un .fm depuis le Finder */
- (BOOL)application:(NSApplication *)app openFile:(NSString *)path
{
    [_main loadPath:path completion:nil];
    return YES;
}

@end

int main(int argc, const char **argv)
{
    @autoreleasepool {
        NSApplication *app = [NSApplication sharedApplication];
        AppDelegate *d = [AppDelegate new];
        app.delegate = d;
        [app run];
    }
    return 0;
}
