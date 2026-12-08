#import "SCMPreferences.h"
int main(void) { @autoreleasepool {
    NSURL *directory = [NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString]];
    NSURL *url = [directory URLByAppendingPathComponent:@"settings.plist"];
    SCMPreferences *first = [[SCMPreferences alloc] initWithURL:url];
    NSCAssert([first boolForKey:@"SCMCloseToStatusBar"],@"Default closes to status bar");
    NSCAssert(![first boolForKey:@"SCMLoginEnabled"],@"Default login off");
    NSCAssert([[first objectForKey:@"SCMDefaultSize"] integerValue]==32,@"Default size");
    NSError *error=nil; NSCAssert([first save:&error],@"Create settings: %@",error);
    NSCAssert([NSFileManager.defaultManager fileExistsAtPath:url.path],@"Created on disk");
    [first setBool:NO forKey:@"SCMCloseToStatusBar"]; [first setInteger:48 forKey:@"SCMDefaultSize"];
    NSCAssert([first save:&error],@"Save edits");
    SCMPreferences *again = [[SCMPreferences alloc] initWithURL:url];
    NSCAssert(![again boolForKey:@"SCMCloseToStatusBar"],@"Saved close action");
    NSCAssert([[again objectForKey:@"SCMDefaultSize"] integerValue]==48,@"Saved size");
    [again setBool:YES forKey:@"SCMCloseToStatusBar"]; NSCAssert([again save:&error],@"Page-close save");
    NSCAssert([[[SCMPreferences alloc] initWithURL:url] boolForKey:@"SCMCloseToStatusBar"],@"Hide persists");
    puts("Configuration creation and save/reload tests passed");
} }
