#import "NativeVisibilityShim.h"

#import <dlfcn.h>
#import <objc/message.h>

static NSString *const MukageNativeVisibilityErrorDomain = @"MukageNativeVisibility";

typedef id (*MBConfigurationInit)(id, SEL, NSArray *, NSArray *);
typedef void (*MBAssertionActivate)(id, SEL, id, void (^)(NSError *));
typedef void (*MBAssertionInvalidate)(id, SEL);

static void *MBHandle;
static Class MBConfigurationClass;
static Class MBAssertionClass;
static SEL MBConfigurationInitSelector;
static SEL MBAssertionActivateSelector;
static SEL MBAssertionInvalidateSelector;
static BOOL MBAvailable;

static NSError *MukageNativeVisibilityError(NSString *message) {
    return [NSError errorWithDomain:MukageNativeVisibilityErrorDomain
                               code:1
                           userInfo:@{ NSLocalizedDescriptionKey: message }];
}

static void MukagePerformOnMain(dispatch_block_t block) {
    if ([NSThread isMainThread]) {
        block();
    } else {
        dispatch_async(dispatch_get_main_queue(), block);
    }
}

BOOL MukageNativeVisibilityIsAvailable(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        // MenuBarClientCore is a private framework, so it is loaded by path
        // rather than linked, which keeps the app building on systems without it.
        MBHandle = dlopen("/System/Library/PrivateFrameworks/MenuBarClientCore.framework/MenuBarClientCore",
                          RTLD_NOW | RTLD_LOCAL);
        MBConfigurationClass = NSClassFromString(@"MBAssessmentModeConfiguration");
        MBAssertionClass = NSClassFromString(@"MBAssessmentModeAssertion");
        MBConfigurationInitSelector = NSSelectorFromString(@"initWithAllowedSystemItems:allowedBundleIdentifiers:");
        MBAssertionActivateSelector = NSSelectorFromString(@"activateWithConfiguration:completionHandler:");
        MBAssertionInvalidateSelector = NSSelectorFromString(@"invalidate");
        MBAvailable = MBHandle != NULL &&
                      MBConfigurationClass != Nil &&
                      MBAssertionClass != Nil &&
                      [MBConfigurationClass instancesRespondToSelector:MBConfigurationInitSelector] &&
                      [MBAssertionClass instancesRespondToSelector:MBAssertionActivateSelector] &&
                      [MBAssertionClass instancesRespondToSelector:MBAssertionInvalidateSelector];
    });
    return MBAvailable;
}

void MukageNativeVisibilityActivate(NSArray<NSNumber *> *allowedSystemItems,
                                    NSArray<NSString *> *allowedBundleIdentifiers,
                                    void (^completion)(id _Nullable, NSError * _Nullable)) {
    if (completion == nil) {
        return;
    }
    if (!MukageNativeVisibilityIsAvailable()) {
        dispatch_async(dispatch_get_main_queue(), ^{
            completion(nil, MukageNativeVisibilityError(@"MenuBarClientCore is unavailable on this system."));
        });
        return;
    }

    // The framework requires immutable NSArray instances; Swift may hand over
    // mutable or lazily-bridged collections.
    NSArray *systemItems = [allowedSystemItems copy] ?: @[];
    NSArray *bundleIdentifiers = [allowedBundleIdentifiers copy] ?: @[];

    MukagePerformOnMain(^{
        id assertion = nil;
        NSError *error = nil;

        @try {
            id configuration = ((MBConfigurationInit)objc_msgSend)(
                [MBConfigurationClass alloc],
                MBConfigurationInitSelector,
                systemItems,
                bundleIdentifiers
            );
            if (configuration == nil) {
                error = MukageNativeVisibilityError(@"MenuBarClientCore rejected the assessment configuration.");
            } else {
                assertion = [[MBAssertionClass alloc] init];
                if (assertion == nil) {
                    error = MukageNativeVisibilityError(@"MenuBarClientCore could not create an assertion.");
                } else {
                    ((MBAssertionActivate)objc_msgSend)(
                        assertion,
                        MBAssertionActivateSelector,
                        configuration,
                        ^(NSError *activationError) {
                            // The framework may call back on any queue.
                            dispatch_async(dispatch_get_main_queue(), ^{
                                if (activationError != nil) {
                                    completion(nil, activationError);
                                } else {
                                    completion(assertion, nil);
                                }
                            });
                        }
                    );
                    return;
                }
            }
        } @catch (NSException *exception) {
            assertion = nil;
            error = MukageNativeVisibilityError(exception.reason ?: @"MenuBarClientCore raised an exception.");
        }

        completion(assertion, error);
    });
}

void MukageNativeVisibilityInvalidate(id assertion) {
    if (assertion == nil || !MukageNativeVisibilityIsAvailable()) {
        return;
    }
    MukagePerformOnMain(^{
        @try {
            ((MBAssertionInvalidate)objc_msgSend)(assertion, MBAssertionInvalidateSelector);
        } @catch (NSException *exception) {
            NSLog(@"Mukage: could not invalidate menu bar assertion: %@", exception.reason);
        }
    });
}
