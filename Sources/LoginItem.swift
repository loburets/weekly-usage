import AppKit
import Observation
import ServiceManagement

@MainActor
final class UsageAppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        LoginItem.shared.configureOnFirstInstalledLaunch()
    }
}

@MainActor @Observable
final class LoginItem {
    static let shared = LoginItem()

    private let service = SMAppService.mainApp
    private let preferenceKey = "loginItemConfigured"
    private(set) var status: SMAppService.Status = .notRegistered
    private var error: String?

    var isRegistered: Bool {
        status == .enabled || status == .requiresApproval
    }

    var message: String? {
        if let error { return error }
        if status == .requiresApproval {
            return "Approve Weekly Usage in System Settings to launch it at login."
        }
        return nil
    }

    func configureOnFirstInstalledLaunch() {
        refreshStatus()
        guard isInstalled,
              !UserDefaults.standard.bool(forKey: preferenceKey) else { return }
        if isRegistered {
            UserDefaults.standard.set(true, forKey: preferenceKey)
        } else {
            setEnabled(true)
        }
    }

    func refreshStatus() {
        status = service.status
    }

    func toggle() {
        refreshStatus()
        setEnabled(!isRegistered)
    }

    func openSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }

    private func setEnabled(_ enabled: Bool) {
        if enabled && !isInstalled {
            error = "Move Weekly Usage to Applications before enabling launch at login."
            return
        }

        do {
            if enabled {
                try service.register()
            } else {
                try service.unregister()
            }
            UserDefaults.standard.set(true, forKey: preferenceKey)
            error = nil
        } catch {
            self.error = enabled ? "Could not enable launch at login." : "Could not disable launch at login."
        }
        refreshStatus()
    }

    private var isInstalled: Bool {
        let directory = Bundle.main.bundleURL.deletingLastPathComponent().resolvingSymlinksInPath()
        let applications = FileManager.default.urls(for: .applicationDirectory, in: [.localDomainMask, .userDomainMask])
        return applications.contains { $0.resolvingSymlinksInPath().path == directory.path }
    }
}
