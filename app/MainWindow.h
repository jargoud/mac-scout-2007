#import <Cocoa/Cocoa.h>
#import "FMData.h"

/* Fenêtre principale (SPEC 3ter) : barre d'outils, 3 listes, recherche rapide, barre d'état. */
@interface MainWindow : NSWindowController <NSToolbarDelegate, NSTableViewDataSource, NSTableViewDelegate, NSMenuDelegate>

- (IBAction)openDocument:(id)sender;
- (IBAction)reloadLast:(id)sender;
- (IBAction)chooseLangDB:(id)sender;
- (IBAction)showList:(id)sender; /* tag 0 joueurs, 1 staff, 2 clubs */
- (IBAction)search:(id)sender;
- (IBAction)showAll:(id)sender;
- (IBAction)addToShortlist:(id)sender;
- (IBAction)removeFromShortlist:(id)sender;
- (IBAction)clearShortlist:(id)sender;
- (IBAction)toggleShortlist:(id)sender;
- (IBAction)toggleMyClub:(id)sender;
- (IBAction)openShortlist:(id)sender;
- (IBAction)importShortlist:(id)sender;
- (IBAction)saveShortlist:(id)sender;
- (IBAction)saveShownAsShortlist:(id)sender;
- (IBAction)addShownToShortlist:(id)sender;
- (IBAction)compare:(id)sender;
- (IBAction)exportList:(id)sender;

- (void)loadPath:(NSString *)path completion:(void (^)(BOOL ok))done;
- (FMData *)data;
/* Rend le contenu de la fenêtre en PNG (vérification sans capture d'écran). */
- (BOOL)snapshotTo:(NSString *)pngPath;
/* Ouvre la fiche d'une personne ou d'un club par UID (vérification). */
- (NSWindowController *)openUID:(uint32_t)uid;
- (NSWindow *)openSearchSheet;
- (void)applyCriteria:(NSDictionary *)values;
- (BOOL)readShortlist:(NSString *)path replace:(BOOL)replace;
- (BOOL)exportTo:(NSString *)path;
- (void)compareIndex:(size_t)a with:(size_t)b;
- (NSWindow *)compareUIDs:(NSArray *)uids;

@end
