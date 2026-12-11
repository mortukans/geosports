//  MapStylePicker.swift — board 14f. Settings › GAME › Map style.
//  A big live preview (flag planted in Paris, answer at London, chalk line) that cross-fades to the chosen style,
//  then three cards: Atlas (default) · Paper · Pitch. Choosing one saves at once; no Save button.

import SwiftUI

struct MapStylePicker: View {
    @AppStorage("mapStyle") private var styleRaw = MapStyle.atlas.rawValue
    @Environment(\.dismiss) private var dismiss
    @Environment(AppState.self) private var app
    private var current: MapStyle { MapStyle(rawValue: styleRaw) ?? .atlas }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Button { dismiss() } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "chevron.left").font(.system(size: 16, weight: .bold))
                        Text("settings.title").font(.system(size: 16, weight: .semibold))
                    }
                    .foregroundStyle(GS.Palette.turf).frame(height: 44)
                }
                .accessibilityIdentifier("mapStyle.back")
                Text("mapStyle.title").font(GS.Font.display(44)).textCase(.uppercase)
                    .accessibilityAddTraits(.isHeader)
                Text("mapStyle.intro").font(.system(size: 15)).foregroundStyle(GS.Palette.mute)

                // The same AtlasMap the round uses, not interactive, so it always matches the real look.
                ZStack(alignment: .bottomLeading) {
                    StylePreviewMap()
                        .id(current)                                   // rebuild → cross-fade
                        .transition(.opacity)
                    Text(verbatim: L(current.titleKey)).textCase(.uppercase).font(GS.Font.label).tracking(1.1).foregroundStyle(GS.Palette.ink)
                        .padding(.horizontal, 10).frame(height: 26).background(.white.opacity(0.92), in: Capsule()).padding(12)
                }
                .frame(height: 270)
                .clipShape(RoundedRectangle(cornerRadius: GS.Radius.card))
                .overlay(RoundedRectangle(cornerRadius: GS.Radius.card).stroke(GS.Palette.line))
                .padding(.top, 6)
                .animation(.easeInOut(duration: 0.35), value: current)
                .accessibilityElement()
                .accessibilityLabel(Text(verbatim: L("mapStyle.preview.a11y", L(current.titleKey))))

                ForEach(Array(MapStyle.allCases.enumerated()), id: \.element) { i, style in
                    card(style).riseIn(0.1 + Double(i) * 0.06, distance: 10, duration: 0.35)
                }
                Text("mapStyle.footnote").font(.system(size: 12.5)).foregroundStyle(GS.Palette.mute).padding(.top, 6)
            }
            .padding(.horizontal, 20).padding(.top, 4)
            .tabBarClearance()
        }
        .background(GS.Palette.chalk)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { app.feedback.currentScreen = "settings" }
        .sensoryFeedback(.selection, trigger: styleRaw) { _, _ in Haptics.enabled }
    }

    private func card(_ style: MapStyle) -> some View {
        let on = style == current
        return Button { styleRaw = style.rawValue } label: {
            HStack(spacing: 14) {
                Image(style.preview).resizable().scaledToFill().frame(width: 64, height: 64)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text(verbatim: L(style.titleKey)).textCase(.uppercase).font(GS.Font.display(24)).foregroundStyle(GS.Palette.ink)
                        if style == .atlas {
                            Text("mapStyle.default").font(GS.Font.label).textCase(.uppercase).padding(.horizontal, 7).frame(height: 20)
                                .background(GS.Palette.mint, in: Capsule()).foregroundStyle(GS.Palette.turf)
                        }
                    }
                    Text(verbatim: L(style.blurbKey)).font(.system(size: 13.5)).foregroundStyle(GS.Palette.mute).multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 4)
                ZStack {
                    Circle().fill(on ? GS.Palette.floodlight : Color.white)
                    Circle().stroke(on ? GS.Palette.ink : GS.Palette.line, lineWidth: 2)
                    if on { Image(systemName: "checkmark").font(.system(size: 11, weight: .heavy)).foregroundStyle(GS.Palette.ink) }
                }
                .frame(width: 26, height: 26)
            }
            .padding(12)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(on ? GS.Palette.ink : Color.clear, lineWidth: 2))
            .scaleEffect(on ? 1 : 0.985)
            .animation(Curve.snap, value: on)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier("mapStyle.\(style.rawValue)")
    }
}

/// Europe at zoom 4 with a flag in Paris and the answer at London.
private struct StylePreviewMap: View {
    @State private var model = MapModel(camera: MapCamera(center: EqualEarth.project(.init(latitude: 51.5, longitude: 6)), scale: 4 * 181.8026))
    var body: some View {
        AtlasMap(model: model, interactive: false, showLabels: true) { cam, size in
            let paris = cam.point(for: .init(latitude: 48.86, longitude: 2.35), in: size)
            let london = cam.point(for: .init(latitude: 51.51, longitude: -0.13), in: size)
            ZStack {
                ChalkLine(points: [paris, london])
                AnswerSpot().position(london)
                FlagPin(plantID: 1, flutter: !LaunchConfig.isUITest).position(x: paris.x + 20, y: paris.y - 20)
            }
        }
        .allowsHitTesting(false)
    }
}
