//  FeedbackForm.swift — Report a bug (14b), Request a feature (14c), Sent (14d).
//  Opened from Settings › Help and feedback, or from the shake prompt (with the screenshot attached).
//  Sends one row to Supabase via RPC `submit_feedback` (see docs/04-tech-plan.md §8). Never blocks the game.

import SwiftUI
import PhotosUI

struct FeedbackForm: View {
    let draft: FeedbackCenter.Draft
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
    @State private var error = false
    @FocusState private var focused: Bool

    private var isBug: Bool { draft.kind == .bug }
    private var areas: [LocalizedStringKey] {
        isBug ? ["fb.area.round", "fb.area.reveal", "fb.area.fullTime", "fb.area.table", "fb.area.archive", "fb.area.pro", "fb.area.other"]
              : ["fb.area.gameplay", "fb.area.sports", "fb.area.stories", "fb.area.friends", "fb.area.pro", "fb.area.other"]
    }
    private var canSend: Bool { text.trimmingCharacters(in: .whitespacesAndNewlines).count >= 10 && !sending }

    var body: some View {
        NavigationStack {
            Group {
                if let ticket { sent(ticket) } else { form }
            }
            .background(GS.Palette.chalk)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("common.close", action: close) }
            }
        }
        .onAppear { if let s = draft.screenshot { screenshots = [s] } }
    }

    private var form: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(isBug ? "fb.bug.title" : "fb.feature.title").font(GS.Font.display(38))      // REPORT A BUG / REQUEST A FEATURE
                Text(isBug ? "fb.bug.intro" : "fb.feature.intro").font(.system(size: 14.5)).foregroundStyle(GS.Palette.mute)
                GSLabel(text: isBug ? "fb.bug.where" : "fb.feature.about", color: GS.Palette.ink)
                FlowLayout(spacing: 6) {
                    ForEach(Array(areas.enumerated()), id: \.offset) { i, a in
                        let on = area == "\(i)"
                        Button { area = on ? nil : "\(i)" } label: {
                            Text(a).font(.system(size: 13.5, weight: .semibold)).padding(.horizontal, 12).frame(height: 34)
                                .foregroundStyle(on ? .white : GS.Palette.ink)
                                .background(on ? GS.Palette.ink : .white, in: Capsule())
                                .overlay(Capsule().stroke(on ? GS.Palette.ink : GS.Palette.line, lineWidth: 1.5))
                        }
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                GSLabel(text: isBug ? "fb.bug.what" : "fb.feature.idea", color: GS.Palette.ink)
                TextEditor(text: $text)
                    .focused($focused)
                    .font(.system(size: 15)).scrollContentBackground(.hidden)
                    .padding(10).frame(minHeight: 118)
                    .background(.white, in: RoundedRectangle(cornerRadius: GS.Radius.tile))
                    .overlay(RoundedRectangle(cornerRadius: GS.Radius.tile).stroke(GS.Palette.ink, lineWidth: 1.5))
                    .overlay(alignment: .bottomTrailing) {
                        Text("\(text.count)/1000").font(GS.Font.data).foregroundStyle(GS.Palette.mute).padding(8)
                    }
                    .onChange(of: text) { _, v in if v.count > 1000 { text = String(v.prefix(1000)) } }

                if isBug {
                    HStack(spacing: 8) {
                        ForEach(Array(screenshots.enumerated()), id: \.offset) { i, img in
                            Image(uiImage: img).resizable().scaledToFill().frame(width: 58, height: 82)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                                .overlay(alignment: .topTrailing) {
                                    Button { screenshots.remove(at: i) } label: { Image(systemName: "xmark.circle.fill").font(.system(size: 18)) }
                                        .tint(GS.Palette.ink).accessibilityLabel(Text("fb.removeScreenshot"))
                                }
                        }
                        if screenshots.count < 3 {
                            PhotosPicker(selection: $pick, matching: .screenshots) {
                                Text("fb.addScreenshot").font(.system(size: 14, weight: .semibold)).frame(maxWidth: .infinity, minHeight: 82)
                                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(GS.Palette.mute, style: .init(lineWidth: 1.5, dash: [5, 4])))
                            }
                            .tint(GS.Palette.ink)
                        }
                    }
                    .onChange(of: pick) { _, item in
                        Task { if let d = try? await item?.loadTransferable(type: Data.self), let img = UIImage(data: d) { screenshots.append(img) } }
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
                        toggle("fb.deviceInfo", sub: Text(DeviceInfo.summary), $includeDevice)
                        Divider()
                        toggle("fb.reply", sub: Text("fb.reply.sub"), $replyByEmail)
                    } else {
                        toggle("fb.feature.notify", sub: Text("fb.feature.notify.sub"), $replyByEmail)
                    }
                    Divider()
                    toggle("settings.shakeToReport", sub: Text(isBug ? "fb.shake.sub" : "fb.feature.shake.sub"), $shakeToReport)
                }
                .background(.white, in: RoundedRectangle(cornerRadius: GS.Radius.tile))

                if error { Text("fb.error").font(GS.Font.caption).foregroundStyle(GS.Palette.danger) }
            }
            .padding(GS.Space.screen)
        }
        .safeAreaInset(edge: .bottom) {
            Button { Task { await send() } } label: {
                if sending { ProgressView().tint(.white) } else { Text(isBug ? "fb.bug.send" : "fb.feature.send") }
            }
            .buttonStyle(GSButtonStyle())
            .disabled(!canSend).opacity(canSend ? 1 : 0.45)
            .padding(.horizontal, GS.Space.screen).padding(.bottom, 8)
        }
    }

    private func toggle(_ title: LocalizedStringKey, sub: Text, _ value: Binding<Bool>) -> some View {
        Toggle(isOn: value) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.system(size: 15, weight: .semibold))
                sub.font(.system(size: 12)).foregroundStyle(GS.Palette.mute)
            }
        }
        .tint(GS.Palette.turf).padding(.horizontal, 14).padding(.vertical, 9)
    }

    private func sent(_ ticket: String) -> some View {
        VStack(spacing: 14) {
            Spacer()
            FlagPin(plantID: 1, flutter: true).scaleEffect(1.6).padding(.bottom, 20)
            Text("fb.sent.title").font(GS.Font.display(46)).multilineTextAlignment(.center)   // THANKS. IT'S ON THE TEAM SHEET.
            Text("fb.sent.body").font(GS.Font.body).foregroundStyle(GS.Palette.mute).multilineTextAlignment(.center)
            Text(verbatim: "TICKET \(ticket)").font(GS.Font.data.weight(.bold)).padding(.horizontal, 10).padding(.vertical, 6)
                .background(.white, in: RoundedRectangle(cornerRadius: 10))
            Spacer()
            Button("common.done", action: close).buttonStyle(GSButtonStyle(fill: GS.Palette.ink))
        }
        .padding(GS.Space.screen)
        .sensoryFeedback(.success, trigger: ticket)
    }

    private func send() async {
        sending = true; error = false
        defer { sending = false }
        do {
            ticket = try await FeedbackAPI.submit(kind: draft.kind, area: area, text: text, importance: isBug ? nil : importance,
                                                  screen: draft.screen, via: draft.via, screenshots: screenshots,
                                                  device: includeDevice ? DeviceInfo.payload : nil, wantsReply: replyByEmail)
        } catch { self.error = true }
    }
}

/// Minimal flow layout for the area chips.
struct FlowLayout: Layout {
    var spacing: CGFloat = 6
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let w = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0
        for s in subviews { let d = s.sizeThatFits(.unspecified); if x + d.width > w { x = 0; y += row + spacing; row = 0 }; x += d.width + spacing; row = max(row, d.height) }
        return CGSize(width: w == .infinity ? x : w, height: y + row)
    }
    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = b.minX, y = b.minY, row: CGFloat = 0
        for s in subviews { let d = s.sizeThatFits(.unspecified); if x + d.width > b.maxX { x = b.minX; y += row + spacing; row = 0 }; s.place(at: CGPoint(x: x, y: y), proposal: .unspecified); x += d.width + spacing; row = max(row, d.height) }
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

/// Wire to the Supabase client: upload screenshots to storage bucket `feedback/` (JPEG 0.7, max 3),
/// then call RPC submit_feedback(p_kind, p_area, p_body, p_importance, p_screen, p_via, p_image_paths, p_device, p_wants_reply) → ticket "GS-0417".
enum FeedbackAPI {
    static func submit(kind: FeedbackCenter.Kind, area: String?, text: String, importance: Int?, screen: String, via: String,
                       screenshots: [UIImage], device: [String: String]?, wantsReply: Bool) async throws -> String {
        // TODO(dev): implement with SupabaseClient. Return the ticket code from the RPC.
        try await Task.sleep(for: .milliseconds(600))
        return "GS-0000"
    }
}
