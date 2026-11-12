#import <Cocoa/Cocoa.h>
#import "FMData.h"

/* Préférences (SPEC 3ter) : dossier des sauvegardes, lang_db.dat et langue des noms, devise.
 * Chaque changement est enregistré aussitôt et publie FMPrefsChangedNotification (rechargement de la partie). */
extern NSString *const FMPrefsChangedNotification;

@interface Preferences : NSWindowController

/* data : partie chargée (pour la liste des devises), ou nil */
- (void)showWithData:(FMData *)data;

@end
