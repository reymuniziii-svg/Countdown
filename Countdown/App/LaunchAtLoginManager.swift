import Foundation
import ServiceManagement

@MainActor
final class LaunchAtLoginManager: ObservableObject {
    static let shared = LaunchAtLoginManager()

    @Published private(set) var isEnabled = false
    @Published private(set) var requiresApproval = false
    @Published private(set) var statusDescription = "Unavailable"
    @Published private(set) var lastError: String?

    private let service = SMAppService.mainApp

    private init() {
        refreshStatus()
    }

    var canManageLaunchAtLogin: Bool {
        Bundle.main.bundleURL.pathExtension == "app"
    }

    func refreshStatus() {
        let status = service.status
        isEnabled = status == .enabled
        requiresApproval = status == .requiresApproval
        statusDescription = description(for: status)
    }

    func setEnabled(_ enabled: Bool) {
        guard canManageLaunchAtLogin else {
            lastError = "Install Countdown.app before enabling launch at login."
            refreshStatus()
            return
        }

        do {
            if enabled {
                try service.register()
            } else {
                try service.unregister()
            }
        } catch {
            let nsError = error as NSError
            let message = nsError.localizedDescription.trimmingCharacters(in: .whitespacesAndNewlines)
            lastError = message.isEmpty ? fallbackErrorMessage(for: enabled) : message
        }

        refreshStatus()

        if enabled, service.status == .requiresApproval {
            lastError = "Approve Countdown in System Settings > General > Login Items."
        } else if isEnabled == enabled {
            lastError = nil
        }
    }

    func openSystemSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }

    private func description(for status: SMAppService.Status) -> String {
        switch status {
        case .enabled:
            "Enabled"
        case .requiresApproval:
            "Needs approval"
        case .notFound:
            "App bundle unavailable"
        case .notRegistered:
            "Disabled"
        @unknown default:
            "Unknown"
        }
    }

    private func fallbackErrorMessage(for isEnabling: Bool) -> String {
        switch service.status {
        case .requiresApproval:
            return "Approve Countdown in System Settings > General > Login Items."
        case .notFound:
            return "Install Countdown.app before enabling launch at login."
        case .enabled where !isEnabling:
            return "macOS still reports Countdown as enabled."
        default:
            return isEnabling
                ? "Couldn't enable launch at login."
                : "Couldn't disable launch at login."
        }
    }
}
