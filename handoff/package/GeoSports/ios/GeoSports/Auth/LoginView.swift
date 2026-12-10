//  LoginView.swift — boards 01e (Sign in), 01f (email), 01g (code).
//  Sign in with Apple · Continue with Google · Continue with email (6-digit code) · Play as a guest.
//  The player already has an anonymous Supabase session; every sign-in LINKS to it, so the run is never lost.

import SwiftUI
import AuthenticationServices

struct LoginView: View {
    var done: () -> Void
    @Environment(AuthModel.self) private var auth
    @State private var shown = false
    @State private var showEmail = false

    var body: some View {
        ZStack(alignment: .bottom) {
            PitchStripes()
            Floodlights()
            VStack(spacing: 10) {
                Image("lockup-horizontal-reverse").resizable().scaledToFit().frame(height: 30).padding(.top, 8)
                PlantingWorld().frame(width: 390, height: 200)
                    .mask { Circle().scale(shown ? 1.6 : 0.01) }
                    .animation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 1.4).delay(0.1), value: shown)
                Text("login.liveCount \(31408)").font(GS.Font.label).tracking(1.4).foregroundStyle(GS.Palette.floodlight)
                    .rise(shown, delay: 1.2)
                Spacer()
            }
            sheet
                .offset(y: shown ? 0 : 520)
                .animation(.spring(response: 0.6, dampingFraction: 0.85).delay(0.35), value: shown)
        }
        .onAppear { shown = true }
        .sheet(isPresented: $showEmail) { EmailSignIn(done: done).presentationDetents([.large]) }
    }

    private var sheet: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("login.title").font(GS.Font.display(46))                  // YOUR RUN, ON EVERY PHONE.
            Text("login.body").font(.system(size: 15.5)).foregroundStyle(GS.Palette.mute)
            VStack(spacing: 10) {
                SignInWithAppleButton(.signIn) { $0.requestedScopes = [.email] } onCompletion: { r in
                    Task { if await auth.linkApple(r) { done() } }
                }
                .signInWithAppleButtonStyle(.black).frame(height: 56).clipShape(Capsule())
                Button { Task { if await auth.linkGoogle() { done() } } } label: {
                    Label("login.google", image: "google-g").frame(maxWidth: .infinity, minHeight: 56)   // use Google's official asset
                }
                .buttonStyle(OutlineCapsule())
                Button { showEmail = true } label: {
                    Label("login.email", systemImage: "envelope").frame(maxWidth: .infinity, minHeight: 56)
                }
                .buttonStyle(OutlineCapsule())
            }
            .padding(.top, 12)
            Button("login.guest", action: done).font(.system(size: 16, weight: .semibold)).tint(GS.Palette.turf)
                .frame(maxWidth: .infinity).padding(.top, 8)
            Text("login.legal").font(.system(size: 12)).foregroundStyle(GS.Palette.mute).multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 20).padding(.top, 30).padding(.bottom, 12)
        .background(GS.Palette.chalk, in: UnevenRoundedRectangle(topLeadingRadius: 34, topTrailingRadius: 34))
    }
}

struct OutlineCapsule: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size: 17, weight: .semibold)).foregroundStyle(GS.Palette.ink)
            .background(.white, in: Capsule()).overlay(Capsule().stroke(GS.Palette.line, lineWidth: 1.5))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

/// White world silhouette (image "land-white", Equal Earth, zoom 0.42 centred 10°E 12°N) with flags planting one after another in a 7 s loop.
struct PlantingWorld: View {
    private let spots: [CGPoint] = [.init(x: 205, y: 39), .init(x: 136, y: 153), .init(x: 109, y: 58), .init(x: 329, y: 65), .init(x: 188, y: 108),
                                    .init(x: 343, y: 169), .init(x: 265, y: 89), .init(x: 59, y: 68), .init(x: 184, y: 45), .init(x: 122, y: 170)]
    var body: some View {
        TimelineView(.animation) { t in
            let time = t.date.timeIntervalSinceReferenceDate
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
        .accessibilityHidden(true)
    }
}

// MARK: - 01f / 01g · Email code

struct EmailSignIn: View {
    var done: () -> Void
    @Environment(AuthModel.self) private var auth
    @State private var email = ""
    @State private var code = ""
    @State private var stage: Stage = .email
    @State private var resendIn = 30
    @State private var error: LocalizedStringKey?
    @FocusState private var focused: Bool
    enum Stage { case email, code, success }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            GSLabel(text: stage == .email ? "login.step1" : "login.step2")
            Text(stage == .email ? "login.email.title" : "login.code.title").font(GS.Font.display(46))
            if stage == .email {
                Text("login.email.body").foregroundStyle(GS.Palette.mute)
                TextField("login.email.placeholder", text: $email)
                    .keyboardType(.emailAddress).textContentType(.emailAddress).textInputAutocapitalization(.never)
                    .focused($focused).font(.system(size: 18)).padding(.horizontal, 16).frame(height: 58)
                    .background(.white, in: RoundedRectangle(cornerRadius: 18))
                    .overlay(RoundedRectangle(cornerRadius: 18).stroke(GS.Palette.ink, lineWidth: 2))
                    .submitLabel(.send).onSubmit(send)
                Button("login.sendCode", action: send).buttonStyle(GSButtonStyle()).disabled(!email.contains("@"))
            } else {
                Text("login.code.body \(email)").foregroundStyle(GS.Palette.mute)
                CodeTiles(code: code).overlay {                                   // invisible field drives the tiles
                    TextField("", text: $code).keyboardType(.numberPad).textContentType(.oneTimeCode)
                        .focused($focused).opacity(0.02)
                        .onChange(of: code) { _, v in code = String(v.filter(\.isNumber).prefix(6)); if code.count == 6 { verify() } }
                }
                if stage == .success {
                    Label("login.success", systemImage: "checkmark").font(GS.Font.display(22)).foregroundStyle(GS.Palette.turf)
                        .frame(maxWidth: .infinity, minHeight: 48).background(GS.Palette.mint, in: Capsule())
                        .transition(.scale.combined(with: .opacity))
                }
                if let error { Text(error).foregroundStyle(GS.Palette.danger).font(GS.Font.caption) }
                Text(resendIn > 0 ? "login.resendIn \(resendIn)" : "login.resend").font(GS.Font.data).frame(maxWidth: .infinity)
                    .onTapGesture { if resendIn == 0 { send() } }
                Button("login.differentEmail") { stage = .email; code = "" }.frame(maxWidth: .infinity).tint(GS.Palette.turf)
            }
            Spacer()
        }
        .padding(20).background(GS.Palette.chalk)
        .onAppear { focused = true }
        .animation(.spring(response: 0.45, dampingFraction: 0.8), value: stage)
        .sensoryFeedback(.success, trigger: stage == .success)
        .task(id: stage) {
            guard stage == .code else { return }
            resendIn = 30
            while resendIn > 0 { try? await Task.sleep(for: .seconds(1)); resendIn -= 1 }
        }
    }

    private func send() { Task { if await auth.sendEmailCode(email) { stage = .code; focused = true } else { error = "login.error.send" } } }
    private func verify() {
        Task {
            if await auth.verifyEmailCode(email: email, code: code) {
                stage = .success
                try? await Task.sleep(for: .milliseconds(900)); done()
            } else { error = "login.error.code"; code = "" }
        }
    }
}

/// Six scoreboard tiles; each digit flaps in as it's typed. A lime flag plants on the last tile on success.
struct CodeTiles: View {
    let code: String
    var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<6, id: \.self) { i in
                let ch = i < code.count ? String(code[code.index(code.startIndex, offsetBy: i)]) : ""
                Text(ch).font(GS.Font.display(52)).foregroundStyle(.white).frame(maxWidth: .infinity, minHeight: 72)
                    .background(GS.Palette.ink, in: RoundedRectangle(cornerRadius: 12))
                    .overlay { Rectangle().fill(GS.Palette.chalk.opacity(0.7)).frame(height: 2) }
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(i == code.count ? GS.Palette.floodlight : .clear, lineWidth: 3))
                    .rotation3DEffect(.degrees(ch.isEmpty ? 0 : 0), axis: (1, 0, 0))
                    .contentTransition(.numericText())
                    .animation(.spring(response: 0.3, dampingFraction: 0.65), value: ch)
            }
        }
        .sensoryFeedback(.selection, trigger: code.count)
        .accessibilityElement().accessibilityLabel(Text("login.code.a11y \(code.count)"))
    }
}

/// Supabase auth. Wire each call with the supabase-swift client.
@Observable final class AuthModel {
    var isLinked = false
    func linkApple(_ result: Result<ASAuthorization, Error>) async -> Bool {
        // TODO(dev): take the identity token + nonce; supabase.auth.linkIdentity / signInWithIdToken(provider: .apple)
        isLinked = true; return true
    }
    func linkGoogle() async -> Bool {
        // TODO(dev): GoogleSignIn SDK → idToken → supabase.auth.signInWithIdToken(provider: .google), linking the anonymous user
        isLinked = true; return true
    }
    func sendEmailCode(_ email: String) async -> Bool {
        // TODO(dev): supabase.auth.signInWithOTP(email:, shouldCreateUser: true)  (email template sends a 6-digit code)
        true
    }
    func verifyEmailCode(email: String, code: String) async -> Bool {
        // TODO(dev): supabase.auth.verifyOTP(email:, token: code, type: .email); then merge the anonymous run (RPC merge_guest)
        isLinked = true; return true
    }
}
