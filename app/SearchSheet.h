#import <Cocoa/Cocoa.h>
#import "FMData.h"

typedef BOOL (^FMRowFilter)(NSDictionary *row);

/* Recherche joueurs, staff ou clubs (SPEC 3ter) : feuille à onglets.
 * Les valeurs saisies restent tant que la partie est chargée ; aucun filtre n'est enregistré sur disque. */
@interface SearchSheet : NSWindowController

- (instancetype)initWithList:(int)list data:(FMData *)data;
/* done(filter) : filter = nil si annulé */
- (void)beginForWindow:(NSWindow *)parent completion:(void (^)(FMRowFilter filter))done;
/* Vérification : remplit les champs depuis un dictionnaire clé → valeur, puis construit le filtre. */
- (FMRowFilter)filterWithValues:(NSDictionary *)values;

@end
