#import "SCMThemeController.h"
#import "SCMSettingsDefaults.h"
#import "SCMPreferences.h"
#import "MCDefs.h"
#import "apply.h"
#import <ServiceManagement/ServiceManagement.h>
#import <CoreServices/CoreServices.h>

// Original theme artwork: HappyCadogt / EverydayOneCat, non-commercial use.
// This is an independent Mousecape adaptation, not the original SCM loader source.
// Pixel-styled slider artwork; NSSlider retains keyboard and accessibility support.
@interface SCMPixelSliderCell : NSSliderCell
@end
@implementation SCMPixelSliderCell
- (void)drawBarInside:(NSRect)rect flipped:(BOOL)flipped {
    [[NSColor colorWithWhite:0.5 alpha:1] setFill];
    NSRectFill(NSMakeRect(rect.origin.x,NSMidY(rect)-3,rect.size.width,6));
}
- (void)drawKnob:(NSRect)rect {
    NSString *path = [[[NSBundle mainBundle] resourcePath] stringByAppendingPathComponent:@"SCMTheme/Cursor_Slider_Thumb.png"];
    NSImage *image = [[NSImage alloc] initWithContentsOfFile:path];
    [image drawInRect:NSMakeRect(NSMidX(rect)-5,NSMidY(rect)-8,10,16) fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:1 respectFlipped:YES hints:@{NSImageHintInterpolation:@(NSImageInterpolationNone)}];
}
@end

// Continuous actions update the label; a single final action commits on mouse-up.
@interface SCMSizeSlider : NSSlider
@property BOOL trackingMouse;
@end
@implementation SCMSizeSlider
- (void)mouseDown:(NSEvent *)event {
    self.trackingMouse = YES;
    @try { [super mouseDown:event]; }
    @finally { self.trackingMouse = NO; }
    [self sendAction:self.action to:self.target];
}
@end

@interface SCMIntegerFormatter : NSNumberFormatter
@end
@implementation SCMIntegerFormatter
- (BOOL)isPartialStringValid:(NSString *)partial newEditingString:(NSString **)replacement errorDescription:(NSString **)error {
    if (!partial.length) return YES;
    return [partial rangeOfCharacterFromSet:NSCharacterSet.decimalDigitCharacterSet.invertedSet].location == NSNotFound && partial.length <= 3;
}
@end

// Explicitly route the red window button through the saved close policy.
@interface SCMMainWindow : NSWindow
@property(copy) void (^closeAction)(void);
@end
@implementation SCMMainWindow
- (void)performClose:(id)sender {
    if (self.closeAction) self.closeAction(); else [super performClose:sender];
}
@end

@interface SCMThemeController () <NSTextFieldDelegate>
@property SCMPreferences *settings;
@property NSPopUpButton *closePopup;
@property NSStatusItem *statusItem;
@property NSWindow *settingsWindow;
@property NSButton *loginCheckbox;
@property NSTextField *defaultSizeField;
@property NSStepper *defaultSizeStepper;
@property NSMenuItem *cursorMenuItem;
@property NSDictionary *theme;
@property NSMutableDictionary *snapshots;
@property NSMutableArray *changed;
@property NSButton *applyButton;
@property SCMSizeSlider *sizeSlider;
@property NSInteger appliedSize;
@property NSTextField *statusLabel;
@property NSTextField *sizeLabel;
@property NSTextField *sourceSizeLabel;
@property NSImageView *preview;
@property NSArray *previewFrames;
@property NSUInteger previewIndex;
@property NSTimer *previewTimer;
@end
@implementation SCMThemeController
- (NSString *)asset:(NSString *)name {
    return [[[NSBundle mainBundle] resourcePath] stringByAppendingPathComponent:[@"SCMTheme" stringByAppendingPathComponent:name]];
}
- (NSImage *)art:(NSString *)name { return [[NSImage alloc] initWithContentsOfFile:[self asset:name]]; }
- (void)image:(NSString *)name rect:(NSRect)rect in:(NSView *)view {
    NSImageView *image = [[NSImageView alloc] initWithFrame:rect];
    image.image = [self art:name]; image.imageScaling = NSImageScaleAxesIndependently;
    [view addSubview:image];
}
- (NSTextField *)label:(NSString *)text rect:(NSRect)rect in:(NSView *)view {
    NSTextField *label = [NSTextField labelWithString:text]; label.frame = rect;
    label.textColor = NSColor.whiteColor; label.font = [NSFont systemFontOfSize:12];
    [view addSubview:label]; return label;
}
- (NSButton *)button:(NSString *)title rect:(NSRect)rect action:(SEL)action in:(NSView *)view {
    NSButton *button = [NSButton buttonWithTitle:title target:self action:action];
    button.frame = rect; [view addSubview:button]; return button;
}
- (instancetype)init {
    SCMMainWindow *window = [[SCMMainWindow alloc] initWithContentRect:NSMakeRect(0,0,416,384)
        styleMask:(NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable)
        backing:NSBackingStoreBuffered defer:NO];
    if (!(self = [super initWithWindow:window])) return nil;
    window.appearance = [NSAppearance appearanceNamed:NSAppearanceNameDarkAqua];
    __weak SCMThemeController *weakSelf = self;
    window.closeAction = ^{ SCMThemeController *owner = weakSelf; if (owner) [owner windowShouldClose:owner.window]; };
    window.delegate = self; window.title = @"普通的鼠标指针";
    window.titleVisibility = NSWindowTitleHidden;
    window.contentMinSize = NSMakeSize(416,384);
    window.contentMaxSize = NSMakeSize(416,384);
    window.backgroundColor = [NSColor colorWithSRGBRed:25.0/255 green:23.0/255 blue:45.0/255 alpha:1];
    window.hasShadow = YES; [window center];
    NSURL *folder = [[NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask].firstObject URLByAppendingPathComponent:@"com.yanyangheng.Mousecape" isDirectory:YES];
    self.settings = [[SCMPreferences alloc] initWithURL:[folder URLByAppendingPathComponent:@"settings.plist"]];
    [self persistSettings];
    self.theme = [NSDictionary dictionaryWithContentsOfFile:[self asset:@"Theme.cape"]];
    self.snapshots = [NSMutableDictionary dictionary]; self.changed = [NSMutableArray array];
    NSView *v = window.contentView;
    self.preview = [[NSImageView alloc] initWithFrame:NSMakeRect(16,266,100,100)];
    self.preview.imageScaling = NSImageScaleProportionallyUpOrDown; [v addSubview:self.preview];
    NSDictionary *arrow = self.theme[@"Cursors"][@"com.apple.coregraphics.Arrow"];
    NSBitmapImageRep *strip = [NSBitmapImageRep imageRepWithData:arrow[@"SCMSourceStrip"]];
    NSUInteger count = [arrow[@"FrameCount"] unsignedIntegerValue];
    NSMutableArray *frames = [NSMutableArray array];
    if (strip && count) {
        CGFloat height = strip.pixelsHigh / count;
        for (NSUInteger i=0; i<count; i++) {
            CGImageRef frame = CGImageCreateWithImageInRect(strip.CGImage,CGRectMake(0,i*height,strip.pixelsWide,height));
            if (frame) { [frames addObject:[[NSImage alloc] initWithCGImage:frame size:NSMakeSize(strip.pixelsWide,height)]]; CGImageRelease(frame); }
        }
    }
    self.previewFrames = frames; self.preview.image = frames.firstObject;
    if (frames.count>1) self.previewTimer = [NSTimer scheduledTimerWithTimeInterval:MAX(0.02,[arrow[@"FrameDuration"] doubleValue]) target:self selector:@selector(animatePreview:) userInfo:nil repeats:YES];
    NSScrollView *description = [[NSScrollView alloc] initWithFrame:NSMakeRect(132,154,267,201)];
    description.appearance = [NSAppearance appearanceNamed:NSAppearanceNameAqua];
    description.hasVerticalScroller = YES; description.scrollerStyle = NSScrollerStyleLegacy;
    description.drawsBackground = YES; description.backgroundColor = NSColor.blackColor;
    NSTextView *text = [[NSTextView alloc] initWithFrame:NSMakeRect(0,0,252,201)];
    text.editable = NO; text.backgroundColor = NSColor.blackColor; text.textColor = NSColor.whiteColor;
    text.font = [NSFont systemFontOfSize:12]; text.textContainerInset = NSMakeSize(6,5);
    text.string = self.theme[@"SCMLoader"][@"Description"] ?: @"";
    description.documentView = text; [v addSubview:description];
    self.applyButton = [self button:@"" rect:NSMakeRect(256,88,94,40) action:@selector(toggle:) in:v];
    self.applyButton.bordered = NO; self.applyButton.image = [self art:@"Cursor_Apply.png"];
    self.applyButton.imageScaling = NSImageScaleAxesIndependently;
    self.applyButton.accessibilityLabel = @"切换光标"; self.applyButton.toolTip = @"应用指针";
    [self image:@"CursorSwitchText.png" rect:NSMakeRect(350,86,66,50) in:v];
    [self image:@"CursorSizeText.png" rect:NSMakeRect(326,15,90,45) in:v];
    self.sizeSlider = [SCMSizeSlider sliderWithValue:32 minValue:16 maxValue:128 target:self action:@selector(resize:)];
    SCMPixelSliderCell *pixelCell = [[SCMPixelSliderCell alloc] init];
    self.sizeSlider.cell = pixelCell; self.sizeSlider.minValue = 16; self.sizeSlider.maxValue = 128;
    self.sizeSlider.doubleValue = 32; self.sizeSlider.target = self; self.sizeSlider.action = @selector(resize:);
    self.sizeSlider.frame = NSMakeRect(205,52,193,27); self.sizeSlider.continuous = YES;
    self.sizeSlider.accessibilityLabel = @"光标大小"; [v addSubview:self.sizeSlider];
    self.sizeLabel = [self label:@"32px" rect:NSMakeRect(289,32,59,15) in:v];
    self.sourceSizeLabel = [self label:@"32px" rect:NSMakeRect(289,18,59,15) in:v];
    self.sourceSizeLabel.textColor = NSColor.secondaryLabelColor;
    self.statusLabel = [self label:@"" rect:NSMakeRect(16,49,175,22) in:v];
    [self button:@"设置…" rect:NSMakeRect(16,12,74,28) action:@selector(showSettings:) in:v];
    NSInteger defaultSize = SCMDefaultCursorSize([self.settings objectForKey:@"SCMDefaultSize"]);
    self.sizeSlider.integerValue = defaultSize;
    self.sizeLabel.stringValue = [NSString stringWithFormat:@"%ldpx",(long)defaultSize];
    return self;
}
// Build native cursor representations from the original high-resolution strip.
- (NSDictionary *)scaledCursor:(NSDictionary *)cursor {
    NSMutableDictionary *result = [cursor mutableCopy];
    CGFloat factor = self.sizeSlider.doubleValue / [cursor[@"PointsWide"] doubleValue];
    for (NSString *key in @[@"PointsWide",@"PointsHigh",@"HotSpotX",@"HotSpotY"])
        result[key] = @([cursor[key] doubleValue] * factor);
    NSData *source = cursor[@"SCMSourceStrip"];
    NSBitmapImageRep *bitmap = source ? [NSBitmapImageRep imageRepWithData:source] : nil;
    if (!bitmap) return result;
    NSUInteger frames = [cursor[@"FrameCount"] unsignedIntegerValue];
    NSMutableArray *reps = [NSMutableArray array];
    for (NSNumber *scale in @[@1,@2]) {
        NSInteger w = MAX(1,lround([result[@"PointsWide"] doubleValue]*scale.doubleValue));
        NSInteger h = MAX(1,lround([result[@"PointsHigh"] doubleValue]*scale.doubleValue));
        NSBitmapImageRep *out = [[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL pixelsWide:w pixelsHigh:h*frames bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES isPlanar:NO colorSpaceName:NSDeviceRGBColorSpace bytesPerRow:0 bitsPerPixel:0];
        CGContextRef ctx = [NSGraphicsContext graphicsContextWithBitmapImageRep:out].CGContext;
        CGContextSetInterpolationQuality(ctx,kCGInterpolationHigh);
        CGContextDrawImage(ctx,CGRectMake(0,0,w,h*frames),bitmap.CGImage);
        NSData *png = [out representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
        if (png) [reps addObject:png];
    }
    result[@"Representations"] = reps; return result;
}
- (BOOL)applyTheme {
    if (!self.theme[@"Cursors"]) return NO;
    NSInteger requestedSize = lround(self.sizeSlider.doubleValue);
    if (self.changed.count == [self.theme[@"Cursors"] count] && self.appliedSize == requestedSize) return YES;
    NSArray *keys = [[self.theme[@"Cursors"] allKeys] sortedArrayUsingSelector:@selector(compare:)];
    // Prepare all images before changing any system cursor.
    NSMutableDictionary *prepared = [NSMutableDictionary dictionary];
    for (NSString *key in keys) prepared[key] = [self scaledCursor:self.theme[@"Cursors"][key]];
    for (NSString *key in keys) {
        if (![self.changed containsObject:key]) {
            NSDictionary *snapshot = capeWithIdentifier(key);
            self.snapshots[key] = snapshot ?: (id)NSNull.null;
            [self.changed addObject:key];
        }
        if (!applyCapeForIdentifierDeferred(prepared[key], key, NO)) {
            BOOL restored = [self restoreTheme];
            self.statusLabel.stringValue = restored ? @"应用失败，已恢复" : @"应用失败，恢复未完成，请重试";
            return NO;
        }
    }
    CGSSetSystemDefinedCursor(CGSMainConnectionID(),0);
    self.appliedSize = requestedSize;
    self.sourceSizeLabel.stringValue = [NSString stringWithFormat:@"%ldpx",(long)requestedSize];
    self.cursorMenuItem.state = NSControlStateValueOn;
    self.applyButton.toolTip = @"恢复指针"; self.statusLabel.stringValue = @"";
    return YES;
}
- (BOOL)restoreTheme {
    BOOL ok = YES;
    for (NSString *key in [[self.changed copy] reverseObjectEnumerator]) {
        id snapshot = self.snapshots[key];
        BOOL restored = snapshot == NSNull.null ? CGSRemoveRegisteredCursor(CGSMainConnectionID(),(char *)key.UTF8String,false)==0 : applyCapeForIdentifierDeferred(snapshot,key,YES);
        if (restored) { [self.changed removeObject:key]; [self.snapshots removeObjectForKey:key]; }
        else ok = NO;
    }
    CGSSetSystemDefinedCursor(CGSMainConnectionID(),0);
    if (ok) { self.cursorMenuItem.state = NSControlStateValueOff; self.appliedSize = 0; self.applyButton.toolTip = @"应用指针"; self.statusLabel.stringValue = @""; }
    return ok;
}
- (void)toggle:(id)sender { if (self.changed.count) [self restoreTheme]; else [self applyTheme]; }
- (void)resize:(id)sender {
    self.sizeLabel.stringValue = [NSString stringWithFormat:@"%ldpx",(long)lround(self.sizeSlider.doubleValue)];
    if (self.sizeSlider.trackingMouse) return;
    self.sizeSlider.doubleValue = lround(self.sizeSlider.doubleValue);
    if (self.changed.count) [self applyTheme];
}
- (void)animatePreview:(NSTimer *)timer {
    if (!self.previewFrames.count) return;
    self.previewIndex = (self.previewIndex+1) % self.previewFrames.count;
    self.preview.image = self.previewFrames[self.previewIndex];
}
- (BOOL)persistSettings {
    NSError *error = nil;
    if ([self.settings save:&error]) return YES;
    NSLog(@"SCM settings save failed: %@",error);
    NSAlert *alert = [NSAlert alertWithError:error]; [alert runModal]; return NO;
}
- (BOOL)saveSettingsPage {
    if (self.settingsWindow) {
        [self.settingsWindow makeFirstResponder:nil];
        [self controlTextDidEndEditing:nil];
        [self.settings setBool:self.closePopup.indexOfSelectedItem == 1 forKey:@"SCMCloseToStatusBar"];
        [self.settings setBool:self.loginCheckbox.state == NSControlStateValueOn forKey:@"SCMLoginEnabled"];
    }
    return [self persistSettings];
}
- (BOOL)windowShouldClose:(NSWindow *)sender {
    if (sender == self.settingsWindow) return [self saveSettingsPage];
    if (![self saveSettingsPage]) return NO;
    if ([self.settings boolForKey:@"SCMCloseToStatusBar"]) {
        [self.window orderOut:nil]; [self.settingsWindow orderOut:nil];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];
    } else [NSApp terminate:sender];
    return NO;
}
- (void)startApplication {
    self.statusItem = [[NSStatusBar systemStatusBar] statusItemWithLength:20.0];
    NSImage *icon = [NSImage imageWithSystemSymbolName:@"cursorarrow" accessibilityDescription:@"鼠标指针"];
    icon.size = NSMakeSize(14,14); icon.template = YES; self.statusItem.button.image = icon;
    self.statusItem.button.toolTip = @"鼠标指针";
    self.statusItem.button.target = self; self.statusItem.button.action = @selector(statusClicked:);
    [self.statusItem.button sendActionOn:NSEventMaskLeftMouseUp | NSEventMaskRightMouseUp];
    // SMAppService supplies this launch marker in the open-application Apple event.
    NSAppleEventDescriptor *event = NSAppleEventManager.sharedAppleEventManager.currentAppleEvent;
    BOOL login = [[event paramDescriptorForKeyword:keyAELaunchedAsLogInItem] booleanValue];
    NSAppleEventDescriptor *properties = [event paramDescriptorForKeyword:keyAEPropData];
    login = login || [[properties descriptorForKeyword:keyAELaunchedAsLogInItem] booleanValue];
    login = login || [NSProcessInfo.processInfo.arguments containsObject:@"--background"];
    if (login) {
        [NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];
        [self applyTheme];
    } else [self showMainWindow:nil];
    if ([NSProcessInfo.processInfo.arguments containsObject:@"--verify-startup"]) {
        NSLog(@"SCM startup verification: background=%d visible=%d statusItem=%d appliedRoles=%lu size=%ld",login,self.window.isVisible,self.statusItem != nil,(unsigned long)self.changed.count,(long)self.appliedSize);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC),dispatch_get_main_queue(), ^{ [NSApp terminate:nil]; });
    }
    NSMenu *appMenu = NSApp.mainMenu.itemArray.firstObject.submenu;
    for (NSMenuItem *item in [appMenu.itemArray copy]) {
        if (item.action == @selector(showPreferences:)) [appMenu removeItem:item];
    }
    NSMenuItem *settings = [[NSMenuItem alloc] initWithTitle:@"设置…" action:@selector(showSettings:) keyEquivalent:@","];
    settings.target = self; [appMenu insertItem:settings atIndex:MIN(2,appMenu.numberOfItems)];
}
- (void)showMainWindow:(id)sender {
    [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
    [self.window makeKeyAndOrderFront:nil]; [NSApp activateIgnoringOtherApps:YES];
}
- (void)statusClicked:(id)sender {
    if (NSApp.currentEvent.type != NSEventTypeRightMouseUp) { [self showMainWindow:nil]; return; }
    NSMenu *menu = [[NSMenu alloc] init];
    self.cursorMenuItem = [[NSMenuItem alloc] initWithTitle:self.changed.count ? @"关闭光标效果" : @"开启光标效果" action:@selector(toggle:) keyEquivalent:@""];
    self.cursorMenuItem.target = self; self.cursorMenuItem.state = self.changed.count ? NSControlStateValueOn : NSControlStateValueOff;
    [menu addItem:self.cursorMenuItem];
    NSMenuItem *show = [menu addItemWithTitle:@"打开主界面" action:@selector(showMainWindow:) keyEquivalent:@""]; show.target = self;
    NSMenuItem *settings = [menu addItemWithTitle:@"设置…" action:@selector(showSettings:) keyEquivalent:@""]; settings.target = self;
    [menu addItem:NSMenuItem.separatorItem];
    [menu addItemWithTitle:@"退出" action:@selector(terminate:) keyEquivalent:@"q"].target = NSApp;
    if ([NSProcessInfo.processInfo.arguments containsObject:@"--verify-startup"]) return;
    [self.statusItem popUpStatusItemMenu:menu];
}
- (void)showSettings:(id)sender {
    if (!self.settingsWindow) {
        self.settingsWindow = [[NSWindow alloc] initWithContentRect:NSMakeRect(0,0,390,204) styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable backing:NSBackingStoreBuffered defer:NO];
        self.settingsWindow.delegate = self; self.settingsWindow.title = @"设置"; self.settingsWindow.releasedWhenClosed = NO;
        NSView *v = self.settingsWindow.contentView;
        NSTextField *closeLabel = [NSTextField labelWithString:@"点击关闭按钮时"]; closeLabel.frame = NSMakeRect(24,105,140,22); [v addSubview:closeLabel];
        NSPopUpButton *close = [[NSPopUpButton alloc] initWithFrame:NSMakeRect(170,101,196,28) pullsDown:NO];
        self.closePopup = close;
        [close addItemsWithTitles:@[@"直接退出",@"隐藏到状态栏"]];
        [close selectItemAtIndex:[self.settings boolForKey:@"SCMCloseToStatusBar"] ? 1 : 0];
        close.target = self; close.action = @selector(closePreference:); [v addSubview:close];
        self.loginCheckbox = [NSButton checkboxWithTitle:@"开机自动启动" target:self action:@selector(loginPreference:)];
        self.loginCheckbox.frame = NSMakeRect(24,154,330,26); [v addSubview:self.loginCheckbox];
        NSTextField *size = [NSTextField labelWithString:@"默认图标大小"]; size.frame = NSMakeRect(24,54,140,22); [v addSubview:size];
        self.defaultSizeField = [[NSTextField alloc] initWithFrame:NSMakeRect(170,52,80,26)];
        NSNumberFormatter *format = [[SCMIntegerFormatter alloc] init]; format.numberStyle = NSNumberFormatterDecimalStyle;
        format.allowsFloats = NO; format.usesGroupingSeparator = NO;
        self.defaultSizeField.formatter = format; self.defaultSizeField.delegate = self;
        self.defaultSizeField.integerValue = SCMDefaultCursorSize([self.settings objectForKey:@"SCMDefaultSize"]);
        self.defaultSizeField.accessibilityLabel = @"默认图标大小，16 到 128";
        [v addSubview:self.defaultSizeField];
        NSStepper *step = [[NSStepper alloc] initWithFrame:NSMakeRect(254,52,20,26)];
        self.defaultSizeStepper = step;
        step.minValue = 16; step.maxValue = 128; step.increment = 1; step.integerValue = self.defaultSizeField.integerValue;
        step.target = self; step.action = @selector(stepSize:); [v addSubview:step];
        NSTextField *px = [NSTextField labelWithString:@"px"]; px.frame = NSMakeRect(284,54,40,22); [v addSubview:px];
        [self.settingsWindow center];
    }
    if (@available(macOS 13.0,*)) {
        SMAppServiceStatus status = SMAppService.mainAppService.status;
        self.loginCheckbox.state = (status == SMAppServiceStatusEnabled || status == SMAppServiceStatusRequiresApproval) ? NSControlStateValueOn : NSControlStateValueOff;
    } else { self.loginCheckbox.enabled = NO; self.loginCheckbox.toolTip = @"登录启动需要 macOS 13 或更高版本"; }
    [self.settings setBool:self.loginCheckbox.state == NSControlStateValueOn forKey:@"SCMLoginEnabled"];
    [self persistSettings];
    [self.defaultSizeField.window makeFirstResponder:nil];
    [self.settingsWindow makeKeyAndOrderFront:nil]; [NSApp activateIgnoringOtherApps:YES];
}
- (void)closePreference:(NSPopUpButton *)sender {
    [self.settings setBool:sender.indexOfSelectedItem == 1 forKey:@"SCMCloseToStatusBar"];
    [self persistSettings];
}
- (void)loginPreference:(NSButton *)sender {
    if (@available(macOS 13.0,*)) {
        SMAppService *service = SMAppService.mainAppService;
        BOOL enable = sender.state == NSControlStateValueOn;
        if (enable && service.status == SMAppServiceStatusRequiresApproval) {
            [SMAppService openSystemSettingsLoginItems]; return;
        }
        NSString *path = NSBundle.mainBundle.bundlePath.stringByResolvingSymlinksInPath;
        BOOL temporaryBuild = [path hasPrefix:@"/private/tmp/"] || [path hasPrefix:@"/tmp/"] || [path containsString:@"/DerivedData/"];
        if (enable && temporaryBuild) {
            sender.state = NSControlStateValueOff;
            NSAlert *alert = [[NSAlert alloc] init];
            alert.messageText = @"请先将程序放入“应用程序”文件夹";
            alert.informativeText = @"当前运行的是 Xcode 临时构建版本，不适合用作登录启动项。请退出程序，将构建好的 Mousecape.app 复制到“应用程序”文件夹，从那里打开后再勾选。";
            [alert addButtonWithTitle:@"知道了"]; [alert runModal]; return;
        }
        NSError *error = nil;
        BOOL ok = enable ? [service registerAndReturnError:&error] : [service unregisterAndReturnError:&error];
        SMAppServiceStatus status = service.status;
        sender.state = status == SMAppServiceStatusEnabled || status == SMAppServiceStatusRequiresApproval ? NSControlStateValueOn : NSControlStateValueOff;
        [self.settings setBool:sender.state == NSControlStateValueOn forKey:@"SCMLoginEnabled"];
        [self persistSettings];
        if (status == SMAppServiceStatusRequiresApproval) {
            [SMAppService openSystemSettingsLoginItems]; return;
        }
        if (!ok) {
            NSLog(@"SCM login registration failed: %@; app=%@; status=%ld",error,path,(long)status);
            NSAlert *alert = [[NSAlert alloc] init];
            alert.messageText = enable ? @"暂时无法开启登录启动" : @"暂时无法关闭登录启动";
            alert.informativeText = [NSString stringWithFormat:@"请在系统设置 → 通用 → 登录项与扩展中检查是否允许此程序启动。如果仍然失败，请使用带有有效开发者签名的应用版本。\n\n错误：%@ (%ld)",error.domain ?: @"未知错误",(long)error.code];
            [alert addButtonWithTitle:@"打开登录项设置"]; [alert addButtonWithTitle:@"取消"];
            if ([alert runModal] == NSAlertFirstButtonReturn) [SMAppService openSystemSettingsLoginItems];
        }
    }
}
- (void)controlTextDidChange:(NSNotification *)notification {
    NSString *value = self.defaultSizeField.stringValue;
    NSScanner *scanner = [NSScanner scannerWithString:value]; NSInteger number;
    if ([scanner scanInteger:&number] && scanner.isAtEnd && number >= 16 && number <= 128) {
        self.defaultSizeStepper.integerValue = number;
        [self.settings setInteger:number forKey:@"SCMDefaultSize"];
    [self persistSettings];
    }
}
- (void)controlTextDidEndEditing:(NSNotification *)notification {
    NSInteger number = self.defaultSizeField.stringValue.length && self.defaultSizeField.integerValue != 0 ? MIN(128,MAX(16,self.defaultSizeField.integerValue)) : 32;
    self.defaultSizeField.integerValue = number; self.defaultSizeStepper.integerValue = number;
    [self.settings setInteger:number forKey:@"SCMDefaultSize"];
    [self persistSettings];
}
- (void)stepSize:(NSStepper *)sender {
    self.defaultSizeField.integerValue = sender.integerValue;
    [self.settings setInteger:sender.integerValue forKey:@"SCMDefaultSize"];
    [self persistSettings];
}

- (void)minimize:(id)sender { [self.window miniaturize:sender]; }
- (void)closeTheme:(id)sender { [NSApp terminate:sender]; }
- (void)library:(id)sender { [[NSApp delegate] performSelector:@selector(showLibrary:) withObject:sender]; }
@end
