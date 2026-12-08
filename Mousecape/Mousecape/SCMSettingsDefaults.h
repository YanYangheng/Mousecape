#import <Foundation/Foundation.h>

// Missing, malformed or out-of-range preferences use the authored default size.
static inline NSInteger SCMDefaultCursorSize(id value) {
    if (![value isKindOfClass:NSNumber.class]) return 32;
    double number = [value doubleValue];
    NSInteger integer = [value integerValue];
    return integer >= 16 && integer <= 128 && number == integer ? integer : 32;
}
