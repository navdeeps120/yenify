import SwiftUI

enum Theme {
    static let paper = Color(red: 0.965, green: 0.945, blue: 0.910)
    static let card = Color(red: 1.000, green: 0.992, blue: 0.973)
    static let ink = Color(red: 0.110, green: 0.098, blue: 0.082)
    static let muted = Color(red: 0.420, green: 0.380, blue: 0.340)
    static let accent = Color(red: 0.769, green: 0.271, blue: 0.176)
    static let good = Color(red: 0.184, green: 0.420, blue: 0.310)
    static let transfer = Color(red: 0.239, green: 0.353, blue: 0.502)
    static let line = Color(red: 0.860, green: 0.820, blue: 0.760)
}

struct CardBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(16)
            .background(Theme.card)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Theme.line, lineWidth: 1)
            )
    }
}

extension View {
    func yenifyCard() -> some View {
        modifier(CardBackground())
    }
}
