#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Whether the private MenuBarClientCore framework exposes the assessment-mode
/// API this app relies on.
BOOL MukageNativeVisibilityIsAvailable(void);

/// Restricts the menubar to the given system item identifiers and bundle
/// identifiers. The completion always runs on the main queue. On success,
/// `assertion` must be passed back to `MukageNativeVisibilityInvalidate` to
/// restore the menubar.
void MukageNativeVisibilityActivate(
    NSArray<NSNumber *> *allowedSystemItems,
    NSArray<NSString *> *allowedBundleIdentifiers,
    void (^completion)(id _Nullable assertion, NSError * _Nullable error)
);

/// Releases an assertion returned by `MukageNativeVisibilityActivate`.
void MukageNativeVisibilityInvalidate(id _Nullable assertion);

NS_ASSUME_NONNULL_END
