import AppKit
import ApplicationServices

/// Reads the menubar icon inventory of running apps so we know which of them
/// have icons to the right of the Toggle.
final class MenuBarInventory {
    nonisolated struct Item: Sendable {
        /// Nil when the process publishes no bundle identifier.
        let bundleIdentifier: String?
        /// Frame in Accessibility coordinates: origin at the top-left of the
        /// primary display, y growing downwards.
        let frame: CGRect
        /// The app refused Accessibility or kept timing out. Fail open: keep it
        /// visible rather than hiding an icon we could not locate.
        let isUnreadable: Bool
    }

    private var hasPromptedForAccessibility = false

    var isAuthorized: Bool {
        AXIsProcessTrusted()
    }

    /// Prompts at most once per launch: macOS ignores repeat prompts and
    /// spamming the user is worse than a silent wait for the grant.
    func requestAuthorization() {
        guard !hasPromptedForAccessibility else { return }
        hasPromptedForAccessibility = true
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    func snapshot(completion: @escaping @MainActor ([Item]) -> Void) {
        let apps = Self.targetApplications()

        DispatchQueue.global(qos: .userInitiated).async {
            let results = UnsafeMutablePointer<[Item]?>.allocate(capacity: apps.count)
            results.initialize(repeating: nil, count: apps.count)
            let needsRetry = UnsafeMutablePointer<Bool>.allocate(capacity: apps.count)
            needsRetry.initialize(repeating: false, count: apps.count)
            defer {
                results.deinitialize(count: apps.count)
                results.deallocate()
                needsRetry.deinitialize(count: apps.count)
                needsRetry.deallocate()
            }

            // A short timeout keeps one wedged app from stalling the snapshot;
            // the retry pass below gives slow apps a second chance.
            DispatchQueue.concurrentPerform(iterations: apps.count) { index in
                let app = apps[index]
                let result = Self.read(pid: app.pid, bundleIdentifier: app.bundleIdentifier, timeout: 0.1)
                if result.needsRetry {
                    needsRetry[index] = true
                } else {
                    results[index] = result.items
                }
            }

            let retryIndices = (0..<apps.count).filter { needsRetry[$0] }
            DispatchQueue.concurrentPerform(iterations: retryIndices.count) { offset in
                let index = retryIndices[offset]
                let app = apps[index]
                let result = Self.read(pid: app.pid, bundleIdentifier: app.bundleIdentifier, timeout: 0.5)
                results[index] = result.needsRetry ? Self.unreadable(app.bundleIdentifier) : result.items
            }

            let items = (0..<apps.count).flatMap { results[$0] ?? [] }
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    completion(items)
                }
            }
        }
    }

    private static func targetApplications() -> [(pid: pid_t, bundleIdentifier: String?)] {
        let ownPID = ProcessInfo.processInfo.processIdentifier
        return NSWorkspace.shared.runningApplications.compactMap { app in
            guard app.processIdentifier != ownPID else { return nil }
            // Helper processes never own a menubar icon.
            if let extensionName = app.bundleURL?.pathExtension,
               extensionName == "xpc" || extensionName == "appex" {
                return nil
            }
            return (app.processIdentifier, app.bundleIdentifier)
        }
    }

    private struct ReadResult {
        var items: [Item]
        var needsRetry: Bool
    }

    private enum FrameRead {
        case frame(CGRect)
        case retry
        case unavailable
    }

    private nonisolated static func read(
        pid: pid_t,
        bundleIdentifier: String?,
        timeout: Float
    ) -> ReadResult {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, timeout)

        var extrasValue: CFTypeRef?
        let extrasError = AXUIElementCopyAttributeValue(
            app,
            kAXExtrasMenuBarAttribute as CFString,
            &extrasValue
        )
        if extrasError == .cannotComplete {
            return ReadResult(items: [], needsRetry: true)
        }
        guard extrasError == .success,
              let extrasValue,
              CFGetTypeID(extrasValue) == AXUIElementGetTypeID()
        else {
            return readable(app) ? ReadResult(items: [], needsRetry: false)
                                 : ReadResult(items: unreadable(bundleIdentifier), needsRetry: false)
        }
        let extras = extrasValue as! AXUIElement

        var childrenValue: CFTypeRef?
        let childrenError = AXUIElementCopyAttributeValue(
            extras,
            kAXChildrenAttribute as CFString,
            &childrenValue
        )
        if childrenError == .cannotComplete {
            return ReadResult(items: [], needsRetry: true)
        }
        guard childrenError == .success,
              let children = childrenValue as? [AXUIElement]
        else {
            return readable(app) ? ReadResult(items: [], needsRetry: false)
                                 : ReadResult(items: unreadable(bundleIdentifier), needsRetry: false)
        }

        var frames: [CGRect] = []
        for child in children {
            switch frame(of: child) {
            case .frame(let frame):
                frames.append(frame)
            case .retry:
                // Retry the whole app so the second pass does not report a
                // partial set of icons as if it were complete.
                return ReadResult(items: [], needsRetry: true)
            case .unavailable:
                // An icon we cannot measure might sit right of the Toggle;
                // fail open for the whole app rather than hiding it.
                return ReadResult(items: unreadable(bundleIdentifier), needsRetry: false)
            }
        }

        let items = frames.map { Item(bundleIdentifier: bundleIdentifier, frame: $0, isUnreadable: false) }
        return ReadResult(items: items, needsRetry: false)
    }

    private nonisolated static func frame(of element: AXUIElement) -> FrameRead {
        var positionValue: CFTypeRef?
        let positionError = AXUIElementCopyAttributeValue(
            element,
            kAXPositionAttribute as CFString,
            &positionValue
        )
        if positionError == .cannotComplete {
            return .retry
        }
        guard positionError == .success,
              let positionValue,
              CFGetTypeID(positionValue) == AXValueGetTypeID()
        else {
            return .unavailable
        }

        var sizeValue: CFTypeRef?
        let sizeError = AXUIElementCopyAttributeValue(
            element,
            kAXSizeAttribute as CFString,
            &sizeValue
        )
        if sizeError == .cannotComplete {
            return .retry
        }
        guard sizeError == .success,
              let sizeValue,
              CFGetTypeID(sizeValue) == AXValueGetTypeID()
        else {
            return .unavailable
        }

        var position = CGPoint.zero
        var size = CGSize.zero
        guard AXValueGetValue(positionValue as! AXValue, .cgPoint, &position),
              AXValueGetValue(sizeValue as! AXValue, .cgSize, &size)
        else {
            return .unavailable
        }

        return .frame(CGRect(origin: position, size: size))
    }

    private nonisolated static func readable(_ element: AXUIElement) -> Bool {
        var names: CFArray?
        guard AXUIElementCopyAttributeNames(element, &names) == .success,
              let names = names as? [String]
        else {
            return false
        }
        return names.contains(kAXRoleAttribute as String)
    }

    private nonisolated static func unreadable(_ bundleIdentifier: String?) -> [Item] {
        [Item(bundleIdentifier: bundleIdentifier, frame: .zero, isUnreadable: true)]
    }
}
