//
//  CardGeneratedSuccessOverlay.swift
//  CardDrop
//
//  Created by Rodney Smith on 7/17/26.
//

// CardGeneratedSuccessOverlay.swift
// Self-contained success overlay with iOS 16+ ShareLink.
// Target Membership: CardDrop

import SwiftUI

// MARK: - Share message composer

enum CardShareMessage {
    static func compose(for card: AllowanceCard) -> String {
        let dollars = card.spendLimitDollars
        let amount  = String(format: "%.0f", dollars)

        let category: String = {
            if card.memo.contains("—") {
                let parts = card.memo.components(separatedBy: "—")
                if let tail = parts.last?.trimmingCharacters(in: .whitespaces),
                   !tail.isEmpty {
                    return tail
                }
            }
            return "Allowance"
        }()

        return "Hey! Here is your $\(amount) \(category) pass: https://allowancepass.com/card/\(card.cardToken)"
    }
}

// MARK: - Overlay (declared at FILE SCOPE — not inside any other struct)

struct CardGeneratedSuccessOverlay: View {

    let card: AllowanceCard
    let recipientName: String?
    @Binding var isPresented: Bool

    init(card: AllowanceCard,
         recipientName: String? = nil,
         isPresented: Binding<Bool>) {
        self.card          = card
        self.recipientName = recipientName
        self._isPresented  = isPresented
    }

    var body: some View {
        ZStack {

            // Dimmed backdrop, tap to dismiss
            Color.black.opacity(0.35)
                .ignoresSafeArea()
                .onTapGesture {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        isPresented = false
                    }
                }

            // Card body
            VStack(spacing: 18) {

                // Success badge
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [Color.green, Color.green.opacity(0.7)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(width: 76, height: 76)
                        .shadow(color: .green.opacity(0.45), radius: 14, x: 0, y: 8)

                    Image(systemName: "checkmark")
                        .font(.system(size: 32, weight: .bold))
                        .foregroundStyle(.white)
                }
                .padding(.top, 4)

                // Headline
                Text("Card Generated Successfully!")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .multilineTextAlignment(.center)

                // Recipient line
                if let recipientName, !recipientName.isEmpty {
                    Text("Sent to \(recipientName)")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.secondary)
                }

                // Card details pill
                cardDetailsPill

                Divider().padding(.vertical, 4)

                // Share row
                VStack(spacing: 10) {
                    Text("Share with your child")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    // iOS 16+ ShareLink
                    ShareLink(
                        item: CardShareMessage.compose(for: card),
                        subject: Text("Your AllowancePass"),
                        message: Text("AllowancePass card details"),
                        preview: SharePreview(
                            "AllowancePass for \(recipientName ?? "your kid")",
                            image: Image(systemName: "creditcard.fill")
                        )
                    ) {
                        shareButtonLabel
                    }
                    .buttonStyle(.plain)
                }

                // Dismiss button
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        isPresented = false
                    }
                } label: {
                    Text("Done")
                        .font(.system(size: 15, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(
                            Capsule(style: .continuous)
                                .fill(.ultraThinMaterial)
                        )
                        .overlay(
                            Capsule(style: .continuous)
                                .stroke(Color.primary.opacity(0.08), lineWidth: 1)
                        )
                        .foregroundStyle(.primary)
                }
                .buttonStyle(.plain)
            }
            .padding(24)
            .frame(maxWidth: 360)
            .background(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(.regularMaterial)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .stroke(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.6),
                                Color.white.opacity(0.05)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            )
            .shadow(color: .black.opacity(0.25), radius: 30, x: 0, y: 15)
            .padding(.horizontal, 20)
            .transition(.scale.combined(with: .opacity))
        }
    }

    // MARK: - Subviews

    private var shareButtonLabel: some View {
        HStack(spacing: 10) {
            Image(systemName: "square.and.arrow.up")
                .font(.system(size: 16, weight: .bold))
            Text("Share Card")
                .font(.system(size: 15, weight: .semibold))
            Spacer()
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white.opacity(0.7))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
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
        .shadow(color: .indigo.opacity(0.45), radius: 12, x: 0, y: 6)
    }

    private var cardDetailsPill: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color.indigo, Color.purple],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                Image(systemName: "creditcard.fill")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.white)
            }
            .frame(width: 44, height: 44)

            VStack(alignment: .leading, spacing: 2) {
                Text("•••• \(card.last4)")
                    .font(.system(size: 16, weight: .bold, design: .monospaced))
                    .kerning(1.5)
                Text("Exp \(card.expiry)  ·  CVV \(card.cvv)")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text("$\(String(format: "%.2f", card.spendLimitDollars))")
                    .font(.system(size: 16, weight: .bold))
                Text("limit")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.white.opacity(0.6))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.primary.opacity(0.06), lineWidth: 1)
        )
    }
}

// MARK: - Modifier (always returns a View — fixes "cannot infer contextual base")

extension View {
    func cardGeneratedSuccess(
        card: AllowanceCard?,
        recipientName: String?,
        isPresented: Binding<Bool>
    ) -> some View {
        ZStack {
            self                            // base view

            if isPresented.wrappedValue, let card {
                CardGeneratedSuccessOverlay(
                    card: card,
                    recipientName: recipientName,
                    isPresented: isPresented
                )
                .zIndex(99)
                .transition(.opacity)
            }
        }
    }
}

// MARK: - Preview

#Preview {
    struct Wrapper: View {
        @State private var showOverlay = false

        var body: some View {
            ZStack {
                Color.blue.ignoresSafeArea()
                Text("Tap to preview")
                    .foregroundStyle(.white)
                    .onTapGesture { showOverlay.toggle() }
            }
            .cardGeneratedSuccess(
                card: AllowanceCard(
                    cardToken:  "tok_3k29f8s2",
                    pan:        "4242424242424821",
                    cvv:        "327",
                    expMonth:   9,
                    expYear:    27,
                    memo:       "Liam — Gaming Only",
                    spendLimit: 1500
                ),
                recipientName: "Liam",
                isPresented: $showOverlay
            )
        }
    }
    return Wrapper()
}
