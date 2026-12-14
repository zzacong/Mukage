import AppKit

final class MenubarController: NSObject {
    private enum State {
        case collapsed
        case expanded
    }

    private static let autoCollapseDelay: TimeInterval = 10
    private static let expandedSeparatorWidth: CGFloat = 12
    private static let collapsedSeparatorWidth: CGFloat = 10_000

    private let toggleItem: NSStatusItem
    private let separatorItem: NSStatusItem
    private let loginItemManager = LoginItemManager()

    private var state: State = .expanded
    private var isCommandDown = false
    private var collapseTimer: Timer?
    private var eventMonitors: [Any] = []

    override init() {
        // New status items are inserted to the left of existing ones, so creating
        // the Toggle first puts the Separator on its left on first launch.
        toggleItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        separatorItem = NSStatusBar.system.statusItem(withLength: Self.expandedSeparatorWidth)
        super.init()

        toggleItem.autosaveName = "Mukage.Toggle"
        separatorItem.autosaveName = "Mukage.Separator"

        toggleItem.button?.target = self
        toggleItem.button?.action = #selector(handleToggleClick(_:))
        toggleItem.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])

        separatorItem.button?.target = self
        separatorItem.button?.action = #selector(handleSeparatorClick(_:))
        separatorItem.button?.sendAction(on: [.rightMouseUp])

        applyAppearance()
        installEventMonitors()

        // Status item windows are laid out only after the first run loop turn, and
        // the guard needs their real frames before deciding whether collapsing is safe.
        perform(#selector(collapseAtStartup), with: nil, afterDelay: 0.1)
    }

    func tearDown() {
        invalidateCollapseTimer()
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
            presentMenu(for: toggleItem)
        } else {
            switch state {
            case .collapsed: expand()
            case .expanded: collapse()
            }
        }
    }

    @objc private func handleSeparatorClick(_ sender: NSStatusBarButton) {
        // When Collapsed the Separator is an enormous invisible target; only give
        // it the menu while Expanded, where its hit area is a small line.
        guard state == .expanded else { return }
        presentMenu(for: separatorItem)
    }

    private func expand() {
        guard state == .collapsed else { return }
        state = .expanded
        applyAppearance()
        scheduleCollapseTimer()
    }

    private func collapse() {
        guard state == .expanded else { return }
        guard isToggleClearOfSeparator else { return }

        state = .collapsed
        invalidateCollapseTimer()
        applyAppearance()
    }

    private func applyAppearance() {
        switch state {
        case .collapsed:
            separatorItem.length = Self.collapsedSeparatorWidth
            separatorItem.button?.image = nil
            toggleItem.button?.image = toggleImage(expanded: false)
        case .expanded:
            separatorItem.length = Self.expandedSeparatorWidth
            separatorItem.button?.image = Self.separatorImage
            toggleItem.button?.image = toggleImage(expanded: true)
        }
    }

    private func toggleImage(expanded: Bool) -> NSImage? {
        let image = NSImage(
            systemSymbolName: expanded ? "chevron.right" : "chevron.left",
            accessibilityDescription: expanded ? "Collapse" : "Expand"
        )
        image?.isTemplate = true
        return image
    }

    /// Collapsing gives the Separator an enormous width, so the Toggle must sit
    /// to its right or it would be pushed off-screen along with the hidden icons.
    private var isToggleClearOfSeparator: Bool {
        guard let separatorWindow = separatorItem.button?.window,
              let toggleWindow = toggleItem.button?.window,
              separatorWindow.frame.height > 0,
              toggleWindow.frame.height > 0
        else {
            return true
        }
        return separatorWindow.frame.origin.x < toggleWindow.frame.origin.x
    }

    private static let separatorImage: NSImage = {
        let image = NSImage(size: NSSize(width: 1, height: 12), flipped: false) { rect in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: rect, xRadius: rect.width / 2, yRadius: rect.width / 2).fill()
            return true
        }
        image.isTemplate = true
        return image
    }()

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

    private func presentMenu(for item: NSStatusItem) {
        // Assigning the menu only for this click keeps left-click toggling the
        // state; a permanently assigned menu would swallow the left-click.
        item.menu = makeMenu()
        item.button?.performClick(nil)
        item.menu = nil
    }

    private func makeMenu() -> NSMenu {
        let menu = NSMenu()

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
