import AppKit
import Observation
import Sparkle

/// New versions, from downloads.revbud.app. Only released copies carry the address and its key
/// (Release/updates.plist), so builds from Xcode never replace themselves.
@Observable
final class Updater {
    /// A version the daily check found. It is offered in the menu and where reviews are opened, so
    /// no window gets in the way of a review.
    private(set) var available: String?
    @ObservationIgnored private var controller: SPUStandardUpdaterController?
    @ObservationIgnored private var reminders: Reminders?

    var works: Bool { controller != nil }

    init() {
        guard Bundle.main.object(forInfoDictionaryKey: "SUPublicEDKey") != nil else { return }
        let reminders = Reminders { [weak self] in self?.available = $0 }
        self.reminders = reminders
        controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: reminders)
    }

    /// Looks again, or shows the update that was found.
    func check() { controller?.checkForUpdates(nil) }
}

private final class Reminders: NSObject, @preconcurrency SPUStandardUserDriverDelegate {
    private let found: (String?) -> Void

    init(found: @escaping (String?) -> Void) { self.found = found }

    var supportsGentleScheduledUpdateReminders: Bool { true }

    func standardUserDriverShouldHandleShowingScheduledUpdate(_ update: SUAppcastItem, andInImmediateFocus immediateFocus: Bool) -> Bool { false }

    func standardUserDriverWillHandleShowingUpdate(_ handleShowingUpdate: Bool, forUpdate update: SUAppcastItem, state: SPUUserUpdateState) {
        if !handleShowingUpdate { found(update.displayVersionString) }
    }

    func standardUserDriverDidReceiveUserAttention(forUpdate update: SUAppcastItem) { found(nil) }

    func standardUserDriverWillFinishUpdateSession() { found(nil) }
}
