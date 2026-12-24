import SwiftUI

enum Theme {
    static let paper = Color(red: 0.071, green: 0.063, blue: 0.055)
    static let card = Color(red: 0.145, green: 0.125, blue: 0.110)
    static let ink = Color(red: 0.965, green: 0.945, blue: 0.918)
    static let muted = Color(red: 0.690, green: 0.635, blue: 0.580)
    static let accent = Color(red: 0.910, green: 0.420, blue: 0.310)
    static let good = Color(red: 0.420, green: 0.780, blue: 0.580)
    static let transfer = Color(red: 0.520, green: 0.690, blue: 0.860)
    static let line = Color(red: 0.275, green: 0.235, blue: 0.205)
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

struct YenifyScreenBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .scrollContentBackground(.hidden)
            .background(Theme.paper.ignoresSafeArea())
            .toolbarBackground(Theme.paper, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .foregroundStyle(Theme.ink)
    }
}

extension View {
    func yenifyCard() -> some View {
        modifier(CardBackground())
    }

    func yenifyScreen() -> some View {
        modifier(YenifyScreenBackground())
    }
}
