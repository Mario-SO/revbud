import AppKit
import Observation
import Sparkle

/// New versions, from downloads.revbud.app. Only released copies carry the address and its key
/// (Release/updates.plist), so builds from Xcode never replace themselves.
@Observable
final class Updater {
    /// What came of looking when someone asked for it.
    enum Answer { case newest, noAnswer }

    /// A version that was found. It is offered in the menu, in Settings and where reviews are
    /// opened, so no window gets in the way of a review.
    private(set) var available: String?
    private(set) var isLooking = false
    /// Nil until someone asks, and while a new version is there.
    private(set) var answer: Answer?
    private(set) var lastLook: Date?
    /// Whether it looks once a day by itself.
    var looksDaily = false { didSet { controller?.updater.automaticallyChecksForUpdates = looksDaily } }

    @ObservationIgnored private var controller: SPUStandardUpdaterController?
    @ObservationIgnored private var reminders: Reminders?

    var works: Bool { controller != nil }

    init() {
        guard Bundle.main.object(forInfoDictionaryKey: "SUPublicEDKey") != nil else { return }
        let reminders = Reminders { [weak self] in self?.available = $0 } ended: { [weak self] in self?.end(with: $0) }
        self.reminders = reminders
        let controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: reminders, userDriverDelegate: reminders)
        looksDaily = controller.updater.automaticallyChecksForUpdates
        lastLook = controller.updater.lastUpdateCheckDate
        self.controller = controller
    }

    /// Looks again and says what came of it in a window, or shows the update that was found.
    func check() { controller?.checkForUpdates(nil) }

    /// Looks again without a window, for a place that shows the answer itself.
    func look() {
        guard let updater = controller?.updater, !updater.sessionInProgress else { return }
        isLooking = true
        answer = nil
        updater.checkForUpdateInformation()
    }

    private func end(with answer: Answer?) {
        lastLook = controller?.updater.lastUpdateCheckDate
        guard isLooking else { return }
        isLooking = false
        self.answer = answer
    }
}

private final class Reminders: NSObject, @preconcurrency SPUStandardUserDriverDelegate, SPUUpdaterDelegate {
    private let found: (String?) -> Void
    private let ended: (Updater.Answer?) -> Void

    init(found: @escaping (String?) -> Void, ended: @escaping (Updater.Answer?) -> Void) {
        self.found = found
        self.ended = ended
    }

    // MARK: In a window

    var supportsGentleScheduledUpdateReminders: Bool { true }

    func standardUserDriverShouldHandleShowingScheduledUpdate(_ update: SUAppcastItem, andInImmediateFocus immediateFocus: Bool) -> Bool { false }

    func standardUserDriverWillHandleShowingUpdate(_ handleShowingUpdate: Bool, forUpdate update: SUAppcastItem, state: SPUUserUpdateState) {
        if !handleShowingUpdate { found(update.displayVersionString) }
    }

    func standardUserDriverDidReceiveUserAttention(forUpdate update: SUAppcastItem) { found(nil) }

    func standardUserDriverWillFinishUpdateSession() { found(nil) }

    // MARK: Without one

    func updater(_ updater: SPUUpdater, didFinishUpdateCycleFor check: SPUUpdateCheck, error: (any Error)?) {
        guard check == .updateInformation else { return ended(nil) }
        switch (error as NSError?)?.code {
        case nil: ended(nil)
        case Int(SUError.noUpdateError.rawValue): ended(.newest)
        default: ended(.noAnswer)
        }
    }

    func updater(_ updater: SPUUpdater, didFindValidUpdate item: SUAppcastItem) {
        if updater.sessionInProgress { found(item.displayVersionString) }
    }
}
