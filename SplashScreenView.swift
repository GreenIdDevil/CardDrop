//
//  SplashScreenView.swift
//  CardDrop
//
//  Created by Rodney Smith on 7/19/26.
//

// SplashScreenView.swift
// 15-second animated splash screen with logo placeholder.
// Replace the ZStack logo block with an Image("AppLogo") when your
// asset is ready. Target Membership: CardDrop.

import SwiftUI

// MARK: - Splash screen

/// Generic splash wrapper — shows the splash for `duration` seconds,
/// then cross-fades into `content`.
///
/// Usage (already wired in CardDropApp.swift):
/// ```swift
/// SplashScreenView {
///     BiometricGate { AllowancePassHomeView() }
/// }
/// ```
struct SplashScreenView<Content: View>: View {

    // How long the splash stays visible (seconds).
    var duration: Double = 15

    @ViewBuilder let content: () -> Content

    @State private var isFinished: Bool = false

    // Sub-animation states
    @State private var logoScale:   CGFloat = 0.6
    @State private var logoOpacity: Double  = 0.0
    @State private var textOpacity: Double  = 0.0
    @State private var taglineOffset: CGFloat = 12

    var body: some View {
        ZStack {
            // Destination — invisible until splash is done
            content()
                .opacity(isFinished ? 1 : 0)

            // Splash overlay
            if !isFinished {
                splashOverlay
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.6), value: isFinished)
        .onAppear(perform: runSplash)
    }

    // MARK: - Splash overlay

    private var splashOverlay: some View {
        ZStack {
            // Background gradient
            LinearGradient(
                colors: [
                    Color(red: 0.20, green: 0.10, blue: 0.45),
                    Color(red: 0.38, green: 0.18, blue: 0.72),
                    Color(red: 0.55, green: 0.28, blue: 0.88)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            // Decorative blobs
            Circle()
                .fill(Color.white.opacity(0.06))
                .frame(width: 320, height: 320)
                .blur(radius: 60)
                .offset(x: 130, y: -200)

            Circle()
                .fill(Color.purple.opacity(0.25))
                .frame(width: 260, height: 260)
                .blur(radius: 50)
                .offset(x: -140, y: 220)

            VStack(spacing: 28) {

                Spacer()

                // ── LOGO PLACEHOLDER ──────────────────────────────────────
                // Replace this ZStack with:
                //   Image("AppLogo")
                //       .resizable()
                //       .scaledToFit()
                //       .frame(width: 120, height: 120)
                // once your logo asset is added to Assets.xcassets.
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [Color.white.opacity(0.25), Color.white.opacity(0.08)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 120, height: 120)
                        .overlay(
                            Circle()
                                .stroke(Color.white.opacity(0.35), lineWidth: 1.5)
                        )
                        .shadow(color: .black.opacity(0.25), radius: 24, x: 0, y: 12)

                    Image(systemName: "creditcard.fill")
                        .font(.system(size: 52, weight: .bold))
                        .foregroundStyle(.white)
                }
                // ── END LOGO PLACEHOLDER ──────────────────────────────────
                .scaleEffect(logoScale)
                .opacity(logoOpacity)

                // App name
                VStack(spacing: 8) {
                    Text("AllowancePass")
                        .font(.system(size: 34, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)

                    Text("Smart cards for smart kids.")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(.white.opacity(0.70))
                        .offset(y: taglineOffset)
                }
                .opacity(textOpacity)

                Spacer()

                // Loading indicator at the bottom
                ProgressView()
                    .tint(.white.opacity(0.6))
                    .scaleEffect(0.9)
                    .padding(.bottom, 48)
                    .opacity(textOpacity)
            }
        }
    }

    // MARK: - Animation sequence

    private func runSplash() {
        // 1. Logo pops in
        withAnimation(.spring(response: 0.7, dampingFraction: 0.65).delay(0.2)) {
            logoScale   = 1.0
            logoOpacity = 1.0
        }

        // 2. Text fades + slides up shortly after
        withAnimation(.easeOut(duration: 0.55).delay(0.55)) {
            textOpacity    = 1.0
            taglineOffset  = 0
        }

        // 3. After `duration` seconds, hide splash and reveal content
        DispatchQueue.main.asyncAfter(deadline: .now() + duration) {
            withAnimation(.easeInOut(duration: 0.6)) {
                isFinished = true
            }
        }
    }
}

// MARK: - Preview

#Preview {
    SplashScreenView(duration: 4) {
        ZStack {
            Color.indigo.ignoresSafeArea()
            Text("App content here")
                .font(.title.bold())
                .foregroundStyle(.white)
        }
    }
}
