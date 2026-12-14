import AppKit

/// Owns the private-framework assertion that hides menubar icons and discards
/// stale asynchronous results.
final class NativeVisibility {
    private var assertion: AnyObject?
    private var generation = 0

    var isAvailable: Bool {
        MukageNativeVisibilityIsAvailable()
    }

    /// Restores every icon. Safe to call repeatedly.
    func invalidate() {
        generation &+= 1
        if let assertion {
            MukageNativeVisibilityInvalidate(assertion)
        }
        assertion = nil
    }

    /// Everything registered before this call is stale by the time the
    /// completion runs, so callers only apply the result they asked for.
    func activate(
        visibleBundleIdentifiers: Set<String>,
        completion: @escaping @MainActor (Bool) -> Void
    ) {
        generation &+= 1
        let token = generation
        let ownBundleIdentifier = Bundle.main.bundleIdentifier ?? ""

        var bundleIdentifiers = [ownBundleIdentifier]
        bundleIdentifiers.append(
            contentsOf: visibleBundleIdentifiers
                .filter { $0 != ownBundleIdentifier }
                .sorted()
        )

        let systemItems = (0..<64).map { NSNumber(value: $0) }
        MukageNativeVisibilityActivate(systemItems, bundleIdentifiers) { [weak self] newAssertion, error in
            guard let self else { return }
            MainActor.assumeIsolated {
                guard token == self.generation else {
                    if let newAssertion {
                        MukageNativeVisibilityInvalidate(newAssertion)
                    }
                    return
                }

                if error == nil, let newAssertion {
                    if let oldAssertion = self.assertion {
                        MukageNativeVisibilityInvalidate(oldAssertion)
                    }
                    self.assertion = newAssertion as AnyObject
                    completion(true)
                } else {
                    self.invalidate()
                    completion(false)
                }
            }
        }
    }
}
