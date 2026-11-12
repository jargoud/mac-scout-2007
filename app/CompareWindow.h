#import <Cocoa/Cocoa.h>
#import "FMData.h"

/* Comparaison de deux joueurs côte à côte : niveau, notes, attributs (SPEC 3ter). */
@interface CompareWindow : NSWindowController

+ (CompareWindow *)compare:(size_t)a with:(size_t)b data:(FMData *)data;

@end
