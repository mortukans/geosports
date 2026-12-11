//  MapStylePicker.swift — board 14f. Settings › GAME › Map style.
//  Big live preview (flag planted in Paris, answer at London, chalk line) that cross-fades to the chosen style,
//  then three option cards: Atlas (default) · Paper · Pitch. Choosing one saves immediately; no Save button.

import SwiftUI

/// The row in Settings › GAME:   Map style          Atlas ›
struct MapStyleRow: View {
    @AppStorage("mapStyle") private var styleRaw = MapStyle.atlas.rawValue
    var body: some View {
        NavigationLink { MapStylePicker() } label: {
            LabeledContent("settings.mapStyle") { Text((MapStyle(rawValue: styleRaw) ?? .atlas).title) }
        }
    }
}

struct MapStylePicker: View {
    @AppStorage("mapStyle") private var styleRaw = MapStyle.atlas.rawValue
    private var current: MapStyle { MapStyle(rawValue: styleRaw) ?? .atlas }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Text("mapStyle.title").font(GS.Font.display(44))                       // MAP STYLE
                Text("mapStyle.intro").font(.system(size: 15)).foregroundStyle(GS.Palette.mute)

                // Preview: same AtlasMap the round uses, not interactive, so it always matches the real look.
                ZStack(alignment: .bottomLeading) {
                    StylePreviewMap().id(current)                                      // rebuild → cross-fade
                        .transition(.opacity)
                    Text(current.title).textCase(.uppercase).font(GS.Font.label).tracking(1.1)
                        .padding(.horizontal, 10).frame(height: 26).background(.white.opacity(0.92), in: Capsule()).padding(12)
                }
                .frame(height: 270)
                .clipShape(RoundedRectangle(cornerRadius: GS.Radius.card))
                .overlay(RoundedRectangle(cornerRadius: GS.Radius.card).stroke(GS.Palette.line))
                .padding(.top, 6)
                .animation(.easeInOut(duration: 0.35), value: current)
                .accessibilityElement().accessibilityLabel(Text("mapStyle.preview.a11y \(Text(current.title))"))

                ForEach(MapStyle.allCases) { style in
                    let on = style == current
                    Button { styleRaw = style.rawValue } label: {
                        HStack(spacing: 14) {
                            Image(style.preview).resizable().scaledToFill().frame(width: 64, height: 64)
                                .clipShape(RoundedRectangle(cornerRadius: 14))
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 8) {
                                    Text(style.title).textCase(.uppercase).font(GS.Font.display(24))
                                    if style == .atlas {
                                        Text("mapStyle.default").font(GS.Font.label).padding(.horizontal, 7).frame(height: 20)
                                            .background(GS.Palette.mint, in: Capsule()).foregroundStyle(GS.Palette.turf)
                                    }
                                }
                                Text(style.blurb).font(.system(size: 13.5)).foregroundStyle(GS.Palette.mute).multilineTextAlignment(.leading)
                            }
                            Spacer()
                            ZStack {
                                Circle().fill(on ? GS.Palette.floodlight : .white)
                                Circle().stroke(on ? GS.Palette.ink : GS.Palette.line, lineWidth: 2)
                                if on { Image(systemName: "checkmark").font(.system(size: 11, weight: .heavy)).foregroundStyle(GS.Palette.ink) }
                            }
                            .frame(width: 26, height: 26)
                        }
                        .padding(12)
                        .background(.white, in: RoundedRectangle(cornerRadius: 20))
                        .overlay(RoundedRectangle(cornerRadius: 20).stroke(on ? GS.Palette.ink : .clear, lineWidth: 2))
                        .scaleEffect(on ? 1 : 0.985)
                        .animation(.spring(response: 0.25, dampingFraction: 0.7), value: on)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? .isSelected : [])
                    .sensoryFeedback(.selection, trigger: on)
                }
                Text("mapStyle.footnote").font(.system(size: 12.5)).foregroundStyle(GS.Palette.mute).padding(.top, 6)
            }
            .padding(20)
        }
        .background(GS.Palette.chalk)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Europe at zoom 4 with a flag in Paris and the answer at London.
private struct StylePreviewMap: View {
    @State private var model = MapModel(camera: MapCamera(center: EqualEarth.project(.init(latitude: 49.5, longitude: 8)), scale: 4 * 181.8026))
    var body: some View {
        AtlasMap(model: model, interactive: false) { cam, size in
            let paris = cam.point(for: .init(latitude: 48.86, longitude: 2.35), in: size)
            let london = cam.point(for: .init(latitude: 51.51, longitude: -0.13), in: size)
            ZStack {
                ChalkLine(points: [paris, london])
                AnswerSpot().position(london)
                FlagPin(plantID: 1).position(x: paris.x + 18, y: paris.y - 22)
            }
        }
    }
}
