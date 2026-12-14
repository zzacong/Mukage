import AppKit

final class MenubarController: NSObject {
    private enum State {
        case collapsed
        case expanded
    }

    private static let autoCollapseDelay: TimeInterval = 10
    private static let ownBundleIdentifier = Bundle.main.bundleIdentifier ?? ""
    private static let excludedBundleIdentifiers: Set<String> = [
        "com.apple.MenuBarAgent",
        "com.apple.controlcenter",
    ]

    private let toggleItem: NSStatusItem
    private let loginItemManager = LoginItemManager()
    private let inventory = MenuBarInventory()
    private let nativeVisibility = NativeVisibility()

    private var state: State = .expanded
    private var isCommandDown = false
    private var collapseTimer: Timer?
    private var eventMonitors: [Any] = []
    private var visibilityGeneration = 0

    override init() {
        toggleItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()

        toggleItem.autosaveName = "Mukage.Toggle"

        toggleItem.button?.target = self
        toggleItem.button?.action = #selector(handleToggleClick(_:))
        toggleItem.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])

        applyAppearance()
        installEventMonitors()

        // Status item windows are laid out only after the first run loop turn,
        // and the accessibility snapshot needs the Toggle's placed frame.
        perform(#selector(collapseAtStartup), with: nil, afterDelay: 0.2)
    }

    func tearDown() {
        visibilityGeneration &+= 1
        invalidateCollapseTimer()
        nativeVisibility.invalidate()
        for monitor in eventMonitors {
            NSEvent.removeMonitor(monitor)
        }
        eventMonitors.removeAll()
    }

    @objc private func collapseAtStartup() {
        collapse()
    }

    @objc private func handleToggleClick(_ sender: NSStatusBarButton) {
        guard let event = NSApp.currentEvent else { return }
        if event.type == .rightMouseUp || event.modifierFlags.contains(.control) {
            presentMenu()
        } else {
            switch state {
            case .collapsed: expand()
            case .expanded: collapse()
            }
        }
    }

    private func expand() {
        guard state == .collapsed else { return }

        visibilityGeneration &+= 1
        nativeVisibility.invalidate()
        state = .expanded
        applyAppearance()
        scheduleCollapseTimer()
    }

    private func collapse() {
        guard state == .expanded else { return }
        guard nativeVisibility.isAvailable else { return }
        guard canHideIconsHere else { return }
        guard inventory.isAuthorized else {
            inventory.requestAuthorization()
            return
        }
        guard let toggleWindow = toggleItem.button?.window else { return }

        let toggleFrame = toggleWindow.frame
        // A not-yet-placed Toggle has no usable frame to divide the menubar.
        guard toggleFrame.width > 0, toggleFrame.height > 0 else { return }
        guard let toggleScreen = screenContaining(toggleFrame) else { return }

        visibilityGeneration &+= 1
        let generation = visibilityGeneration

        inventory.snapshot { [weak self] items in
            guard let self,
                  generation == self.visibilityGeneration,
                  self.state == .expanded
            else {
                return
            }

            let visible = self.visibleBundleIdentifiers(
                from: items,
                toggleFrame: toggleFrame,
                toggleScreen: toggleScreen
            )
            self.nativeVisibility.activate(visibleBundleIdentifiers: visible) { [weak self] succeeded in
                guard let self, generation == self.visibilityGeneration else { return }
                if succeeded {
                    self.state = .collapsed
                    self.invalidateCollapseTimer()
                } else {
                    self.state = .expanded
                }
                self.applyAppearance()
            }
        }
    }

    private func applyAppearance() {
        toggleItem.button?.image = toggleImage(expanded: state == .expanded)
    }

    private func toggleImage(expanded: Bool) -> NSImage? {
        let image = NSImage(
            systemSymbolName: expanded ? "chevron.right" : "chevron.left",
            accessibilityDescription: expanded ? "Collapse" : "Expand"
        )
        image?.isTemplate = true
        return image
    }

    /// macOS 27 only keeps an app's own status item visible under a visibility
    /// restriction when it runs from `/Applications`. Refuse to collapse
    /// anywhere else so Mukage never hides its own Toggle.
    private var canHideIconsHere: Bool {
        Bundle.main.bundleURL
            .resolvingSymlinksInPath()
            .standardizedFileURL
            .path
            .hasPrefix("/Applications/")
    }

    private func screenContaining(_ frame: CGRect) -> NSScreen? {
        let center = CGPoint(x: frame.midX, y: frame.midY)
        if let screen = NSScreen.screens.first(where: { $0.frame.contains(center) }) {
            return screen
        }
        return NSScreen.screens.first { $0.frame.intersects(frame) }
    }

    /// A bundle stays visible when any of its icons sits to the right of the
    /// Toggle. Unreadable apps fail open so we never hide what we cannot see.
    private func visibleBundleIdentifiers(
        from items: [MenuBarInventory.Item],
        toggleFrame: CGRect,
        toggleScreen: NSScreen
    ) -> Set<String> {
        let isRightToLeft = NSApp.userInterfaceLayoutDirection == .rightToLeft
        var visible: Set<String> = []

        for item in items {
            guard let bundleIdentifier = item.bundleIdentifier,
                  bundleIdentifier != Self.ownBundleIdentifier,
                  !Self.excludedBundleIdentifiers.contains(bundleIdentifier)
            else {
                continue
            }

            if item.isUnreadable {
                visible.insert(bundleIdentifier)
                continue
            }

            guard isOnDisplay(item.frame, of: toggleScreen) else { continue }

            // Accessibility x is screen-absolute, so it compares directly with
            // the AppKit Toggle frame; only y needs a coordinate flip.
            let isRightOfToggle = isRightToLeft
                ? item.frame.midX <= toggleFrame.midX
                : item.frame.midX >= toggleFrame.midX
            if isRightOfToggle {
                visible.insert(bundleIdentifier)
            }
        }

        return visible
    }

    private func isOnDisplay(_ axFrame: CGRect, of screen: NSScreen) -> Bool {
        let primaryHeight = NSScreen.screens.first?.frame.height ?? 0
        let appKitFrame = CGRect(
            x: axFrame.minX,
            y: primaryHeight - axFrame.maxY,
            width: axFrame.width,
            height: axFrame.height
        )

        let candidates = NSScreen.screens.filter { candidate in
            appKitFrame.midX >= candidate.frame.minX && appKitFrame.midX < candidate.frame.maxX
        }
        guard !candidates.isEmpty else { return true }

        // Stacked displays share a horizontal range, so the menu bar's top edge
        // disambiguates which display the icon belongs to.
        let nearest = candidates.min {
            abs($0.frame.maxY - appKitFrame.maxY) < abs($1.frame.maxY - appKitFrame.maxY)
        }
        return nearest?.frame == screen.frame
    }

    private func scheduleCollapseTimer() {
        invalidateCollapseTimer()
        collapseTimer = Timer.scheduledTimer(
            timeInterval: Self.autoCollapseDelay,
            target: self,
            selector: #selector(autoCollapseTimerFired),
            userInfo: nil,
            repeats: false
        )
    }

    private func invalidateCollapseTimer() {
        collapseTimer?.invalidate()
        collapseTimer = nil
    }

    @objc private func autoCollapseTimerFired() {
        collapseTimer = nil
        guard state == .expanded else { return }

        // ⌘-drag rearranges menubar icons; stay Expanded until ⌘ is released,
        // which starts a fresh 10-second countdown.
        if NSEvent.modifierFlags.contains(.command) {
            return
        }
        collapse()
    }

    private func installEventMonitors() {
        // The local monitor sees events sent to Mukage, the global one sees
        // everything else; modifier changes need both because the app is rarely frontmost.
        if let global = NSEvent.addGlobalMonitorForEvents(matching: .flagsChanged, handler: { [weak self] event in
            self?.handleFlagsChanged(event)
        }) {
            eventMonitors.append(global)
        }
        if let local = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged, handler: { [weak self] event in
            self?.handleFlagsChanged(event)
            return event
        }) {
            eventMonitors.append(local)
        }
    }

    private func handleFlagsChanged(_ event: NSEvent) {
        let commandIsDown = event.modifierFlags.contains(.command)
        let commandWasReleased = isCommandDown && !commandIsDown
        isCommandDown = commandIsDown

        guard commandWasReleased, state == .expanded else { return }
        scheduleCollapseTimer()
    }

    private func presentMenu() {
        // Assigning the menu only for this click keeps left-click toggling the
        // state; a permanently assigned menu would swallow the left-click.
        toggleItem.menu = makeMenu()
        toggleItem.button?.performClick(nil)
        toggleItem.menu = nil
    }

    private func makeMenu() -> NSMenu {
        let menu = NSMenu()

        if !canHideIconsHere {
            let moveToApplications = NSMenuItem(
                title: "Move to /Applications to hide icons",
                action: nil,
                keyEquivalent: ""
            )
            moveToApplications.isEnabled = false
            menu.addItem(moveToApplications)
            menu.addItem(.separator())
        } else if !inventory.isAuthorized {
            let grantAccess = NSMenuItem(
                title: "Grant Accessibility Access…",
                action: #selector(grantAccessibility),
                keyEquivalent: ""
            )
            grantAccess.target = self
            menu.addItem(grantAccess)
            menu.addItem(.separator())
        }

        let launchAtLogin = NSMenuItem(
            title: "Launch at Login",
            action: #selector(toggleLaunchAtLogin),
            keyEquivalent: ""
        )
        launchAtLogin.target = self
        launchAtLogin.state = loginItemManager.isEnabled ? .on : .off
        menu.addItem(launchAtLogin)

        menu.addItem(.separator())

        let about = NSMenuItem(title: "About Mukage", action: #selector(showAbout), keyEquivalent: "")
        about.target = self
        menu.addItem(about)

        let quit = NSMenuItem(title: "Quit Mukage", action: #selector(quit), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)

        return menu
    }

    @objc private func grantAccessibility() {
        inventory.requestAuthorization()
        guard let url = URL(
            string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
        ) else {
            return
        }
        NSWorkspace.shared.open(url)
    }

    @objc private func toggleLaunchAtLogin() {
        do {
            try loginItemManager.toggle()
        } catch {
            NSApp.activate()
            let alert = NSAlert()
            alert.messageText = "Couldn’t update “Launch at Login”."
            alert.informativeText = error.localizedDescription
            alert.runModal()
        }
    }

    @objc private func showAbout() {
        NSApp.activate()
        NSApp.orderFrontStandardAboutPanel(nil)
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
