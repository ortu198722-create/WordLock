import SwiftUI
import WidgetKit

/// Single-line widget displayed above the Lock Screen clock.
struct LockScreenInlineView: View {
    let entry: WordLockTimelineEntry

    var body: some View {
        switch entry.state {
        case .question(let question):
            Label(question.prompt, systemImage: "book.closed.fill")
        case .feedback(let feedback):
            Label(
                "\(feedback.isCorrect ? "✓" : "✗") \(feedback.correctAnswer)",
                systemImage: feedback.isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill"
            )
        case .empty:
            Label("WordLock", systemImage: "book.closed.fill")
        }
    }
}
