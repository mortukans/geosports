//  FeedbackForm.swift — Report a bug (14b), Request a feature (14c), Sent (14d).
//  Opened from Settings › Help and feedback, or from the shake prompt (with the screenshot attached).

import SwiftUI
import PhotosUI

struct FeedbackForm: View {
    let draft: FeedbackCenter.Draft
    let center: FeedbackCenter
    var close: () -> Void

    @AppStorage("shakeToReport") private var shakeToReport = true
    @State private var area: String?
    @State private var text = ""
    @State private var screenshots: [UIImage] = []
    @State private var pick: PhotosPickerItem?
    @State private var includeDevice = true
    @State private var replyByEmail = false
    @State private var importance = 1            // 0 nice to have, 1 I'd play more, 2 must have
    @State private var sending = false
    @State private var ticket: String?
    @FocusState private var focused: Bool

    private var isBug: Bool { draft.kind == .bug }
    private var areas: [(String, String)] {
        isBug ? [("round", "fb.area.round"), ("reveal", "fb.area.reveal"), ("fullTime", "fb.area.fullTime"), ("table", "fb.area.table"),
                 ("archive", "fb.area.archive"), ("pro", "fb.area.pro"), ("other", "fb.area.other")]
              : [("gameplay", "fb.area.gameplay"), ("sports", "fb.area.sports"), ("stories", "fb.area.stories"), ("friends", "fb.area.friends"),
                 ("pro", "fb.area.pro"), ("other", "fb.area.other")]
    }
    private var canSend: Bool { text.trimmingCharacters(in: .whitespacesAndNewlines).count >= 10 && !sending }

    var body: some View {
        Group {
            if let ticket { sent(ticket) } else { form }
        }
        .background(GS.Palette.chalk.ignoresSafeArea())
        .onAppear {
            if let s = draft.screenshot { screenshots = [s] }
            area = draft.area
            if LaunchConfig.isUITest { text = L(isBug ? "fb.bug.placeholder" : "fb.feature.placeholder") }
        }
    }

    private var form: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    Button(action: close) {
                        Image(systemName: "chevron.left").font(.system(size: 18, weight: .bold)).foregroundStyle(GS.Palette.turf).frame(width: 36, height: 44)
                    }
                    .accessibilityLabel(Text("common.close"))
                    .accessibilityIdentifier("fb.close")
                    Text(verbatim: L(isBug ? "fb.bug.title" : "fb.feature.title")).font(GS.Font.display(40)).textCase(.uppercase)
                        .lineLimit(1).minimumScaleFactor(0.7)
                }
                Text(verbatim: L(isBug ? "fb.bug.intro" : "fb.feature.intro")).font(.system(size: 15.5)).foregroundStyle(GS.Palette.mute)
                GSLabel(L(isBug ? "fb.bug.where" : "fb.feature.about"), color: GS.Palette.ink)
                FlowLayout(spacing: 8) {
                    ForEach(areas, id: \.0) { a in
                        let on = area == a.0
                        Button { area = on ? nil : a.0 } label: {
                            Text(verbatim: L(a.1)).font(.system(size: 14.5, weight: .semibold)).padding(.horizontal, 13).frame(height: 38)
                                .foregroundStyle(on ? Color.white : GS.Palette.ink)
                                .background(on ? GS.Palette.ink : Color.white, in: Capsule())
                                .overlay(Capsule().stroke(on ? GS.Palette.ink : GS.Palette.line, lineWidth: 1.5))
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                .sensoryFeedback(.selection, trigger: area) { _, _ in Haptics.enabled }
                GSLabel(L(isBug ? "fb.bug.what" : "fb.feature.idea"), color: GS.Palette.ink)
                TextEditor(text: $text)
                    .focused($focused)
                    .font(.system(size: 16)).scrollContentBackground(.hidden)
                    .padding(10).frame(minHeight: 118)
                    .background(.white, in: RoundedRectangle(cornerRadius: GS.Radius.tile))
                    .overlay(RoundedRectangle(cornerRadius: GS.Radius.tile).stroke(GS.Palette.ink, lineWidth: 1.5))
                    .overlay(alignment: .topLeading) {
                        if text.isEmpty {
                            Text(verbatim: L(isBug ? "fb.bug.placeholder" : "fb.feature.placeholder")).font(.system(size: 16)).foregroundStyle(GS.Palette.mute.opacity(0.6))
                                .padding(.horizontal, 15).padding(.vertical, 18).allowsHitTesting(false)
                        }
                    }
                    .overlay(alignment: .bottomTrailing) {
                        Text(verbatim: "\(text.count)/1000").font(GS.Font.data).foregroundStyle(GS.Palette.mute).padding(8)
                    }
                    .onChange(of: text) { _, v in if v.count > 1000 { text = String(v.prefix(1000)) } }
                    .accessibilityIdentifier("fb.text")

                if isBug {
                    HStack(spacing: 8) {
                        ForEach(Array(screenshots.enumerated()), id: \.offset) { i, img in
                            Image(uiImage: img).resizable().scaledToFill().frame(width: 58, height: 82)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                                .overlay(RoundedRectangle(cornerRadius: 12).stroke(GS.Palette.ink, lineWidth: 1.5))
                                .overlay(alignment: .topTrailing) {
                                    Button { screenshots.remove(at: i) } label: { Image(systemName: "xmark.circle.fill").font(.system(size: 18)) }
                                        .tint(GS.Palette.ink).accessibilityLabel(Text("fb.removeScreenshot"))
                                }
                        }
                        if screenshots.count < 3 {
                            PhotosPicker(selection: $pick, matching: .images) {
                                Text("fb.addScreenshot").font(.system(size: 15, weight: .semibold)).frame(maxWidth: .infinity, minHeight: 82)
                                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(GS.Palette.mute, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])))
                            }
                            .tint(GS.Palette.ink)
                        }
                    }
                    .onChange(of: pick) { _, item in
                        guard let item else { return }
                        Task {
                            if let d = try? await item.loadTransferable(type: Data.self), let img = UIImage(data: d) { screenshots.append(Self.downscale(img)) }
                            pick = nil
                        }
                    }
                } else {
                    GSLabel(text: "fb.feature.importance", color: GS.Palette.ink)
                    Picker("fb.feature.importance", selection: $importance) {
                        Text("fb.importance.nice").tag(0); Text("fb.importance.more").tag(1); Text("fb.importance.must").tag(2)
                    }
                    .pickerStyle(.segmented)
                }

                VStack(spacing: 0) {
                    if isBug {
                        toggle("fb.deviceInfo", sub: DeviceInfo.summary, $includeDevice)
                    } else {
                        toggle("fb.feature.notify", sub: L("fb.offlineNote"), $replyByEmail)
                    }
                    Divider()
                    toggle("settings.shakeToReport", sub: L(isBug ? "fb.shake.sub" : "fb.feature.shake.sub"), $shakeToReport)
                }
                .gsCard(radius: GS.Radius.tile)

                Button { send() } label: {
                    if sending { DotLoader(color: .white).frame(height: 24) } else { Text(verbatim: L(isBug ? "fb.bug.send" : "fb.feature.send")) }
                }
                .buttonStyle(GSButtonStyle())
                .disabled(!canSend).opacity(canSend ? 1 : 0.45)
                .accessibilityIdentifier("fb.send")
                .padding(.top, 6)
            }
            .padding(GS.Space.screen)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private func toggle(_ title: LocalizedStringKey, sub: String, _ value: Binding<Bool>) -> some View {
        Toggle(isOn: value) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.system(size: 16, weight: .semibold)).foregroundStyle(GS.Palette.ink)
                Text(verbatim: sub).font(.system(size: 12.5)).foregroundStyle(GS.Palette.mute)
            }
        }
        .tint(GS.Palette.turf).padding(.horizontal, 14).padding(.vertical, 9)
    }

    private func sent(_ ticket: String) -> some View {
        VStack(spacing: 14) {
            Spacer()
            ZStack(alignment: .bottomLeading) {
                RingPulse(size: 30, color: GS.Palette.turf, delay: 0.5, scale: 3)
                MiniFlag(height: 92, pennant: CGSize(width: 60, height: 40), delay: 0.2, dropFrom: -70)
                    .overlay(alignment: .topLeading) {
                        // the tick draws itself in the pennant
                        TickDraw(delay: 0.75)
                    }
                    .offset(x: 12)
            }
            .frame(height: 110).padding(.bottom, 20)
            Text("fb.sent.title").font(GS.Font.display(46)).textCase(.uppercase).multilineTextAlignment(.center)
                .popIn(0.6, from: 0.6)
            Text("fb.sent.body").font(GS.Font.body).foregroundStyle(GS.Palette.mute).multilineTextAlignment(.center)
                .riseIn(0.8)
            Text(verbatim: L("fb.sent.ticket", ticket).uppercased()).font(GS.Font.data.weight(.bold)).padding(.horizontal, 10).padding(.vertical, 6)
                .background(.white, in: RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(GS.Palette.line, lineWidth: 1))
                .accessibilityIdentifier("fb.ticket")
            Spacer()
            Button("common.done", action: close).buttonStyle(GSButtonStyle(fill: GS.Palette.ink))
                .accessibilityIdentifier("fb.done")
        }
        .padding(GS.Space.screen)
        .sensoryFeedback(.success, trigger: ticket) { _, _ in Haptics.enabled }
    }

    private func send() {
        guard let submit = center.submit else { return }
        sending = true
        focused = false
        let submission = FeedbackSubmission(kind: draft.kind.rawValue, area: area, body: text.trimmingCharacters(in: .whitespacesAndNewlines),
                                            importance: isBug ? nil : importance, screen: draft.screen, via: draft.via, screenshots: screenshots,
                                            device: isBug && includeDevice ? DeviceInfo.payload : nil, wantsReply: replyByEmail)
        Task {
            try? await Task.sleep(for: .milliseconds(450))
            let t = submit(submission)
            sending = false
            withAnimation(.spring(response: 0.45, dampingFraction: 0.8)) { ticket = t }
        }
    }

    /// Longest side 1,600 px.
    static func downscale(_ image: UIImage) -> UIImage {
        let longest = max(image.size.width, image.size.height) * image.scale
        guard longest > 1600 else { return image }
        let k = 1600 / longest
        let size = CGSize(width: image.size.width * image.scale * k, height: image.size.height * image.scale * k)
        let format = UIGraphicsImageRendererFormat(); format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
    }
}

/// Minimal flow layout for chips.
struct FlowLayout: Layout {
    var spacing: CGFloat = 6
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let w = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0, widest: CGFloat = 0
        for s in subviews {
            let d = s.sizeThatFits(.unspecified)
            if x > 0 && x + d.width > w { x = 0; y += row + spacing; row = 0 }
            x += d.width + spacing; row = max(row, d.height); widest = max(widest, x - spacing)
        }
        return CGSize(width: w == .infinity ? widest : w, height: y + row)
    }
    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = b.minX, y = b.minY, row: CGFloat = 0
        for s in subviews {
            let d = s.sizeThatFits(.unspecified)
            if x > b.minX && x + d.width > b.maxX { x = b.minX; y += row + spacing; row = 0 }
            s.place(at: CGPoint(x: x, y: y), proposal: .unspecified)
            x += d.width + spacing; row = max(row, d.height)
        }
    }
}

@MainActor
/// The tick in the Sent flag's pennant, drawn in 0.3 s after a delay.
struct TickDraw: View {
    let delay: Double
    @State private var on = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        Path { p in p.move(to: CGPoint(x: 16, y: 19)); p.addLine(to: CGPoint(x: 24, y: 26)); p.addLine(to: CGPoint(x: 40, y: 10)) }
            .trim(from: 0, to: on || reduce ? 1 : 0)
            .stroke(GS.Palette.ink, style: StrokeStyle(lineWidth: 3.5, lineCap: .round, lineJoin: .round))
            .frame(width: 60, height: 40)
            .onAppear { withAnimation(.easeOut(duration: 0.3).delay(delay)) { on = true } }
    }
}

enum DeviceInfo {
    static var summary: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"
        return "v\(v) (\(b)) · iOS \(UIDevice.current.systemVersion) · \(UIDevice.current.model)"
    }
    static var payload: [String: String] {
        ["app": summary, "locale": Locale.current.identifier, "tz": TimeZone.current.identifier]
    }
}
