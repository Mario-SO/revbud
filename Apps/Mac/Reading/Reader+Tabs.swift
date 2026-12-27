import Reading
import SwiftUI

/// The room that tabs take.
extension Reader {
    var tabsHeight: CGFloat { usesTabs ? WindowLayout.tabsHeight : 0 }

    var smallestPane: CGSize {
        CGSize(width: WindowLayout.smallestPane.width, height: WindowLayout.smallestPane.height + tabsHeight)
    }

    var isLandingAmongTabs: Bool { if case .among = landing { true } else { false } }
}
