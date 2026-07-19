//
//  BiometricGate.swift
//  CardDrop
//
//  Created by Rodney Smith on 7/19/26.
//

// BiometricGate.swift
// Self-contained FaceID / TouchID / passcode gate.
// Target Membership: CardDrop.

import LocalAuthentication
import SwiftUI

// MARK: - Auth API

/// Triggers Face ID, Touch ID, or device passcode (in that order) to confirm
/// the user is a parent.
///
/// The completion is **always** invoked on the main thread.
/// Returns `true` only when `LAContext` reports `.userFallback` was not needed
/// AND the evaluation succeeded. Passcode fallback counts as success.
func authenticateParent(completion: @escaping (Bool) -> Void) {
    let context = LAContext()

    // Customize the prompt
    context.localizedReason            = "Confirm you're a parent to manage AllowancePass"
    context.localizedFallbackTitle     = "Use Passcode"
    context.localizedCancelTitle       = "Cancel"

    // 1. Can we evaluate biometrics *or* passcode?
    var nsError: NSError?
    let canEvaluate = context.canEvaluatePolicy(
        .deviceOwnerAuthentication, // biometrics → passcode fallback
        error: &nsError
    )

    guard canEvaluate else {
        // No biometrics enrolled and no passcode set → treat as locked,
        // but do NOT silently swallow the underlying error. Log it.
        if let nsError {
            print("[BiometricGate] canEvaluatePolicy failed: \(nsError)")
        }
        DispatchQueue.main.async { completion(false) }
        return
    }

    // 2. Evaluate. The closure is delivered on a non-main queue per docs.
    context.evaluatePolicy(
        .deviceOwnerAuthentication,
        localizedReason: "Confirm you're a parent to manage AllowancePass"
    ) { success, evaluationError in
        if let evaluationError {
            print("[BiometricGate] evaluatePolicy error: \(evaluationError)")
        }
        // 3. Hop to main before calling out — SwiftUI @State mutations
        //    MUST happen on the main actor.
        DispatchQueue.main.async {
            completion(success)
        }
    }
}

// MARK: - View wrapper

/// A reusable gate that shows a blurred backdrop until the parent authenticates.
///
/// ```swift
/// BiometricGate {
///     AllowancePassHomeView()
/// }
/// ```
struct BiometricGate<Content: View>: View {

    @ViewBuilder let content: () -> Content

    @State private var isUnlocked: Bool = false
    @State private var isAuthInFlight: Bool = false

    var body: some View {
        ZStack {
            // The gated app UI
            content()
                .blur(radius: isUnlocked ? 0 : 22)
                .disabled(!isUnlocked)
                .allowsHitTesting(isUnlocked)

            // The lock screen overlay — only visible when locked
            if !isUnlocked {
                LockScreenView(
                    isAuthInFlight: isAuthInFlight,
                    retry: startAuthentication
                )
                .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: isUnlocked)
        .onAppear(perform: startAuthentication)
    }

    /// Triggers FaceID/TouchID/passcode. Safe to call repeatedly.
    private func startAuthentication() {
        guard !isAuthInFlight else { return }
        isAuthInFlight = true

        authenticateParent { success in
            // We're already on main here.
            isAuthInFlight = false
            if success {
                isUnlocked = true
            }
        }
    }
}

// MARK: - Lock screen UI

private struct LockScreenView: View {
    let isAuthInFlight: Bool
    let retry: () -> Void

    var body: some View {
        ZStack {
            // Frosted-glass backdrop
            Rectangle()
                .fill(.ultraThinMaterial)
                .ignoresSafeArea()

            VStack(spacing: 22) {
                Spacer()

                // Icon
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [Color.indigo, Color.purple],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 96, height: 96)
                        .shadow(color: .indigo.opacity(0.4), radius: 18, x: 0, y: 10)

                    Image(systemName: lockIcon)
                        .font(.system(size: 40, weight: .bold))
                        .foregroundStyle(.white)
                }

                // Headline
                Text(headlineText)
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .multilineTextAlignment(.center)

                // Subtitle
                Text("AllowancePass requires a parent to view this dashboard.")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)

                Spacer()

                // Action button — either "Authenticating…" spinner or retry
                Button(action: retry) {
                    HStack(spacing: 10) {
                        if isAuthInFlight {
                            ProgressView()
                                .tint(.white)
                        } else {
                            Image(systemName: retryIcon)
                                .font(.system(size: 16, weight: .bold))
                        }
                        Text(buttonText)
                            .font(.system(size: 16, weight: .bold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(
                        Capsule(style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [Color.indigo, Color.purple],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                    )
                    .foregroundStyle(.white)
                    .shadow(color: .indigo.opacity(0.45), radius: 14, x: 0, y: 8)
                }
                .buttonStyle(.plain)
                .disabled(isAuthInFlight)
                .padding(.horizontal, 32)
                .padding(.bottom, 32)
            }
        }
    }

    // MARK: - Dynamic copy

    private var lockIcon: String {
        // Both Face ID and Touch ID collapse to "lock.fill" in the icon set;
        // the system biometric sheet itself shows the correct UI.
        "lock.fill"
    }

    private var headlineText: String {
        isAuthInFlight ? "Verifying…" : "AllowancePass Locked"
    }

    private var retryIcon: String {
        "faceid"
    }

    private var buttonText: String {
        isAuthInFlight ? "Authenticating…" : "Unlock with Face ID"
    }
}

// MARK: - Preview

#Preview {
    BiometricGate {
        ZStack {
            LinearGradient(
                colors: [.indigo, .purple],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
            Text("Parent-only dashboard")
                .font(.title.bold())
                .foregroundStyle(.white)
        }
    }
}
