import AppKit
import Observation
import Reviews

/// Keeps what was written from being lost when the app goes away.
@Observable
final class Quitting: NSObject, NSApplicationDelegate {
    @ObservationIgnored var desk: ReviewDesk?
    @ObservationIgnored weak var session: ReadingSession?

    func applicationShouldTerminate(_ app: NSApplication) -> NSApplication.TerminateReply {
        if let session, session.markup.draft?.hasNewWords == true {
            app.activate()
            app.windows.first { $0.identifier?.rawValue.hasPrefix("review") == true }?.makeKeyAndOrderFront(nil)
            session.leaveDraft { app.terminate(nil) }
            return .terminateCancel
        }

        // The last changes may still be on their way to the disk.
        Task {
            await desk?.finishSaving()
            app.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }
}
