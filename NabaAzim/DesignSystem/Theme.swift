import SwiftUI

/// Colours and fonts. Colours live in the asset catalog with a light and a dark value each.
enum Theme {
    /// The single accent: bronze in light mode, soft gold in dark mode.
    static let tint = Color("AccentColor")
    static let background = Color("Background")
    /// Warm surface behind typographic covers.
    static let cover = Color("Cover")
    static let secondaryText = Color("SecondaryText")
    /// Very light fill for the few boxes the design allows (no borders, no shadows).
    static let fill = Color.primary.opacity(0.06)

    static let horizontalMargin: CGFloat = 20
    static let sectionSpacing: CGFloat = 30
    static let cornerRadius: CGFloat = 22
}

extension Font {
    /// Noto Naskh Arabic Bold, only for large titles and big numbers. Scales with Dynamic Type.
    static func naskh(_ size: CGFloat, relativeTo style: Font.TextStyle = .title) -> Font {
        .custom("NotoNaskhArabic-Bold", size: size, relativeTo: style)
    }

    /// The King Fahd Complex Uthmanic Hafs font, only for Quran text.
    static func quran(_ size: CGFloat) -> Font {
        .custom("KFGQPCUthmanicScriptHAFS", size: size, relativeTo: .title)
    }
}

extension View {
    /// Liquid Glass on iOS 26, a system material before it. Only for controls that float
    /// above content (Apple: glass belongs to the navigation layer, not to content).
    @ViewBuilder
    func floatingGlass<S: Shape>(in shape: S) -> some View {
        if #available(iOS 26, *) {
            self.glassEffect(.regular.interactive(), in: shape)
        } else {
            self.background(.ultraThinMaterial, in: shape)
        }
    }

    /// The soft box used for «أكمل», suggestions and releases.
    func softBox(cornerRadius: CGFloat = Theme.cornerRadius) -> some View {
        background(Theme.fill, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}
