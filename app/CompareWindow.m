#import "CompareWindow.h"
#import "Attributes.h"

@interface FMCompareView : NSView
@end
@implementation FMCompareView
- (BOOL)isFlipped
{
    return YES;
}
@end

static NSMutableArray *OpenCompares; /* garde les fenêtres en vie */

static NSTextField *Cell(NSString *s, NSRect r, NSFont *font, NSTextAlignment align, NSColor *color)
{
    NSTextField *t = [[NSTextField alloc] initWithFrame:r];
    t.stringValue = s;
    t.font = font;
    t.alignment = align;
    t.textColor = color ?: [NSColor labelColor];
    t.bezeled = NO;
    t.drawsBackground = NO;
    t.editable = NO;
    t.selectable = YES;
    [t.cell setLineBreakMode:NSLineBreakByTruncatingTail];
    return t;
}

/* Une ligne : valeurs a et b, la meilleure en vert (higher : plus haut = meilleur) */
typedef struct {
    __unsafe_unretained NSString *label; /* libellés constants : pas de gestion mémoire dans NSValue */
    double a, b;
    BOOL higher, decimals;
} cmp_row;

@implementation CompareWindow

+ (NSArray *)sectionsFor:(const fm_person *)a and:(const fm_person *)b data:(FMData *)data
{
    static NSString *const rowNames[FM_RT_COUNT] = { @"GK", @"SW", @"CB", @"FB", @"WB", @"DM", @"M", @"AM", @"W", @"FS", @"TS" };
    double ga[FM_RT_COUNT], gb[FM_RT_COUNT];
    NSMutableArray *level = [NSMutableArray array], *ratings = [NSMutableArray array], *traits = [NSMutableArray array];
    NSMutableArray *groups[FM_GROUP_COUNT];
    int k, g;

#define ADD(arr, l, x, y, hi, dec) [arr addObject:[NSValue valueWithBytes:&(cmp_row){ l, x, y, hi, dec } objCType:@encode(cmp_row)]]
    ADD(level, @"Niveau actuel (CA)", a->player.ca, b->player.ca, YES, NO);
    ADD(level, @"Potentiel (PA)", a->player.pa, b->player.pa, YES, NO);
    ADD(level, @"Âge", [data ageOf:a->birth].doubleValue, [data ageOf:b->birth].doubleValue, NO, NO);
    ADD(level, @"Valeur (milliers)", fm_money(a->value, data.rate) / 1000.0, fm_money(b->value, data.rate) / 1000.0, NO, NO);
    ADD(level, data.wagePerMonth ? @"Salaire / mois" : @"Salaire / semaine", a->club >= 0 ? fm_money([data wagePounds:a->wage], data.rate) : 0,
        b->club >= 0 ? fm_money([data wagePounds:b->wage], data.rate) : 0, NO, NO);
    fm_player_ratings(a, data.rtn, ga);
    fm_player_ratings(b, data.rtn, gb);
    for (k = 0; k < FM_RT_COUNT; k++)
        ADD(ratings, rowNames[k], ga[k], gb[k], YES, YES);
    for (k = 0; k < 8; k++) /* controverse : plus bas = meilleur (SPEC 3.7) */
        ADD(traits, FMTraitLabels[k], a->personality[k], b->personality[k], k != 7, NO);
    for (g = 0; g < FM_GROUP_COUNT; g++) {
        const FMAttrGroup *grp = &FMAttrGroups[g];
        groups[g] = [NSMutableArray array];
        for (k = 0; k < grp->count; k++) {
            uint8_t off = grp->off[k];
            ADD(groups[g], grp->labels[k], FMAttr20(a->attr[off - 0x1E]), FMAttr20(b->attr[off - 0x1E]), !FMAttrLowerIsBetter(off), NO);
        }
    }
#undef ADD
    return @[
        @[ @[ @"Niveau", level ], @[ @"Notes générales (%)", ratings ], @[ @"Traits", traits ] ],
        @[ @[ FMAttrGroups[FM_GROUP_TECH].title, groups[FM_GROUP_TECH] ], @[ FMAttrGroups[FM_GROUP_GK].title, groups[FM_GROUP_GK] ] ],
        @[ @[ FMAttrGroups[FM_GROUP_MENTAL].title, groups[FM_GROUP_MENTAL] ], @[ FMAttrGroups[FM_GROUP_PHYS].title, groups[FM_GROUP_PHYS] ],
           @[ FMAttrGroups[FM_GROUP_HIDDEN].title, groups[FM_GROUP_HIDDEN] ] ]
    ];
}

+ (CompareWindow *)compare:(size_t)ia with:(size_t)ib data:(FMData *)data
{
    const fm_person *a = &data.db->people[ia], *b = &data.db->people[ib];
    NSArray *columns = [self sectionsFor:a and:b data:data];
    FMCompareView *v = [[FMCompareView alloc] initWithFrame:NSZeroRect];
    NSFont *bold = [NSFont boldSystemFontOfSize:12], *font = [NSFont systemFontOfSize:12];
    NSColor *better = [NSColor colorWithCalibratedRed:0 green:.55 blue:.1 alpha:1];
    NSNumberFormatter *two = [NSNumberFormatter new], *zero = [NSNumberFormatter new];
    NSString *na = [data personName:a], *nb = [data personName:b];
    /* en-têtes de colonne étroits : nom usuel, sinon nom de famille */
    NSString *sa = [FMData string:a->common.n ? a->common : a->last], *sb = [FMData string:b->common.n ? b->common : b->last];
    const CGFloat colW = 330, valW = 64;
    CGFloat x = 16, maxH = 0;
    NSWindow *w;
    CompareWindow *c;

    two.numberStyle = zero.numberStyle = NSNumberFormatterDecimalStyle;
    two.minimumFractionDigits = two.maximumFractionDigits = 2;
    zero.maximumFractionDigits = 0;
    for (NSArray *col in columns) {
        CGFloat y = 12;
        [v addSubview:Cell(sa, NSMakeRect(x + colW - 2 * valW - 4, y, valW, 17), bold, NSRightTextAlignment, nil)];
        [v addSubview:Cell(sb, NSMakeRect(x + colW - valW, y, valW, 17), bold, NSRightTextAlignment, nil)];
        y += 22;
        for (NSArray *sec in col) {
            NSBox *line = [[NSBox alloc] initWithFrame:NSMakeRect(x, y + 19, colW, 1)];
            line.boxType = NSBoxSeparator;
            [v addSubview:Cell(sec[0], NSMakeRect(x - 2, y, colW, 17), bold, NSLeftTextAlignment, nil)];
            [v addSubview:line];
            y += 24;
            for (NSValue *val in sec[1]) {
                cmp_row r;
                NSNumberFormatter *f;
                BOOL aBetter, bBetter;
                [val getValue:&r];
                f = r.decimals ? two : zero;
                aBetter = r.higher ? r.a > r.b : r.a < r.b;
                bBetter = r.higher ? r.b > r.a : r.b < r.a;
                [v addSubview:Cell(r.label, NSMakeRect(x - 2, y, colW - 2 * valW - 8, 17), font, NSLeftTextAlignment, [NSColor secondaryLabelColor])];
                [v addSubview:Cell([f stringFromNumber:@(r.a)], NSMakeRect(x + colW - 2 * valW - 4, y, valW, 17),
                                   aBetter ? bold : font, NSRightTextAlignment, aBetter ? better : nil)];
                [v addSubview:Cell([f stringFromNumber:@(r.b)], NSMakeRect(x + colW - valW, y, valW, 17),
                                   bBetter ? bold : font, NSRightTextAlignment, bBetter ? better : nil)];
                y += 19;
            }
            y += 14;
        }
        maxH = MAX(maxH, y);
        x += colW + 24;
    }
    v.frame = NSMakeRect(0, 0, x - 8, maxH);

    w = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, v.frame.size.width, v.frame.size.height)
                                    styleMask:NSTitledWindowMask | NSClosableWindowMask | NSMiniaturizableWindowMask
                                      backing:NSBackingStoreBuffered
                                        defer:NO];
    w.title = [NSString stringWithFormat:@"Comparaison : %@ / %@", na, nb];
    w.releasedWhenClosed = NO;
    [w.contentView addSubview:v];
    [w center];
    c = [[CompareWindow alloc] initWithWindow:w];
    if (!OpenCompares)
        OpenCompares = [NSMutableArray array];
    [OpenCompares addObject:c];
    [[NSNotificationCenter defaultCenter] addObserverForName:NSWindowWillCloseNotification object:w queue:nil
                                                  usingBlock:^(NSNotification *n) {
                                                      [OpenCompares removeObject:c];
                                                  }];
    [c showWindow:nil];
    return c;
}

@end
