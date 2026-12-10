//  OnboardingFlow.swift — first launch: the five onboarding pages, then sign in (or play as a guest).

import SwiftUI

struct OnboardingFlow: View {
    var done: () -> Void
    @Environment(AppState.self) private var app
    @State private var showLogin = false

    var body: some View {
        ZStack {
            if showLogin {
                LoginView(showsClose: false) { done() }
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            } else {
                OnboardingView { sports in
                    app.store.mutate { $0.profile.sports = Array(sports).sorted() }
                    withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) { showLogin = true }
                }
            }
        }
    }
}
