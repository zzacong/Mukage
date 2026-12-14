import ServiceManagement

struct LoginItemManager {
    var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    /// Throws when the system rejects the change, such as while the user's
    /// approval is still required in System Settings.
    func toggle() throws {
        let service = SMAppService.mainApp
        if isEnabled {
            try service.unregister()
        } else {
            try service.register()
        }
    }
}
