//  ShakeToReport.swift — "Shake to report" (Settings › Help and feedback, also on both feedback forms).
//
//  Flow: user shakes → if the switch is on and no sheet is already showing, capture the current window
//  as a JPEG, light haptic, show `ShakeReportPrompt` (design 14e). From there: Report a bug (screenshot
//  attached) / Request a feature / Cancel. Default: ON. Stored in @AppStorage("shakeToReport").

import SwiftUI
import UIKit

extension UIWindow {
    // UIKit delivers shake as a motion event to the key window.
    open override func motionEnded(_ motion: UIEvent.EventSubtype, with event: UIEvent?) {
        super.motionEnded(motion, with: event)
        guard motion == .motionShake else { return }
        NotificationCenter.default.post(name: .deviceDidShake, object: self)
    }
}

extension Notification.Name { static let deviceDidShake = Notification.Name("GSDeviceDidShake") }

@Observable final class FeedbackCenter {
    enum Kind: String, Codable { case bug, feature }
    struct Draft: Identifiable { let id = UUID(); var kind: Kind; var screenshot: UIImage?; var screen: String; var via = "settings" }

    var prompt: Draft?        // shake prompt (14e)
    var form: Draft?          // the form (14b / 14c)
    var currentScreen = "today"   // set from each screen's .onAppear, sent with the report

    private var lastPrompt = Date.distantPast

    /// Settings rows call this: `feedback.open(.bug)` / `feedback.open(.feature)`.
    func open(_ kind: Kind) { form = Draft(kind: kind, screenshot: nil, screen: currentScreen) }

    func handleShake(enabled: Bool, window: UIWindow?) {
        guard enabled, prompt == nil, form == nil, Date().timeIntervalSince(lastPrompt) > 3 else { return }
        lastPrompt = Date()
        let shot = window.map { w in UIGraphicsImageRenderer(bounds: w.bounds).image { _ in w.drawHierarchy(in: w.bounds, afterScreenUpdates: false) } }
        prompt = Draft(kind: .bug, screenshot: shot, screen: currentScreen, via: "shake")
    }
}

/// Attach once at the root (RootView): `.modifier(ShakeToReport(center: feedback))`
struct ShakeToReport: ViewModifier {
    @Bindable var center: FeedbackCenter
    @AppStorage("shakeToReport") private var enabled = true

    func body(content: Content) -> some View {
        content
            .onReceive(NotificationCenter.default.publisher(for: .deviceDidShake)) { note in
                center.handleShake(enabled: enabled, window: note.object as? UIWindow)
            }
            .sheet(item: $center.prompt) { draft in
                ShakeReportPrompt(draft: draft) { kind in
                    center.prompt = nil
                    var d = draft; d.kind = kind
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { center.form = d }
                }
                .presentationDetents([.height(470)])
                .presentationCornerRadius(GS.Radius.sheet)
            }
            .fullScreenCover(item: $center.form) { draft in
                FeedbackForm(draft: draft) { center.form = nil }
            }
    }
}

/// Design 14e: "SPOTTED SOMETHING?"
struct ShakeReportPrompt: View {
    let draft: FeedbackCenter.Draft
    var choose: (FeedbackCenter.Kind) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 14) {
                Image(systemName: "iphone.radiowaves.left.and.right").font(.system(size: 34)).foregroundStyle(GS.Palette.turf)
                    .symbolEffect(.bounce, options: .repeat(2), value: draft.id)
                VStack(alignment: .leading, spacing: 2) {
                    Text("shake.title").font(GS.Font.display(28))            // SPOTTED SOMETHING?
                    Text("shake.subtitle").font(GS.Font.caption).foregroundStyle(GS.Palette.mute) // You shook your phone.
                }
            }
            HStack(spacing: 12) {
                if let img = draft.screenshot {
                    Image(uiImage: img).resizable().scaledToFill().frame(width: 46, height: 64)
                        .clipShape(RoundedRectangle(cornerRadius: 8)).overlay(RoundedRectangle(cornerRadius: 8).stroke(GS.Palette.ink, lineWidth: 1.5))
                }
                Text("shake.attached \(draft.screen)").font(.system(size: 13.5))   // This screen is attached…
            }
            .padding(10).frame(maxWidth: .infinity, alignment: .leading)
            .background(GS.Palette.chalk, in: RoundedRectangle(cornerRadius: GS.Radius.tile))
            Button("shake.reportBug") { choose(.bug) }.buttonStyle(GSButtonStyle())
            Button("shake.requestFeature") { choose(.feature) }
                .font(.system(size: 16, weight: .semibold)).frame(maxWidth: .infinity, minHeight: 50)
                .overlay(Capsule().stroke(GS.Palette.ink, lineWidth: 1.5)).foregroundStyle(GS.Palette.ink)
            Button("common.cancel") { dismiss() }.font(.system(size: 15, weight: .semibold)).foregroundStyle(GS.Palette.turf).frame(maxWidth: .infinity)
            Text("shake.turnOffHint").font(.system(size: 12)).foregroundStyle(GS.Palette.mute).frame(maxWidth: .infinity)
        }
        .padding(22)
    }
}
