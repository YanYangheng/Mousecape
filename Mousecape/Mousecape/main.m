// Mousecape entry point. Lock ownership precedes loading any cursor resources.
#import <Cocoa/Cocoa.h>
#import <sys/file.h>
#import <fcntl.h>
#import <unistd.h>

static NSArray<NSRunningApplication *> *OtherInstances(void) {
    NSMutableArray *apps = [NSMutableArray array];
    for (NSString *identifier in @[@"com.yanyangheng.Mousecape", @"com.alexzielenski.Mousecape"]) {
        for (NSRunningApplication *app in [NSRunningApplication runningApplicationsWithBundleIdentifier:identifier])
            if (app.processIdentifier != getpid() && !app.terminated) [apps addObject:app];
    }
    return apps;
}

int SCMAcquireInstanceLock(void) {
    NSFileManager *fm = NSFileManager.defaultManager;
    NSURL *directory = [[fm URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask].firstObject URLByAppendingPathComponent:@"com.yanyangheng.Mousecape" isDirectory:YES];
    NSError *error = nil;
    if (![fm createDirectoryAtURL:directory withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions:@0700} error:&error]) {
        [[NSAlert alertWithError:error] runModal]; return -1;
    }
    NSString *path = [[directory URLByAppendingPathComponent:@"instance.lock"] path];
    int fd = open(path.fileSystemRepresentation, O_CREAT | O_RDWR | O_CLOEXEC | O_NOFOLLOW, 0600);
    if (fd < 0) { NSAlert *a = [[NSAlert alloc] init]; a.messageText = @"无法检查程序运行状态"; a.informativeText = @"无法访问实例锁文件，本次启动已取消。"; [a runModal]; return -1; }
    BOOL acquired = flock(fd,LOCK_EX | LOCK_NB) == 0;
    NSArray *others = OtherInstances();
    if (!acquired || others.count) {
        [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular]; [NSApp activateIgnoringOtherApps:YES];
        NSAlert *alert = [[NSAlert alloc] init];
        alert.messageText = @"程序已经打开了";
        alert.informativeText = @"要关闭正在运行的程序并重新打开吗？重新打开会先恢复原来的鼠标指针；取消则保留当前程序。";
        [alert addButtonWithTitle:@"重新打开"];
        [alert addButtonWithTitle:@"取消"];
        if ([alert runModal] != NSAlertFirstButtonReturn) { close(fd); return -1; }
        for (NSRunningApplication *app in others) [app terminate];
        NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:10];
        while (deadline.timeIntervalSinceNow > 0) {
            BOOL running = NO;
            for (NSRunningApplication *app in others) if (!app.terminated) running = YES;
            if (!acquired) acquired = flock(fd,LOCK_EX | LOCK_NB) == 0;
            if (!running && acquired) return fd;
            [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
        }
        NSAlert *failure = [[NSAlert alloc] init]; failure.messageText = @"暂时无法重新打开";
        failure.informativeText = @"正在运行的程序还没有关闭。请先退出它，再重新打开。";
        [failure runModal]; close(fd); return -1;
    }
    return fd;
}

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        return NSApplicationMain(argc,argv);
    }
}
