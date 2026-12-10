//  Theme.swift — GeoSports design system (brand book v1.0, light theme)
//  Every value here matches design/geosports-brand-and-screens.html.
//  iOS 17+. Add Archivo (variable, OFL) to the target and to Info.plist "Fonts provided by application".

import SwiftUI

// MARK: - Colour

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}

enum GS {
    enum Palette {
        static let pitchDeep = Color(hex: 0x0B7A3B)   // buttons, links (white text OK)
        static let pitch     = Color(hex: 0x12A150)   // fills, charts (never white text)
        static let pitchDark = Color(hex: 0x075C2B)   // pressed, button edge
        static let lime      = Color(hex: 0xC6F24E)   // highlight only; Pro CTA
        static let limeEdge  = Color(hex: 0x9BC72B)
        static let chalk     = Color(hex: 0xF6F8F3)   // app background
        static let surface   = Color.white            // cards, land
        static let mint      = Color(hex: 0xE3F1EA)   // sea, chips
        static let mint2     = Color(hex: 0xD6EADF)   // sea stripes
        static let ink       = Color(hex: 0x0F1F17)   // text, player pin
        static let mute      = Color(hex: 0x5C6B62)   // secondary text
        static let hairline  = Color(hex: 0xDDE5DC)   // borders
        static let gold      = Color(hex: 0xF2B01E)   // bullseye, Pro badge
        static let orange    = Color(hex: 0xF08A24)
        static let red       = Color(hex: 0xE5484D)
    }

    enum Radius { static let card: CGFloat = 20; static let button: CGFloat = 16; static let segment: CGFloat = 12; static let tile: CGFloat = 10 }
    enum Space  { static let xs: CGFloat = 4; static let s: CGFloat = 8; static let m: CGFloat = 12; static let l: CGFloat = 16; static let screen: CGFloat = 18; static let xl: CGFloat = 24 }

    // MARK: Type — Archivo (wide, heavy) for headlines and numbers; SF Pro for reading.

    enum Font {
        private static func archivo(_ size: CGFloat, relativeTo style: SwiftUI.Font.TextStyle) -> SwiftUI.Font {
            // "Archivo" variable font; width 118 is set with a font descriptor variation in ArchivoFont.swift
            // (see docs/03-tech-plan.md §2). Falls back to system heavy if the font is missing.
            SwiftUI.Font.custom("Archivo-ExtraBold", size: size, relativeTo: style)
        }
        static let display = archivo(34, relativeTo: .largeTitle)
        static let title   = archivo(26, relativeTo: .title)
        static let heading = archivo(22, relativeTo: .title2)
        static let score   = archivo(56, relativeTo: .largeTitle)
        static let button  = archivo(16, relativeTo: .headline)
        static let clue    = SwiftUI.Font.system(size: 17, weight: .semibold)
        static let body    = SwiftUI.Font.system(size: 16)
        static let caption = SwiftUI.Font.system(size: 13)
        static let label   = SwiftUI.Font.system(size: 11, weight: .medium, design: .monospaced) // uppercase, tracking 1.1
    }
}

// MARK: - Score tiers (one source of truth for colour, emoji and thresholds)

enum ScoreTier: CaseIterable {
    case bullseye, close, region, wrongRegion, milesOff

    init(score: Int) {
        switch score {
        case 950...:    self = .bullseye
        case 700..<950: self = .close
        case 400..<700: self = .region
        case 150..<400: self = .wrongRegion
        default:        self = .milesOff
        }
    }
    var color: Color {
        switch self {
        case .bullseye: GS.Palette.gold
        case .close: GS.Palette.pitch
        case .region: GS.Palette.lime
        case .wrongRegion: GS.Palette.orange
        case .milesOff: GS.Palette.red
        }
    }
    /// Text colour that passes contrast on `color`.
    var onColor: Color { self == .region || self == .bullseye ? GS.Palette.ink : .white }
    var emoji: String {
        switch self { case .bullseye: "🎯"; case .close: "🟩"; case .region: "🟨"; case .wrongRegion: "🟧"; case .milesOff: "🟥" }
    }
    var labelKey: LocalizedStringKey {
        switch self { case .bullseye: "tier.bullseye"; case .close: "tier.close"; case .region: "tier.region"; case .wrongRegion: "tier.wrongRegion"; case .milesOff: "tier.milesOff" }
    }
}

// MARK: - Components

/// Chunky button with a solid 4 pt bottom edge that collapses on press.
struct GSButtonStyle: ButtonStyle {
    enum Kind { case primary, secondary, pro }
    var kind: Kind = .primary
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        let (fill, edge, text): (Color, Color, Color) = switch kind {
        case .primary:   (GS.Palette.pitchDeep, GS.Palette.pitchDark, .white)
        case .secondary: (GS.Palette.surface, GS.Palette.hairline, GS.Palette.ink)
        case .pro:       (GS.Palette.lime, GS.Palette.limeEdge, GS.Palette.ink)
        }
        let down = configuration.isPressed
        configuration.label
            .font(GS.Font.button)
            .foregroundStyle(text)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(fill, in: RoundedRectangle(cornerRadius: GS.Radius.button, style: .continuous))
            .overlay {
                if kind == .secondary {
                    RoundedRectangle(cornerRadius: GS.Radius.button, style: .continuous).strokeBorder(GS.Palette.hairline, lineWidth: 1.5)
                }
            }
            .offset(y: down ? 4 : 0)
            .background(alignment: .bottom) {
                RoundedRectangle(cornerRadius: GS.Radius.button, style: .continuous).fill(edge).offset(y: 4)
            }
            .padding(.bottom, 4)
            .opacity(enabled ? 1 : 0.45)
            .animation(.spring(duration: 0.12), value: down)
            .sensoryFeedback(.impact(weight: .light), trigger: down) { _, new in new }
    }
}

extension ButtonStyle where Self == GSButtonStyle {
    static var gsPrimary: GSButtonStyle { .init(kind: .primary) }
    static var gsSecondary: GSButtonStyle { .init(kind: .secondary) }
    static var gsPro: GSButtonStyle { .init(kind: .pro) }
}

/// White card with hairline border.
struct GSCard<Content: View>: View {
    var padding: CGFloat = GS.Space.l
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(GS.Palette.surface, in: RoundedRectangle(cornerRadius: GS.Radius.card, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: GS.Radius.card, style: .continuous).strokeBorder(GS.Palette.hairline))
    }
}

struct GSChip: View {
    enum Kind { case mint, gold, ink }
    let text: String
    var kind: Kind = .mint
    var body: some View {
        let (bg, fg): (Color, Color) = switch kind {
        case .mint: (GS.Palette.mint, GS.Palette.pitchDark)
        case .gold: (Color(hex: 0xFDF1D2), Color(hex: 0x8A5E00))
        case .ink:  (GS.Palette.ink, .white)
        }
        Text(text).font(.system(size: 13, weight: .semibold)).foregroundStyle(fg)
            .padding(.horizontal, 12).frame(height: 30).background(bg, in: Capsule())
    }
}

/// Mono, uppercase, tracked label ("QUESTION 3 OF 5").
struct GSLabel: View {
    let text: String
    var color: Color = GS.Palette.mute
    var body: some View { Text(text.uppercased()).font(GS.Font.label).tracking(1.1).foregroundStyle(color) }
}

/// 34 pt rounded square showing a question's score in its tier colour.
struct TierSquare: View {
    let score: Int
    var body: some View {
        let tier = ScoreTier(score: score)
        Text(tier == .bullseye ? "🎯" : "\(score)")
            .font(.custom("Archivo-ExtraBold", size: 13)).monospacedDigit()
            .foregroundStyle(tier.onColor)
            .frame(width: 34, height: 34)
            .background(tier.color, in: RoundedRectangle(cornerRadius: GS.Radius.tile, style: .continuous))
            .accessibilityLabel(Text("\(score) points"))
    }
}

/// Five-segment progress bar for a round. done = green, current = ink, upcoming = hairline.
struct StepBar: View {
    let total: Int
    let current: Int       // 0-based index of the question on screen
    let currentDone: Bool  // true once the current question is revealed
    var body: some View {
        HStack(spacing: 5) {
            ForEach(0..<total, id: \.self) { i in
                Capsule().fill(i < current || (i == current && currentDone) ? GS.Palette.pitch : i == current ? GS.Palette.ink : GS.Palette.hairline)
                    .frame(height: 5)
            }
        }
        .accessibilityElement().accessibilityLabel(Text("Question \(current + 1) of \(total)"))
    }
}

/// The brand texture: vertical mowing stripes. Use behind green hero screens (Welcome, Paywall, share card).
struct PitchStripes: View {
    var stripe: CGFloat = 40
    var body: some View {
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(GS.Palette.pitchDeep))
            var x: CGFloat = stripe
            while x < size.width {
                ctx.fill(Path(CGRect(x: x, y: 0, width: stripe, height: size.height)), with: .color(Color(hex: 0x0E8444)))
                x += stripe * 2
            }
        }
        .ignoresSafeArea()
    }
}

/// The logo mark drawn in code (no asset needed). `onGreen` swaps to the white version.
struct GSMark: View {
    var onGreen = false
    var body: some View {
        Canvas { ctx, size in
            let s = min(size.width, size.height) / 64
            var pin = Path()
            pin.move(to: CGPoint(x: 32, y: 3))
            pin.addCurve(to: CGPoint(x: 7, y: 28), control1: CGPoint(x: 18.2, y: 3), control2: CGPoint(x: 7, y: 14.2))
            pin.addCurve(to: CGPoint(x: 32, y: 61), control1: CGPoint(x: 7, y: 46), control2: CGPoint(x: 32, y: 61))
            pin.addCurve(to: CGPoint(x: 57, y: 28), control1: CGPoint(x: 32, y: 61), control2: CGPoint(x: 57, y: 46))
            pin.addCurve(to: CGPoint(x: 32, y: 3), control1: CGPoint(x: 57, y: 14.2), control2: CGPoint(x: 45.8, y: 3))
            pin.closeSubpath()
            let t = CGAffineTransform(scaleX: s, y: s)
            let body = onGreen ? Color.white : GS.Palette.pitchDeep
            let line = onGreen ? GS.Palette.pitchDeep : Color.white
            ctx.fill(pin.applying(t), with: .color(body))
            ctx.clip(to: pin.applying(t))
            var marks = Path()
            marks.move(to: CGPoint(x: 0, y: 28)); marks.addLine(to: CGPoint(x: 64, y: 28))
            marks.addEllipse(in: CGRect(x: 19.5, y: 15.5, width: 25, height: 25))
            ctx.stroke(marks.applying(t), with: .color(line), lineWidth: 3.2 * s)
            ctx.fill(Path(ellipseIn: CGRect(x: 28.8, y: 24.8, width: 6.4, height: 6.4)).applying(t),
                     with: .color(onGreen ? GS.Palette.pitchDeep : GS.Palette.lime))
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

#Preview("Components") {
    VStack(spacing: 16) {
        HStack { GSMark().frame(width: 44); Text("GeoSports").font(GS.Font.title) }
        StepBar(total: 5, current: 2, currentDone: false)
        HStack { ForEach([985, 903, 610, 288, 41], id: \.self) { TierSquare(score: $0) } }
        HStack { GSChip(text: "🔥 12-day streak"); GSChip(text: "PRO", kind: .gold); GSChip(text: "204 km", kind: .ink) }
        GSCard { VStack(alignment: .leading) { GSLabel(text: "Yesterday"); Text("3,870").font(GS.Font.heading) } }
        Button("Confirm pin") {}.buttonStyle(.gsPrimary)
        Button("Share score") {}.buttonStyle(.gsSecondary)
        Button("Try 7 days free") {}.buttonStyle(.gsPro)
    }
    .padding(GS.Space.screen)
    .background(GS.Palette.chalk)
}
