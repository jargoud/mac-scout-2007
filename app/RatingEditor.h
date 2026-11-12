#import <Cocoa/Cocoa.h>

/* Éditeur des poids de notation des joueurs (SPEC 3ter) : 11 postes × 64 poids, .rtn au format d'origine.
 * « Appliquer » mémorise les poids (préférence « rtn ») et publie FMRtnChangedNotification. */
extern NSString *const FMRtnChangedNotification;

@interface RatingEditor : NSWindowController <NSTableViewDataSource>
@end
