import SwiftUI
import UIKit

/// The «نَبَأٌ عَظِيم» identity, taken from the website (nasser-qatami.github.io/qatami):
/// a pearl ground with a faint eight-point lattice, metallic-gold type, mihrab-arch doors
/// and a night-brown player. Every colour has a morning (light) and an evening (dark) value.
enum Theme {
    /// A colour with a light and a dark value, like the site's CSS variables.
    static func dynamic(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(rgb: dark) : UIColor(rgb: light) })
    }

    static func rgb(_ hex: UInt32, _ alpha: Double = 1) -> Color {
        Color(uiColor: UIColor(rgb: hex)).opacity(alpha)
    }

    // --bg, --bg-hi, --surface, --sunk
    static var bg: Color { dynamic(0xF5EDDB, 0x16100A) }
    static var bgHi: Color { dynamic(0xFFFDF6, 0x231A0F) }
    static var surface: Color { dynamic(0xFFFDF6, 0x1E160D) }
    static var sunk: Color { dynamic(0xEFE5CF, 0x120D07) }
    // --ink, --muted, --line, --line-strong
    static var ink: Color { dynamic(0x3A2A12, 0xF3E6C4) }
    static var muted: Color { dynamic(0x6B5532, 0xC2AE84) }
    static var line: Color { dynamic(0xE2D2AC, 0x3B2D18) }
    static var lineStrong: Color { dynamic(0xC9A24B, 0x8F6A22) }
    // --accent / --brass, --brass-soft, --bronze, --danger
    static var accent: Color { dynamic(0x8F6A22, 0xD9B45E) }
    static var brassSoft: Color { dynamic(0xF4EAD2, 0x2A2012) }
    static var bronze: Color { dynamic(0x7E5C1A, 0xE3C36A) }
    static var danger: Color { dynamic(0x9E2F22, 0xE0806F) }
    // --night, --night-ink, --night-muted: the player
    static var night: Color { dynamic(0x2B1F0E, 0x0E0A05) }
    static var nightInk: Color { rgb(0xF5E2AC) }
    static var nightMuted: Color { dynamic(0xCDB27A, 0xBFA572) }
    /// Text on a gold fill.
    static var onGold: Color { rgb(0xFFFDF6) }

    // Names the rest of the app already uses.
    static var tint: Color { accent }
    static var background: Color { bg }
    static var cover: Color { brassSoft }
    static var secondaryText: Color { muted }
    static var fill: Color { sunk }

    /// --gold: the metallic fill of buttons, the tab lens and ornaments.
    static var gold: LinearGradient {
        LinearGradient(stops: [
            Gradient.Stop(color: dynamic(0x6E4F14, 0x8F6A22), location: 0),
            Gradient.Stop(color: dynamic(0xC9A24B, 0xE3C36A), location: 0.39),
            Gradient.Stop(color: dynamic(0x8F6A22, 0xB8913A), location: 0.69),
            Gradient.Stop(color: dynamic(0xB8913A, 0xF0D78C), location: 1),
        ], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    /// --gold-text: the vertical sheen of large titles.
    static var goldText: LinearGradient {
        LinearGradient(stops: [
            Gradient.Stop(color: dynamic(0xA07A2A, 0xF8E7B4), location: 0.12),
            Gradient.Stop(color: dynamic(0x7E5C1A, 0xD9B45E), location: 0.55),
            Gradient.Stop(color: dynamic(0x5C4210, 0xA9832F), location: 0.95),
        ], startPoint: .top, endPoint: .bottom)
    }

    /// --gold-soft: the pale gold of the «تابع» card and doors.
    static var goldSoft: LinearGradient {
        LinearGradient(colors: [dynamic(0xFFFDF6, 0x241A0E), dynamic(0xF2E7CE, 0x1A130A)],
                       startPoint: .top, endPoint: .bottom)
    }

    /// The bright gold of the player's play button and the night seals.
    static var brightGold: LinearGradient {
        LinearGradient(colors: [rgb(0xC9A24B), rgb(0xF0D78C), rgb(0xB8913A)],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    /// Gold type on dark grounds (navbar titles, night cards).
    static var paleGoldText: LinearGradient {
        LinearGradient(colors: [rgb(0xFBEBB8), rgb(0xE3C36A), rgb(0xC9A24B)], startPoint: .top, endPoint: .bottom)
    }

    static let horizontalMargin: CGFloat = 16
    static let sectionSpacing: CGFloat = 34
    static let cornerRadius: CGFloat = 16
    /// Room left under scrolling content for the floating player and bar.
    static let bottomBarHeight: CGFloat = 60
}

extension UIColor {
    convenience init(rgb: UInt32) {
        self.init(red: CGFloat((rgb >> 16) & 0xFF) / 255,
                  green: CGFloat((rgb >> 8) & 0xFF) / 255,
                  blue: CGFloat(rgb & 0xFF) / 255, alpha: 1)
    }
}

// MARK: - Type

extension Font {
    /// Amiri Bold: the site's display face (titles, years, surah names).
    static func display(_ size: CGFloat, relativeTo style: Font.TextStyle = .title) -> Font {
        .custom("Amiri-Bold", size: size, relativeTo: style)
    }

    /// Amiri Regular, for quiet Arabic lines.
    static func amiri(_ size: CGFloat, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom("Amiri-Regular", size: size, relativeTo: style)
    }

    /// Kept for existing call sites: large titles and numbers now use the site's Amiri.
    static func naskh(_ size: CGFloat, relativeTo style: Font.TextStyle = .title) -> Font {
        display(size, relativeTo: style)
    }

    /// The King Fahd Complex Uthmanic Hafs font, only for Quran text.
    static func quran(_ size: CGFloat) -> Font {
        .custom("KFGQPCUthmanicScriptHAFS", size: size, relativeTo: .title)
    }

    /// Cairo: the site's interface face, sized like the system text style it replaces.
    static func ui(_ style: Font.TextStyle, _ weight: Font.Weight = .regular) -> Font {
        let size: CGFloat
        switch style {
        case .largeTitle: size = 32
        case .title: size = 26
        case .title2: size = 21
        case .title3: size = 19
        case .headline: size = 16
        case .subheadline: size = 14
        case .callout: size = 15
        case .footnote: size = 13
        case .caption: size = 12
        case .caption2: size = 11
        default: size = 15
        }
        let w: Font.Weight = style == .headline && weight == .regular ? .semibold : weight
        return .custom("Cairo-Regular", size: size, relativeTo: style).weight(w)
    }
}

extension View {
    /// Fills text with a gradient (the site's `background-clip:text`).
    func goldFill(_ gradient: LinearGradient = Theme.goldText) -> some View {
        foregroundStyle(gradient)
    }
}

// MARK: - Ground

/// The page ground: pearl, a soft light at the top, and the faint eight-point lattice.
struct SiteBackground: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ZStack {
            Theme.bg
            RadialGradient(colors: [Theme.bgHi, Theme.bgHi.opacity(0)], center: UnitPoint(x: 0.7, y: 0),
                           startRadius: 0, endRadius: 520)
            LatticePattern()
                .opacity(scheme == .dark ? 0.55 : 1)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// One 120-point tile of the site's lattice, repeated: two squares, a circle and four ticks.
struct LatticePattern: View {
    var body: some View {
        Canvas { ctx, size in
            let tile: CGFloat = 120
            var tilePath = Path()
            tilePath.addRect(CGRect(x: 35, y: 35, width: 50, height: 50))
            let rotated = Path(CGRect(x: 35, y: 35, width: 50, height: 50))
                .applying(CGAffineTransform(translationX: -60, y: -60)
                    .concatenating(CGAffineTransform(rotationAngle: .pi / 4))
                    .concatenating(CGAffineTransform(translationX: 60, y: 60)))
            tilePath.addPath(rotated)
            tilePath.addEllipse(in: CGRect(x: 47, y: 47, width: 26, height: 26))
            tilePath.move(to: CGPoint(x: 0, y: 60)); tilePath.addLine(to: CGPoint(x: 22, y: 60))
            tilePath.move(to: CGPoint(x: 98, y: 60)); tilePath.addLine(to: CGPoint(x: 120, y: 60))
            tilePath.move(to: CGPoint(x: 60, y: 0)); tilePath.addLine(to: CGPoint(x: 60, y: 22))
            tilePath.move(to: CGPoint(x: 60, y: 98)); tilePath.addLine(to: CGPoint(x: 60, y: 120))
            let color = Theme.rgb(0xB8913A, 0.55)
            var y: CGFloat = 0
            while y < size.height {
                var x: CGFloat = 0
                while x < size.width {
                    ctx.stroke(tilePath.applying(CGAffineTransform(translationX: x, y: y)), with: .color(color), lineWidth: 0.8)
                    x += tile
                }
                y += tile
            }
        }
        .allowsHitTesting(false)
    }
}

extension View {
    /// The site's page: lattice ground behind everything.
    func siteBackground() -> some View {
        background { SiteBackground() }
    }
}

// MARK: - Shapes

/// The mihrab arch: a round top (`border-radius: 999px 999px r r`) or a fixed top radius.
struct ArchShape: InsettableShape {
    var topRadius: CGFloat? = nil
    var bottomRadius: CGFloat = 22
    var inset: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: inset, dy: inset)
        guard r.width > 0, r.height > 0 else { return Path() }
        let top = min(max(0, (topRadius ?? r.width / 2) - inset), r.width / 2, r.height / 2)
        let bottom = min(max(0, bottomRadius - inset), r.width / 2, r.height / 2)
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.maxY - bottom))
        p.addLine(to: CGPoint(x: r.minX, y: r.minY + top))
        p.addArc(tangent1End: CGPoint(x: r.minX, y: r.minY), tangent2End: CGPoint(x: r.minX + top, y: r.minY), radius: top)
        p.addLine(to: CGPoint(x: r.maxX - top, y: r.minY))
        p.addArc(tangent1End: CGPoint(x: r.maxX, y: r.minY), tangent2End: CGPoint(x: r.maxX, y: r.minY + top), radius: top)
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - bottom))
        p.addArc(tangent1End: CGPoint(x: r.maxX, y: r.maxY), tangent2End: CGPoint(x: r.maxX - bottom, y: r.maxY), radius: bottom)
        p.addLine(to: CGPoint(x: r.minX + bottom, y: r.maxY))
        p.addArc(tangent1End: CGPoint(x: r.minX, y: r.maxY), tangent2End: CGPoint(x: r.minX, y: r.maxY - bottom), radius: bottom)
        p.closeSubpath()
        return p
    }

    func inset(by amount: CGFloat) -> ArchShape {
        var s = self
        s.inset += amount
        return s
    }
}

/// A small gold lozenge: the site's ornament before headings and between lines.
struct Diamond: View {
    var size: CGFloat = 8
    var body: some View {
        Rectangle()
            .fill(Theme.gold)
            .frame(width: size, height: size)
            .rotationEffect(.degrees(45))
            .frame(width: size * 1.42, height: size * 1.42)
            .accessibilityHidden(true)
    }
}

/// `.orn`: a hairline that fades in from both sides to a gold lozenge.
struct OrnamentDivider: View {
    var body: some View {
        HStack(spacing: 10) {
            LinearGradient(colors: [Theme.lineStrong.opacity(0), Theme.lineStrong], startPoint: .leading, endPoint: .trailing)
                .frame(height: 1)
            Diamond(size: 8)
            LinearGradient(colors: [Theme.lineStrong, Theme.lineStrong.opacity(0)], startPoint: .leading, endPoint: .trailing)
                .frame(height: 1)
        }
        .accessibilityHidden(true)
    }
}

/// The eight-point seal (two squares, one turned 45°) the site uses for play buttons and numbers.
struct EightPointSeal<Fill: ShapeStyle>: View {
    var fill: Fill
    var stroke: Color = Theme.lineStrong
    var lineWidth: CGFloat = 1.5
    var cornerRadius: CGFloat = 5
    var turned: Bool = false

    var body: some View {
        ZStack {
            square.rotationEffect(.degrees(turned ? 22.5 : 0))
            square.rotationEffect(.degrees(turned ? 67.5 : 45))
        }
        .accessibilityHidden(true)
    }

    private var square: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(fill)
            .overlay(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).strokeBorder(stroke, lineWidth: lineWidth))
            .padding(8)
    }
}

// MARK: - Surfaces

extension View {
    /// `.panel`: a surface card with a hairline border and a second gold line just inside it.
    func panelBox(cornerRadius: CGFloat = 22, padding: CGFloat = 18) -> some View {
        self
            .padding(padding)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).strokeBorder(Theme.line, lineWidth: 1))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius - 4, style: .continuous)
                    .strokeBorder(Theme.lineStrong.opacity(0.35), lineWidth: 1)
                    .padding(5)
                    .allowsHitTesting(false)
            )
            .shadow(color: Theme.rgb(0x6E4F14, 0.08), radius: 15, y: 10)
    }

    /// `.card`: the plain surface card used for releases and library tiles.
    func cardBox(cornerRadius: CGFloat = Theme.cornerRadius, padding: CGFloat = 16) -> some View {
        self
            .padding(padding)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).strokeBorder(Theme.line, lineWidth: 1))
            .shadow(color: Theme.rgb(0x6E4F14, 0.08), radius: 15, y: 10)
    }

    /// The soft box kept for older call sites; now the site's pale-gold card.
    func softBox(cornerRadius: CGFloat = Theme.cornerRadius) -> some View {
        background(Theme.goldSoft, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).strokeBorder(Theme.lineStrong, lineWidth: 1))
    }

    /// Kept so older code compiles; the site has no glass, only the frosted bottom bar.
    @ViewBuilder
    func floatingGlass<S: Shape>(in shape: S) -> some View {
        background(.ultraThinMaterial, in: shape)
    }
}

// MARK: - Buttons

/// `.btn.pri`: a gold capsule with pearl text.
struct GoldButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.ui(.subheadline, .semibold))
            .foregroundStyle(Theme.onGold)
            .padding(.horizontal, 18)
            .frame(minHeight: 40)
            .background(Theme.gold, in: .capsule)
            .shadow(color: Theme.rgb(0x6E4F14, 0.28), radius: 8, y: 6)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.88 : 1)
    }
}

/// `.btn`: a pearl capsule with a gold hairline.
struct OutlineButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.ui(.subheadline, .semibold))
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 18)
            .frame(minHeight: 40)
            .background(Theme.surface, in: .capsule)
            .overlay(Capsule().strokeBorder(Theme.lineStrong, lineWidth: 1))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.88 : 1)
    }
}

/// Press feedback used on cards and doors: a slight shrink, like the site's `:active`.
struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// `.filters`: a row of capsules, the chosen one filled with gold. Replaces segmented pickers.
struct PillPicker<Value: Hashable>: View {
    @Binding var selection: Value
    let options: [Value]
    let label: (Value) -> String

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                ForEach(options, id: \.self) { option in
                    let on = option == selection
                    Button { withAnimation(.snappy) { selection = option } } label: {
                        Text(label(option))
                            .font(.ui(.footnote, on ? .semibold : .regular))
                            .foregroundStyle(on ? Theme.onGold : Theme.muted)
                            .padding(.horizontal, 14)
                            .frame(minHeight: 34)
                            .background {
                                if on { Capsule().fill(Theme.gold) } else { Capsule().fill(Theme.surface) }
                            }
                            .overlay(Capsule().strokeBorder(on ? Color.clear : Theme.line, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            .padding(.horizontal, 1)
        }
        .scrollIndicators(.hidden)
    }
}

// MARK: - Page title

/// `.page-h`: a gold Amiri title with a muted line under it.
struct PageHeader: View {
    let title: String
    var kicker: String? = nil
    var subtitle: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let kicker {
                Text(kicker).font(.ui(.footnote, .semibold)).foregroundStyle(Theme.accent)
            }
            Text(title)
                .font(.display(38, relativeTo: .largeTitle))
                .goldFill()
                .lineLimit(2)
                .minimumScaleFactor(0.7)
            if let subtitle {
                Text(subtitle).font(.ui(.subheadline)).foregroundStyle(Theme.muted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 18)
        .padding(.bottom, 6)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - Navigation bar

extension View {
    /// `.navbar`: the slim night-brown bar with a gold hairline and the title in gold Amiri.
    func siteNavigationBar() -> some View {
        self
            .toolbarBackground(Theme.rgb(0x2B1F0E), for: .navigationBar)
            .toolbarBackgroundVisibility(.visible, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
    }
}

enum SiteChrome {
    /// Fonts and colours for UIKit-drawn chrome (navigation titles, back buttons, segmented
    /// controls, alerts), so system parts read like the site too.
    @MainActor static func apply() {
        let gold = UIColor(rgb: 0xE3C36A)
        let title = UIFont(name: "Amiri-Bold", size: 20) ?? .boldSystemFont(ofSize: 18)
        let large = UIFont(name: "Amiri-Bold", size: 34) ?? .boldSystemFont(ofSize: 32)
        let ui = UIFont(name: "Cairo-Regular", size: 15) ?? .systemFont(ofSize: 15)

        let nav = UINavigationBarAppearance()
        nav.configureWithOpaqueBackground()
        nav.backgroundColor = UIColor(rgb: 0x2B1F0E)
        nav.shadowColor = UIColor(rgb: 0x8F6A22)
        nav.titleTextAttributes = [.font: title, .foregroundColor: gold]
        nav.largeTitleTextAttributes = [.font: large, .foregroundColor: gold]
        let button = UIBarButtonItemAppearance()
        button.normal.titleTextAttributes = [.font: ui, .foregroundColor: gold]
        nav.buttonAppearance = button
        nav.backButtonAppearance = button
        UINavigationBar.appearance().standardAppearance = nav
        UINavigationBar.appearance().scrollEdgeAppearance = nav
        UINavigationBar.appearance().compactAppearance = nav
        UINavigationBar.appearance().tintColor = gold

        UISegmentedControl.appearance().setTitleTextAttributes([.font: ui], for: .normal)
    }
}

// MARK: - Appearance

/// «الوضع»: follow the system, or keep morning / evening — the site's moon button.
enum Appearance: String, CaseIterable {
    case system, light, dark

    var scheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}
