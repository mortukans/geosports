//  LoginView.swift — board 01e. Sign in with Apple or play as a guest.
//  Google and email-code sign-in (01f, 01g) need the online backend; they switch on with `Backend.remoteAuth`.

import SwiftUI
import AuthenticationServices

enum Backend {
    /// False while the game runs on the in-app database. True once Supabase auth is wired.
    static let remoteAuth = false
}

@MainActor
enum AppleSignIn {
    /// The raw nonce of the request in flight; its SHA-256 goes to Apple, the raw value to Supabase.
    private static var rawNonce = ""

    static func configure(_ request: ASAuthorizationAppleIDRequest) {
        request.requestedScopes = [.fullName, .email]
        rawNonce = SupabaseClient.makeNonce()
        request.nonce = SupabaseClient.sha256(rawNonce)
    }

    /// Signs in on the server (when online play is on), then stores the Apple identity in the in-app database.
    static func handle(_ result: Result<ASAuthorization, Error>, app: AppState) async -> Bool {
        guard case .success(let auth) = result, let credential = auth.credential as? ASAuthorizationAppleIDCredential else { return false }
        if let online = app.online {
            do { try await online.signInWithApple(credential, rawNonce: rawNonce) } catch { return false }
        }
        app.signedInWithApple(userID: credential.user, email: credential.email, givenName: credential.fullName?.givenName)
        app.online?.flush()
        return true
    }
}

struct LoginView: View {
    var showsClose = false
    var done: () -> Void
    @Environment(AppState.self) private var app
    @State private var shown = false
    @State private var failed = false

    var body: some View {
        ZStack(alignment: .bottom) {
            PitchStripes()
            Floodlights(wide: 22, narrow: 8, left: 3.4, right: 3.8)
            VStack(spacing: 10) {
                Image("lockup-horizontal-reverse").resizable().scaledToFit().frame(height: 30).padding(.top, 18)
                PlantingWorld().frame(width: 390, height: 200)
                    .mask { Circle().scale(shown ? 1.6 : 0.01) }
                    .animation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 1.4).delay(0.1), value: shown)
                Spacer()
            }
            sheet
                .offset(y: shown ? 0 : 520)
                .animation(.spring(response: 0.6, dampingFraction: 0.85).delay(0.35), value: shown)
            if showsClose {
                Button(action: done) {
                    Image(systemName: "xmark").font(.system(size: 14, weight: .bold)).foregroundStyle(.white)
                        .frame(width: 40, height: 40).background(.white.opacity(0.18), in: Circle())
                }
                .accessibilityLabel(Text("common.close"))
                .accessibilityIdentifier("login.close")
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing).padding(.trailing, 16).padding(.top, 8)
            }
        }
        .onAppear { shown = true; app.feedback.currentScreen = "login" }
    }

    private var sheet: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("login.title").font(GS.Font.display(46)).textCase(.uppercase).foregroundStyle(GS.Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
                .wipeIn(0.8, duration: 0.5)
            Text("login.body").font(.system(size: 15.5)).foregroundStyle(GS.Palette.mute)
                .riseIn(0.95, duration: 0.45)
            VStack(spacing: 10) {
                SignInWithAppleButton(.signIn) { AppleSignIn.configure($0) } onCompletion: { result in
                    Task { if await AppleSignIn.handle(result, app: app) { done() } else { failed = true } }
                }
                .signInWithAppleButtonStyle(.black).frame(height: 56).clipShape(Capsule())
                .accessibilityIdentifier("login.apple")
                .riseIn(1.05, duration: 0.4)
            }
            .padding(.top, 12)
            if failed { Text("login.error.apple").font(.system(size: 13)).foregroundStyle(GS.Palette.danger).frame(maxWidth: .infinity) }
            Button(action: done) { Text(verbatim: L(showsClose ? "common.notNow" : "login.guest")) }
                .font(.system(size: 16, weight: .semibold)).tint(GS.Palette.turf)
                .frame(maxWidth: .infinity).frame(height: 44).padding(.top, 4)
                .accessibilityIdentifier("login.guest")
                .riseIn(1.3, duration: 0.4)
            Text("login.legal").font(.system(size: 12)).foregroundStyle(GS.Palette.mute).multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .riseIn(1.35, duration: 0.4)
        }
        .padding(.horizontal, 20).padding(.top, 30).padding(.bottom, 12)
        .frame(maxWidth: .infinity)
        .background(GS.Palette.chalk, in: UnevenRoundedRectangle(topLeadingRadius: 34, topTrailingRadius: 34))
        .background(alignment: .bottom) { GS.Palette.chalk.frame(height: 100).offset(y: 100) }
    }
}

/// White world silhouette with flags planting one after another in a 7 s loop.
struct PlantingWorld: View {
    private let spots: [CGPoint] = [.init(x: 205, y: 39), .init(x: 136, y: 153), .init(x: 109, y: 58), .init(x: 329, y: 65), .init(x: 188, y: 108),
                                    .init(x: 343, y: 169), .init(x: 265, y: 89), .init(x: 59, y: 68), .init(x: 184, y: 45), .init(x: 122, y: 170)]
    var body: some View {
        TimelineView(.animation(paused: LaunchConfig.isUITest)) { t in
            let time = LaunchConfig.isUITest ? 4.0 : t.date.timeIntervalSinceReferenceDate
            ZStack(alignment: .topLeading) {
                Image("land-white").resizable().opacity(0.92)
                ForEach(spots.indices, id: \.self) { i in
                    let p = ((time - 1 - Double(i) * 0.55).truncatingRemainder(dividingBy: 7) + 7).truncatingRemainder(dividingBy: 7) / 7
                    let up = p > 0.08 && p < 0.95
                    Image(systemName: "flag.fill").font(.system(size: 14)).foregroundStyle(GS.Palette.floodlight)
                        .offset(y: up ? 0 : -40).opacity(up ? 1 : 0)
                        .animation(.spring(response: 0.35, dampingFraction: 0.55), value: up)
                        .position(x: spots[i].x + 6, y: spots[i].y - 8)
                }
            }
        }
        .frame(width: 390, height: 200)
        .accessibilityHidden(true)
    }
}
