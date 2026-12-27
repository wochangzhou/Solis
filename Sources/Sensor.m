#import <Foundation/Foundation.h>
#import <dlfcn.h>
@interface NSObject (ReadOnly)
-(id)copyPropertyForKey:(id)key;
@end
double reading(const char *key) {
    static id client;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        if (dlopen("/System/Library/PrivateFrameworks/CoreBrightness.framework/CoreBrightness",RTLD_NOW))
            client=[NSClassFromString(@"BrightnessSystemClient") new];
    });
    @try {
        if (![client respondsToSelector:@selector(copyPropertyForKey:)]) return NAN;
        id value=[client copyPropertyForKey:@(key)];
        return [value isKindOfClass:NSNumber.class] ? [value doubleValue] : NAN;
    } @catch(NSException *e) {return NAN;}
}
