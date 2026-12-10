//  ShakeToReport.swift — "Shake to report" (Settings › Help and feedback, also on both feedback forms).
//
//  Flow: the player shakes → if the switch is on and no sheet is already showing, capture the current window,
//  then show `ShakeReportPrompt` (board 14e). From there: Report a bug (screenshot attached) / Request a feature /
//  Cancel. Default: ON. Stored in @AppStorage("shakeToReport").

import SwiftUI
import UIKit
import Observation

extension UIWindow {
    // UIKit delivers shake as a motion event to the key window.
    open override func motionEnded(_ motion: UIEvent.EventSubtype, with event: UIEvent?) {
        super.motionEnded(motion, with: event)
        guard motion == .motionShake else { return }
        NotificationCenter.default.post(name: .deviceDidShake, object: self)
    }
}

extension Notification.Name { static let deviceDidShake = Notification.Name("GSDeviceDidShake") }

@MainActor @Observable final class FeedbackCenter {
    enum Kind: String, Codable { case bug, feature }
    struct Draft: Identifiable {
        let id = UUID()
        var kind: Kind
        var screenshot: UIImage?
        var screen: String
        var via = "settings"
        var area: String?
    }

    var prompt: Draft?            // shake prompt (14e)
    var form: Draft?              // the form (14b / 14c)
    var currentScreen = "today"   // set from each screen's .onAppear, sent with the report
    /// Which host presents: 0 = the tabs, 1 = a round cover on top of them.
    var level = 0
    /// Set by AppState so the forms can save to the in-app database.
    @ObservationIgnored var submit: (@MainActor (FeedbackSubmission) -> String)?

    /// Set by AppState: shows a toast.
    @ObservationIgnored var notice: (@MainActor (String) -> Void)?

    @ObservationIgnored private var lastPrompt = Date.distantPast

    /// Settings rows call this: `feedback.open(.bug)` / `feedback.open(.feature)`.
    func open(_ kind: Kind, area: String? = nil) {
        form = Draft(kind: kind, screenshot: nil, screen: currentScreen, area: area)
    }

    func handleShake(enabled: Bool, window: UIWindow?) {
        guard enabled, prompt == nil, form == nil, Date().timeIntervalSince(lastPrompt) > 3 else { return }
        lastPrompt = Date()
        let shot = window.map { w in UIGraphicsImageRenderer(bounds: w.bounds).image { _ in w.drawHierarchy(in: w.bounds, afterScreenUpdates: false) } }
        prompt = Draft(kind: .bug, screenshot: shot, screen: currentScreen, via: "shake")
    }

    /// Screenshot tests: show the prompt without a shake.
    func testPrompt() { prompt = Draft(kind: .bug, screenshot: nil, screen: currentScreen, via: "shake") }

    nonisolated static func areaForScreen(_ screen: String) -> String {
        switch screen {
        case "round": "round"
        case "story", "reveal": "reveal"
        case "fullTime": "fullTime"
        case "table": "table"
        case "archive": "archive"
        case "pro": "pro"
        default: "other"
        }
    }
}

struct FeedbackSubmission {
    var kind: String
    var area: String?
    var body: String
    var importance: Int?
    var screen: String
    var via: String
    var screenshots: [UIImage]
    var device: [String: String]?
    var wantsReply: Bool
}

/// Presents the shake prompt and the feedback form. Attach once per presentation level.
struct FeedbackHost: ViewModifier {
    @Bindable var center: FeedbackCenter
    let level: Int
    @AppStorage("shakeToReport") private var enabled = true

    func body(content: Content) -> some View {
        content
            .onReceive(NotificationCenter.default.publisher(for: .deviceDidShake)) { note in
                guard center.level == level else { return }
                center.handleShake(enabled: enabled, window: note.object as? UIWindow)
            }
            .sheet(item: Binding(get: { center.level == level ? center.prompt : nil }, set: { center.prompt = $0 })) { draft in
                ShakeReportPrompt(draft: draft) { kind in
                    center.prompt = nil
                    var d = draft; d.kind = kind
                    if kind == .bug { d.area = FeedbackCenter.areaForScreen(draft.screen) }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { center.form = d }
                } turnOff: {
                    enabled = false
                    center.prompt = nil
                    center.notice?(L("shake.toast"))
                }
                .presentationDetents([.height(440)])
                .presentationCornerRadius(GS.Radius.sheet)
            }
            .fullScreenCover(item: Binding(get: { center.level == level ? center.form : nil }, set: { center.form = $0 })) { draft in
                FeedbackForm(draft: draft, center: center) { center.form = nil }
            }
    }
}

extension View {
    func feedbackHost(_ center: FeedbackCenter, level: Int) -> some View { modifier(FeedbackHost(center: center, level: level)) }
}

/// Board 14e: "SPOTTED SOMETHING?"
struct ShakeReportPrompt: View {
    let draft: FeedbackCenter.Draft
    var choose: (FeedbackCenter.Kind) -> Void
    var turnOff: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                Image(systemName: "iphone.radiowaves.left.and.right").font(.system(size: 34)).foregroundStyle(GS.Palette.turf)
                    .keyframeAnimator(initialValue: 0.0, trigger: draft.id) { v, a in v.rotationEffect(.degrees(a)) } keyframes: { _ in
                        // canvas "shake": −14° 12° −10° 8° −4° 0°, 0.9 s, twice
                        KeyframeTrack {
                            CubicKeyframe(-14, duration: 0.14); CubicKeyframe(12, duration: 0.14); CubicKeyframe(-10, duration: 0.14)
                            CubicKeyframe(8, duration: 0.14); CubicKeyframe(-4, duration: 0.14); CubicKeyframe(0, duration: 0.2)
                            CubicKeyframe(-14, duration: 0.14); CubicKeyframe(12, duration: 0.14); CubicKeyframe(-10, duration: 0.14)
                            CubicKeyframe(8, duration: 0.14); CubicKeyframe(-4, duration: 0.14); CubicKeyframe(0, duration: 0.2)
                        }
                    }
                VStack(alignment: .leading, spacing: 2) {
                    Text("shake.title").font(GS.Font.display(28)).textCase(.uppercase)
                    Text("shake.sub").font(GS.Font.caption).foregroundStyle(GS.Palette.mute)
                }
            }
            if let img = draft.screenshot {
                HStack(spacing: 12) {
                    Image(uiImage: img).resizable().scaledToFill().frame(width: 46, height: 64)
                        .clipShape(RoundedRectangle(cornerRadius: 8)).overlay(RoundedRectangle(cornerRadius: 8).stroke(GS.Palette.ink, lineWidth: 1.5))
                    Text("shake.attached").font(.system(size: 13.5))
                }
                .padding(10).frame(maxWidth: .infinity, alignment: .leading)
                .background(GS.Palette.chalk, in: RoundedRectangle(cornerRadius: GS.Radius.tile))
            }
            Button("shake.bug") { choose(.bug) }.buttonStyle(GSButtonStyle())
                .accessibilityIdentifier("shake.bug")
            Button { choose(.feature) } label: {
                Text("shake.feature").font(.system(size: 16, weight: .semibold)).frame(maxWidth: .infinity, minHeight: 50)
                    .overlay(Capsule().stroke(GS.Palette.ink, lineWidth: 1.5)).foregroundStyle(GS.Palette.ink)
            }
            Button("common.cancel") { dismiss() }.font(.system(size: 15, weight: .semibold)).tint(GS.Palette.turf).frame(maxWidth: .infinity)
            Button("shake.turnOff", action: turnOff).font(.system(size: 12)).tint(GS.Palette.mute).frame(maxWidth: .infinity)
            Spacer(minLength: 0)
        }
        .padding(22).padding(.top, 8)
        .sensoryFeedback(.impact(weight: .medium), trigger: draft.id) { _, _ in Haptics.enabled }
    }
}
