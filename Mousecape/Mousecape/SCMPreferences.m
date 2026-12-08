#import "SCMPreferences.h"
@implementation SCMPreferences
- (instancetype)initWithURL:(NSURL *)url {
    if (!(self = [super init])) return nil;
    _url = url;
    NSDictionary *stored = [NSDictionary dictionaryWithContentsOfURL:url];
    _values = [@{@"SCMDefaultSize":@32,@"SCMCloseToStatusBar":@YES,@"SCMLoginEnabled":@NO} mutableCopy];
    if ([stored isKindOfClass:NSDictionary.class]) {
        _values[@"SCMDefaultSize"] = @(SCMDefaultCursorSize(stored[@"SCMDefaultSize"]));
        for (NSString *key in @[@"SCMCloseToStatusBar",@"SCMLoginEnabled"])
            if ([stored[key] isKindOfClass:NSNumber.class]) _values[key] = @([stored[key] boolValue]);
    }
    return self;
}
- (id)objectForKey:(NSString *)key { return self.values[key]; }
- (BOOL)boolForKey:(NSString *)key { return [self.values[key] boolValue]; }
- (void)setBool:(BOOL)value forKey:(NSString *)key { self.values[key] = @(value); }
- (void)setInteger:(NSInteger)value forKey:(NSString *)key { self.values[key] = @(value); }
- (BOOL)save:(NSError **)error {
    if (![NSFileManager.defaultManager createDirectoryAtURL:self.url.URLByDeletingLastPathComponent withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions:@0700} error:error]) return NO;
    NSData *data = [NSPropertyListSerialization dataWithPropertyList:self.values format:NSPropertyListXMLFormat_v1_0 options:0 error:error];
    return data && [data writeToURL:self.url options:NSDataWritingAtomic error:error];
}
@end
