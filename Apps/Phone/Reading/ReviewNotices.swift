import DesignSystem
import Reviews
import SwiftUI

/// Things the reviewer must know before trusting what is on screen.
struct ReviewNotices: View {
    let review: Review

    @Environment(ReviewDesk.self) private var desk

    var body: some View {
        if let warning = review.pullRequest.warningAboutMissingFiles { Text(warning) }
        if let problem = desk.problem { Text(problem.reason.explanation) }
        if desk.hasUnsavedChanges { Text("Your last change could not be saved to this iPhone.") }

        if let secondPass = desk.secondPass {
            Section {
                Text(secondPass.announcement)
                Button("Review new version") { desk.moveOn() }
            }
        }
    }
}
