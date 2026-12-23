//  Theme.swift — GeoSports design system v1.0 (light).
//  Every value matches the "GeoSports — brand and app" design canvas (brand book B1–B4).
//  iOS 17+. Add fonts/BigShouldersDisplay-*.ttf to the target and list them in Info.plist
//  under "Fonts provided by application" (UIAppFonts).

import SwiftUI

// MARK: - Colour

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: alpha)
    }
}

enum GS {
    enum Palette {
        static let chalk       = Color(hex: 0xF3F5EE) // app background, the sea on the map
        static let paper       = Color.white          // cards, sheets, story page
        static let turf        = Color(hex: 0x0C6B37) // brand, primary buttons, land dots. White text OK (6.4:1)
        static let turfPressed = Color(hex: 0x085229)
        static let pitch       = Color(hex: 0x1E9A52) // On target tier, charts. Fills only
        static let floodlight  = Color(hex: 0xD7FF3F) // the player's colour: flag, new bests, Season Ticket. Ink text only
        static let ink         = Color(hex: 0x0A1A10) // text, scoreboard, flag pole
        static let mute        = Color(hex: 0x55645A) // secondary text (5.6:1 on chalk)
        static let mint        = Color(hex: 0xE4EFE2) // chips, segmented control track
        static let line        = Color(hex: 0xD8E0D3) // borders
        static let hairline    = Color(hex: 0xEDF1E9) // row separators
        static let gold        = Color(hex: 0xF5B400) // Top bins, Save badge
        static let orange      = Color(hex: 0xFF8A3D) // Wide
        static let red         = Color(hex: 0xE5484D) // Row Z
        static let danger      = Color(hex: 0xB4232A) // destructive text
        static let seaDot      = Color(hex: 0x0C6B37, alpha: 0.12)
    }

    enum Radius {
        static let sheet: CGFloat = 32
        static let card: CGFloat = 24
        static let tile: CGFloat = 16
        static let chip: CGFloat = 12
        static let button: CGFloat = 29   // 58 pt tall capsule
    }

    enum Space {
        static let xs: CGFloat = 4, s: CGFloat = 8, m: CGFloat = 12, l: CGFloat = 16, screen: CGFloat = 16, xl: CGFloat = 24
    }

    // MARK: Type — Big Shoulders Display for scoreboard and headlines, SF Pro for reading, SF Mono for data.

    enum Font {
        static func display(_ size: CGFloat, _ weight: DisplayWeight = .black, relativeTo style: SwiftUI.Font.TextStyle = .largeTitle) -> SwiftUI.Font {
            .custom(weight.postScriptName, size: size, relativeTo: style)
        }
        enum DisplayWeight { case bold, extraBold, black
            var postScriptName: String {
                switch self {
                case .bold: "BigShouldersDisplay-Bold"
                case .extraBold: "BigShouldersDisplay-ExtraBold"
                case .black: "BigShouldersDisplay-Black"
                }
            }
        }
        static let scoreboard = display(88, relativeTo: .largeTitle)   // 4,215
        static let hero       = display(56, relativeTo: .largeTitle)   // TABLE, ARCHIVE
        static let title      = display(36, relativeTo: .title)        // story title
        static let button     = display(24, relativeTo: .headline)     // LOCK IT IN (tracking 0.05 em)
        static let tier       = display(20, relativeTo: .headline)     // ON TARGET banner
        static let clue       = SwiftUI.Font.system(size: 20, weight: .semibold)
        static let body       = SwiftUI.Font.system(size: 17)
        static let callout    = SwiftUI.Font.system(size: 15, weight: .medium)
        static let caption    = SwiftUI.Font.system(size: 13)
        static let data       = SwiftUI.Font.system(size: 13, weight: .medium, design: .monospaced)
        static let label      = SwiftUI.Font.system(size: 11, weight: .bold, design: .monospaced) // UPPERCASE, tracking 1.3
    }
}

// MARK: - Score tiers: one source of truth for name, colour, thresholds and share glyph

enum ScoreTier: CaseIterable {
    case topBins, onTarget, offThePost, wide, rowZ

    init(score: Int) {
        switch score {
        case 950...:    self = .topBins
        case 700..<950: self = .onTarget
        case 400..<700: self = .offThePost
        case 150..<400: self = .wide
        default:        self = .rowZ
        }
    }

    var name: String {
        switch self {
        case .topBins: L("tier.topBins")
        case .onTarget: L("tier.onTarget")
        case .offThePost: L("tier.offThePost")
        case .wide: L("tier.wide")
        case .rowZ: L("tier.rowZ")
        }
    }
    var title: LocalizedStringKey {
        switch self {
        case .topBins: "tier.topBins"        // TOP BINS
        case .onTarget: "tier.onTarget"      // ON TARGET
        case .offThePost: "tier.offThePost"  // OFF THE POST
        case .wide: "tier.wide"              // WIDE
        case .rowZ: "tier.rowZ"              // ROW Z
        }
    }
    var fill: Color {
        switch self {
        case .topBins: GS.Palette.gold
        case .onTarget: GS.Palette.pitch
        case .offThePost: GS.Palette.floodlight
        case .wide: GS.Palette.orange
        case .rowZ: GS.Palette.red
        }
    }
    var text: Color {
        switch self {
        case .onTarget, .rowZ: .white
        default: GS.Palette.ink
        }
    }
    /// Spoiler-free share text glyph.
    var shareGlyph: String {
        switch self {
        case .topBins: "🎯"
        case .onTarget: "🟩"
        case .offThePost: "🟨"
        case .wide: "🟧"
        case .rowZ: "🟥"
        }
    }
}

// MARK: - Shared components

/// Primary capsule button: Big Shoulders 24, 58 pt tall. Press = scale 0.97 + Turf Pressed.
struct GSButtonStyle: ButtonStyle {
    var fill: Color = GS.Palette.turf
    var text: Color = .white
    var size: CGFloat = 24
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(GS.Font.display(size, relativeTo: .headline))
            .lineLimit(1).minimumScaleFactor(0.7)
            .tracking(1.2)
            .textCase(.uppercase)
            .frame(maxWidth: .infinity, minHeight: 58)
            .foregroundStyle(text)
            .background(Capsule().fill(configuration.isPressed && fill == GS.Palette.turf ? GS.Palette.turfPressed : fill))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

/// Mono uppercase label, e.g. "CLUE 1 OF 5 · FOOTBALL".
struct GSLabel: View {
    private let content: Text
    var color: Color
    init(text: LocalizedStringKey, color: Color = GS.Palette.turf) { content = Text(text); self.color = color }
    init(_ verbatim: String, color: Color = GS.Palette.turf) { content = Text(verbatim: verbatim); self.color = color }
    var body: some View {
        content.font(GS.Font.label).tracking(1.3).textCase(.uppercase).foregroundStyle(color)
    }
}

/// Decorative dot texture (chalk + 6.5 pt grid at 12% Turf) for onboarding pages. Not the map: see AtlasMap.
struct SeaDots: View {
    var body: some View {
        Canvas { ctx, size in
            let step: CGFloat = 6.5
            var y = step / 2
            while y < size.height {
                var x = step / 2
                while x < size.width {
                    ctx.fill(Path(ellipseIn: CGRect(x: x - 1.2, y: y - 1.2, width: 2.4, height: 2.4)), with: .color(GS.Palette.seaDot))
                    x += step
                }
                y += step
            }
        }
        .background(GS.Palette.chalk)
        .accessibilityHidden(true)
    }
}

/// Broadcast lower-third: tier name on a slanted colour block + black data block. Enters with a left-to-right wipe.
struct TierBanner: View {
    let tier: ScoreTier
    let data: String          // e.g. "204 KM OFF"
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: -12) {
            Text(tier.title)
                .font(GS.Font.tier).tracking(0.8).textCase(.uppercase)
                .foregroundStyle(tier.text)
                .padding(.leading, 12).padding(.trailing, 20)
                .frame(height: 34)
                .background(tier.fill)
                .clipShape(SlantedRight())
            Text(data)
                .font(GS.Font.data.weight(.bold)).textCase(.uppercase)
                .foregroundStyle(.white)
                .padding(.leading, 24).padding(.trailing, 14)
                .frame(height: 34)
                .background(GS.Palette.ink)
                .clipShape(SlantedLeft())
        }
        .mask(alignment: .leading) {
            Rectangle().frame(maxWidth: shown || reduceMotion ? .infinity : 0)
        }
        .onAppear { withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.45).delay(0.15)) { shown = true } }
        .accessibilityElement(children: .combine)
    }

    struct SlantedRight: Shape {
        func path(in r: CGRect) -> Path { Path { p in p.move(to: .zero); p.addLine(to: CGPoint(x: r.maxX, y: 0)); p.addLine(to: CGPoint(x: r.maxX - 12, y: r.maxY)); p.addLine(to: CGPoint(x: 0, y: r.maxY)); p.closeSubpath() } }
    }
    struct SlantedLeft: Shape {
        func path(in r: CGRect) -> Path { Path { p in p.move(to: CGPoint(x: 12, y: 0)); p.addLine(to: CGPoint(x: r.maxX, y: 0)); p.addLine(to: CGPoint(x: r.maxX, y: r.maxY)); p.addLine(to: CGPoint(x: 0, y: r.maxY)); p.closeSubpath() } }
    }
}

// MARK: - Strings

/// Localised string with optional format arguments: L("today.run", 13) → "13-day run".
func L(_ key: String, _ args: CVarArg...) -> String {
    let format = NSLocalizedString(key, comment: "")
    return args.isEmpty ? format : String(format: format, locale: Locale.current, arguments: args)
}

extension Int {
    /// 4215 → "4,215"
    var grouped: String { formatted(.number.grouping(.automatic).locale(Locale(identifier: "en_US"))) }
}

enum Haptics {
    static var enabled: Bool { UserDefaults.standard.object(forKey: "haptics") as? Bool ?? true }
}

// MARK: - Small shared pieces

/// Diagonal mowing stripes for Turf cards.
struct TurfStripes: View {
    var color: Color = GS.Palette.turf
    var body: some View {
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(color))
            let w: CGFloat = 34
            var x = -size.height
            while x < size.width {
                var p = Path()
                p.move(to: CGPoint(x: x, y: size.height)); p.addLine(to: CGPoint(x: x + size.height * 0.55, y: 0))
                p.addLine(to: CGPoint(x: x + size.height * 0.55 + w, y: 0)); p.addLine(to: CGPoint(x: x + w, y: size.height)); p.closeSubpath()
                ctx.fill(p, with: .color(.white.opacity(0.05)))
                x += w * 2
            }
        }
        .accessibilityHidden(true)
    }
}

/// Loading: dots rippling outward from the centre. No spinners.
struct DotLoader: View {
    var color: Color = GS.Palette.turf
    var body: some View {
        TimelineView(.animation) { t in
            let time = t.date.timeIntervalSinceReferenceDate
            HStack(spacing: 6) {
                ForEach(0..<5, id: \.self) { i in
                    let d = abs(Double(i) - 2)
                    let p = (time - d * 0.15).truncatingRemainder(dividingBy: 1.2) / 1.2
                    Circle().fill(color).frame(width: 8, height: 8).opacity(0.12 + 0.48 * sin(max(0, p) * .pi))
                }
            }
        }
        .accessibilityLabel(Text("common.loading"))
    }
}

/// Small rounded square in a tier colour (share tiles, yesterday card).
struct TierTile: View {
    let tier: ScoreTier
    var size: CGFloat = 20
    var body: some View { RoundedRectangle(cornerRadius: size * 0.28).fill(tier.fill).frame(width: size, height: size) }
}

/// The run chip: tally marks + "13-day run".
struct RunChipView: View {
    let days: Int
    var lime = false
    /// When set, the number flips from `from` to `days` after `flipDelay` (Full time), with a success haptic.
    var from: Int? = nil
    var flipDelay: Double = 1.6
    @State private var shown: Int?
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        HStack(spacing: 7) {
            TallyMark(draw: from != nil, delay: flipDelay)
            Text(verbatim: L("today.run", shown ?? days)).font(.system(size: 14, weight: .bold))
                .contentTransition(.numericText(value: Double(shown ?? days)))
        }
        .foregroundStyle(GS.Palette.ink)
        .padding(.horizontal, 12).frame(height: 34)
        .background(lime ? GS.Palette.floodlight : .white, in: Capsule())
        .overlay(Capsule().stroke(lime ? .clear : GS.Palette.line, lineWidth: 1))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(verbatim: L("today.run", days)))
        .sensoryFeedback(.success, trigger: shown) { old, new in old != nil && new == days && from != nil && Haptics.enabled }
        .task(id: days) {
            guard let from, from != days, !reduce else { shown = nil; return }
            shown = from
            try? await Task.sleep(for: .seconds(flipDelay))
            withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) { shown = days }
        }
    }
}

enum SportIcon {
    static func symbol(_ sport: String) -> String {
        switch sport {
        case "Football": "soccerball"
        case "Tennis": "tennisball"
        case "Athletics": "figure.run"
        case "Olympics": "medal"
        case "Boxing": "figure.boxing"
        case "Formula 1": "flag.checkered"
        case "Cycling": "bicycle"
        case "Cricket": "cricket.ball"
        case "Rugby": "figure.rugby"
        case "Basketball": "basketball"
        case "Golf": "figure.golf"
        case "Winter sports": "snowflake"
        case "Ice hockey": "hockey.puck"
        case "Swimming": "figure.pool.swim"
        case "Baseball": "baseball"
        case "Motorsport": "flag.checkered.2.crossed"
        default: "sportscourt"
        }
    }
}

struct CardBackground: ViewModifier {
    var radius: CGFloat = GS.Radius.card
    func body(content: Content) -> some View {
        content.background(GS.Palette.paper, in: RoundedRectangle(cornerRadius: radius))
            .overlay(RoundedRectangle(cornerRadius: radius).stroke(GS.Palette.line, lineWidth: 1))
    }
}
extension View {
    func gsCard(radius: CGFloat = GS.Radius.card) -> some View { modifier(CardBackground(radius: radius)) }
    /// Floating shadow used by the tab bar, round card and bottom sheet.
    /// Composited first: otherwise every text inside the card gets the shadow too.
    func gsFloat() -> some View { compositingGroup().shadow(color: GS.Palette.ink.opacity(0.12), radius: 15, y: 10) }
}
