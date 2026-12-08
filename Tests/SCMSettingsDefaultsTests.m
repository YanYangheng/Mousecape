#import "SCMSettingsDefaults.h"
int main(void) { @autoreleasepool {
    NSCAssert(SCMDefaultCursorSize(nil)==32,@"Missing configuration");
    for (id value in @[@0,@(-1),@129,@32.5,@"invalid",NSNull.null])
        NSCAssert(SCMDefaultCursorSize(value)==32,@"Invalid configuration: %@",value);
    for (NSNumber *value in @[@16,@32,@48,@128])
        NSCAssert(SCMDefaultCursorSize(value)==value.integerValue,@"Valid size");
    NSUserDefaults *settings = [[NSUserDefaults alloc] initWithSuiteName:@"com.yanyangheng.Mousecape.defaults-test"];
    [settings removePersistentDomainForName:@"com.yanyangheng.Mousecape.defaults-test"];
    NSCAssert(SCMDefaultCursorSize([settings objectForKey:@"SCMDefaultSize"])==32,@"No preferences file");
    puts("Default-size tests passed");
} }
