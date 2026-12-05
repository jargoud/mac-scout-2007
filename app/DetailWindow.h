#import <Cocoa/Cocoa.h>
#import "FMData.h"

/* Fiches joueur, staff et club (SPEC 3ter, fenêtres à onglets). Une fenêtre par élément. */
@interface DetailWindow : NSWindowController

+ (DetailWindow *)showPerson:(size_t)idx data:(FMData *)data;
+ (DetailWindow *)showClub:(size_t)idx data:(FMData *)data;
- (void)selectTab:(NSInteger)tab;
/* Reconstruit les fiches ouvertes avec la partie rechargée (préférences modifiées) */
+ (void)reloadAllWithData:(FMData *)data;

@end

/* Demandes envoyées par la fiche joueur à la fenêtre principale (userInfo : "uid", "idx") */
extern NSString *const FMAddToShortlistNotification;
extern NSString *const FMCompareWithSelectionNotification;
/* Fiche club → fenêtre principale : afficher joueurs et staff du club (userInfo : "club") */
extern NSString *const FMShowSquadNotification;
/* Fiche club → fenêtre principale : définir le club comme mon club (userInfo : "uid") */
extern NSString *const FMSetMyClubNotification;

/* Rend une fenêtre entière (barre d'outils comprise) en PNG. */
BOOL FMSnapshotWindow(NSWindow *w, NSString *pngPath);
