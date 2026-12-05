#import <Foundation/Foundation.h>
#include "fmcore.h"

/* Partie chargée : base du cœur + lignes prêtes pour les 3 listes.
 * Chaque ligne est un dictionnaire dont les clés sont les identifiants de colonnes ;
 * la clé "idx" renvoie à l'élément du cœur (people ou clubs). */
@interface FMData : NSObject

@property (readonly) fm_db *db;
@property (readonly, copy) NSString *path;
@property (readonly, copy) NSString *currencySymbol;
@property (readonly) float rate;
/* Préférence wagePerMonth lue au chargement : salaires affichés au mois plutôt qu'à la semaine */
@property (readonly) BOOL wagePerMonth;
@property (readonly, copy) NSArray<NSDictionary *> *players;
@property (readonly, copy) NSArray<NSDictionary *> *staff;
@property (readonly, copy) NSArray<NSDictionary *> *clubs;

/* Préférences lues : langDB (chemin), nameLang (langue des noms, 10 par défaut), currencyUID (0 : euro), rtn, wagePerMonth.
 * Renvoie nil et *error en cas d'échec. */
+ (instancetype)loadPath:(NSString *)path error:(NSString **)error;

/* Poids des notes mémorisés (préférence « rtn »), sinon les valeurs par défaut. NO : valeurs par défaut. */
+ (BOOL)storedRtn:(fm_rtn *)rtn;
/* Remplace les poids et recalcule la meilleure note de chaque joueur. */
- (void)applyRtn:(const fm_rtn *)rtn;

+ (NSString *)stringFromDate:(fm_date)d;
+ (NSString *)string:(fm_str)s;
+ (NSString *)jobName:(uint8_t)job;
+ (NSString *)positionsOf:(const fm_person *)p;
/* Statut de transfert (SPEC A.11), libellés joints par « , » ; chaîne vide si aucun bit connu */
+ (NSString *)transferStatus:(uint8_t)flags full:(BOOL)full;

- (const fm_rtn *)rtn;
- (NSString *)clubName:(int32_t)idx;
- (NSString *)nationName:(int32_t)idx;
- (NSString *)personName:(const fm_person *)p;
- (NSNumber *)ageOf:(fm_date)birth;
/* Montant en livres, converti et formaté (« 26 620 € ») */
- (NSString *)moneyString:(int64_t)pounds;
/* Salaire du jeu (livres par semaine) ramené au mois (× 52 / 12) si wagePerMonth, toujours en livres */
- (int64_t)wagePounds:(int64_t)poundsPerWeek;
/* Salaire converti et formaté avec son unité (« 26 620 € / semaine » ou « / mois ») */
- (NSString *)wageString:(int64_t)poundsPerWeek;
/* Unité des salaires : « semaine » ou « mois » */
- (NSString *)wageUnit;

@end
