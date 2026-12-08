#import <Foundation/Foundation.h>
#import "SCMSettingsDefaults.h"
@interface SCMPreferences : NSObject
@property NSMutableDictionary *values;
@property NSURL *url;
- (instancetype)initWithURL:(NSURL *)url;
- (id)objectForKey:(NSString *)key;
- (BOOL)boolForKey:(NSString *)key;
- (void)setBool:(BOOL)value forKey:(NSString *)key;
- (void)setInteger:(NSInteger)value forKey:(NSString *)key;
- (BOOL)save:(NSError **)error;
@end
