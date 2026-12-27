import SwiftUI

extension View {
    /// Asks before going on with something that would throw away words nobody saved.
    func asksBeforeLosingAComment(in session: ReadingSession) -> some View {
        modifier(LosingAComment(session: session))
    }
}

private struct LosingAComment: ViewModifier {
    @Bindable var session: ReadingSession

    func body(content: Content) -> some View {
        content.alert("Discard this comment?", isPresented: isAsking, presenting: session.interruption) { goOn in
            Button("Discard comment", role: .destructive, action: goOn)
            Button("Keep writing", role: .cancel) {}
        } message: { _ in
            Text("What you wrote isn’t saved yet.")
        }
    }

    private var isAsking: Binding<Bool> {
        Binding { session.interruption != nil } set: { if !$0 { session.interruption = nil } }
    }
}
