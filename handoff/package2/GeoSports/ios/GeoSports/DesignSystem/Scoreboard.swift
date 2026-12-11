//  Scoreboard.swift — split-flap score tiles (Reveal: 0…1000, Full time: 0…5,000).
//  Counts up from 0 over 900 ms (ease-out), then each digit lands with a flip, 80 ms apart,
//  and a medium haptic on the last one. Reduce Motion: shows the final value at once.

import SwiftUI

struct Scoreboard: View {
    let target: Int
    var tileSize = CGSize(width: 58, height: 84)
    var startDelay: Duration = .milliseconds(0)
    var haptics = true

    @State private var shown = 0
    @State private var landed = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var digits: [Character] { Array(String(shown)) }

    var body: some View {
        HStack(spacing: 4) {
            ForEach(Array(digits.enumerated()), id: \.offset) { index, d in
                FlapTile(digit: d, size: tileSize, land: landed, delay: Double(index) * 0.08)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("score.a11y \(target)"))   // "903 points out of 1000"
        .task(id: target) { await run() }
        .sensoryFeedback(.impact(weight: .medium), trigger: landed) { _, new in new && haptics }
    }

    private func run() async {
        landed = false
        if reduceMotion { shown = target; landed = true; return }
        shown = 0
        try? await Task.sleep(for: startDelay)
        let start = ContinuousClock.now
        let total: Double = 0.9
        while true {
            let t = min(1, (ContinuousClock.now - start).seconds / total)
            let eased = 1 - pow(1 - t, 3)
            withAnimation(.snappy(duration: 0.08)) { shown = Int((Double(target) * eased).rounded()) }
            if t >= 1 { break }
            try? await Task.sleep(for: .milliseconds(33))
        }
        shown = target
        landed = true
    }
}

private struct FlapTile: View {
    let digit: Character
    let size: CGSize
    let land: Bool
    let delay: Double

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10).fill(GS.Palette.ink)
            Text(String(digit))
                .font(GS.Font.display(size.height))
                .foregroundStyle(.white)
                .contentTransition(.numericText(countsDown: false))
                .monospacedDigit()
            Rectangle().fill(.black).frame(height: 2)   // the flap split line
        }
        .frame(width: size.width, height: size.height)
        .clipped()
        .keyframeAnimator(initialValue: 0.0, trigger: land) { content, angle in
            content.rotation3DEffect(.degrees(angle), axis: (x: 1, y: 0, z: 0), perspective: 0.6)
        } keyframes: { _ in
            KeyframeTrack {
                LinearKeyframe(0, duration: delay)
                LinearKeyframe(90, duration: 0.01)
                SpringKeyframe(0, duration: 0.35, spring: .init(response: 0.35, dampingRatio: 0.6))
            }
        }
    }
}

private extension Duration {
    var seconds: Double { Double(components.seconds) + Double(components.attoseconds) / 1e18 }
}
