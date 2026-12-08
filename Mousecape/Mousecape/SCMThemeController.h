#import <Cocoa/Cocoa.h>
@interface SCMThemeController : NSWindowController <NSWindowDelegate>
- (BOOL)restoreTheme;
- (void)startApplication;
- (void)showMainWindow:(id)sender;
- (void)showSettings:(id)sender;
@end
