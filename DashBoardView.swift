//
//  DashBoardView.swift
//  CardDrop
//
//  Created by Rodney Smith on 7/17/26.
//

// AllowancePassHomeView.swift
// Single-file SwiftUI dashboard. Drop into any Xcode iOS 17+ project.

import SwiftUI

// MARK: - Models

enum CardStatus: String, CaseIterable, Identifiable {
    case active = "Active"
    case paused = "Paused"
    case spent  = "Spent"

    var id: String { rawValue }

    var color: Color {
        switch self {
        case .active: return .green
        case .paused: return .orange
        case .spent:  return .red
        }
    }

    var icon: String {
        switch self {
        case .active: return "checkmark.circle.fill"
        case .paused: return "pause.circle.fill"
        case .spent:  return "flame.fill"
        }
    }
}

struct VirtualCard: Identifiable {
    let id = UUID()
    let holderName: String
    let last4: String          // store only last 4; "mask" in the view
    let cvv: String
    let expiry: String
    let balance: Double
    let status: CardStatus
}

struct ChildProfile: Identifiable {
    let id = UUID()
    let name: String
    let avatarColor: Color
    let avatarSymbol: String
    let cards: [VirtualCard]
}

// MARK: - Mock data

enum MockData {
    static let kids: [ChildProfile] = [
        ChildProfile(
            name: "Liam",
            avatarColor: .blue,
            avatarSymbol: "face.smiling",
            cards: [
                VirtualCard(holderName: "LIAM PARKER",
                            last4: "4821",
                            cvv: "327",
                            expiry: "09/27",
                            balance: 42.50,
                            status: .active),
                VirtualCard(holderName: "LIAM PARKER",
                            last4: "9903",
                            cvv: "118",
                            expiry: "06/26",
                            balance: 0,
                            status: .paused)
            ]
        ),
        ChildProfile(
            name: "Sophia",
            avatarColor: .pink,
            avatarSymbol: "sparkles",
            cards: [
                VirtualCard(holderName: "SOPHIA REED",
                            last4: "7110",
                            cvv: "554",
                            expiry: "11/27",
                            balance: 18.75,
                            status: .active)
            ]
        ),
        ChildProfile(
            name: "Noah",
            avatarColor: .purple,
            avatarSymbol: "leaf",
            cards: [
                VirtualCard(holderName: "NOAH REED",
                            last4: "2244",
                            cvv: "901",
                            expiry: "02/26",
                            balance: 0,
                            status: .spent)
            ]
        )
    ]
}

// MARK: - Root view

struct AllowancePassHomeView: View {
    private let kids = MockData.kids

    @State private var showGrantSheet: Bool = false
    @State private var generatedCard: AllowanceCard? = nil
    @State private var generatedCardRecipient: String? = nil
    @State private var showSuccessOverlay: Bool = false

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            backgroundGradient
                .ignoresSafeArea()

            ScrollView {
                VStack(spacing: 24) {
                    HeaderView()
                        .padding(.horizontal, 20)
                        .padding(.top, 8)

                    ForEach(kids) { kid in
                        ChildSectionView(child: kid)
                            .padding(.horizontal, 20)
                    }

                    // Bottom inset so the FAB never hides the last card
                    Color.clear.frame(height: 110)
                }
            }

            GrantAllowanceFAB(action: { showGrantSheet = true })
                .padding(.trailing, 20)
                .padding(.bottom, 24)
        }
        .preferredColorScheme(.light)
        .sheet(isPresented: $showGrantSheet) {
            GrantAllowanceFormView(onCardCreated: { card, recipientName in
                generatedCard = card
                generatedCardRecipient = recipientName
                showSuccessOverlay = true
            })
        }
        .cardGeneratedSuccess(
            card: generatedCard,
            recipientName: generatedCardRecipient,
            isPresented: $showSuccessOverlay
        )
    }

    private var backgroundGradient: LinearGradient {
        LinearGradient(
            colors: [
                Color(red: 0.92, green: 0.94, blue: 1.00),
                Color(red: 0.98, green: 0.93, blue: 0.98),
                Color(red: 0.95, green: 0.98, blue: 0.94)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

// MARK: - Header

struct HeaderView: View {
    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color.indigo, Color.purple],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 44, height: 44)
                Image(systemName: "creditcard.fill")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(.white)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("AllowancePass")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                Text("Family Dashboard")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button(action: {}) {
                Image(systemName: "person.crop.circle.fill")
                    .resizable()
                    .frame(width: 40, height: 40)
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(.white, Color.indigo)
            }
        }
    }
}

// MARK: - Child section

struct ChildSectionView: View {
    let child: ChildProfile

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ChildRowHeader(child: child)

            if child.cards.isEmpty {
                Text("No cards yet")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 12)
                    .frame(maxWidth: .infinity)
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(.ultraThinMaterial)
                    )
            } else {
                VStack(spacing: 14) {
                    ForEach(child.cards) { card in
                        DebitCardView(card: card, accent: child.avatarColor)
                    }
                }
            }
        }
    }
}

struct ChildRowHeader: View {
    let child: ChildProfile

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [child.avatarColor, child.avatarColor.opacity(0.65)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                Image(systemName: child.avatarSymbol)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .frame(width: 44, height: 44)

            VStack(alignment: .leading, spacing: 2) {
                Text(child.name)
                    .font(.system(size: 17, weight: .semibold))
                Text(activeCardSummary)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }

            Spacer()
        }
    }

    private var activeCardSummary: String {
        let active = child.cards.filter { $0.status == .active }.count
        let total = child.cards.count
        if total == 0 { return "No cards" }
        return "\(active) Active / \(total) Total"
    }
}

// MARK: - Glassmorphism debit card

struct DebitCardView: View {
    let card: VirtualCard
    let accent: Color

    var body: some View {
        ZStack {
            // Custom gradient background
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(cardGradient)

            // Decorative blurred blobs for depth
            Circle()
                .fill(.white.opacity(0.25))
                .frame(width: 180, height: 180)
                .blur(radius: 30)
                .offset(x: 110, y: -60)

            Circle()
                .fill(accent.opacity(0.35))
                .frame(width: 140, height: 140)
                .blur(radius: 24)
                .offset(x: -130, y: 80)

            // Glass overlay (the "glassmorphism" layer)
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(.ultraThinMaterial)
                .opacity(0.35)

            // Frosted edge stroke
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(
                    LinearGradient(
                        colors: [Color.white.opacity(0.7), Color.white.opacity(0.1)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )

            // Content
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Image(systemName: "creditcard.fill")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(.white)

                    Spacer()

                    StatusBadge(status: card.status)
                }

                Spacer(minLength: 0)

                VStack(alignment: .leading, spacing: 6) {
                    Text("CARD NUMBER")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.7))
                    Text(maskedNumber)
                        .font(.system(size: 22, weight: .bold, design: .monospaced))
                        .foregroundStyle(.white)
                        .kerning(2)
                }

                HStack(spacing: 28) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("CVV")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.7))
                        Text(card.cvv)
                            .font(.system(size: 15, weight: .bold, design: .monospaced))
                            .foregroundStyle(.white)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("EXPIRES")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.7))
                        Text(card.expiry)
                            .font(.system(size: 15, weight: .bold, design: .monospaced))
                            .foregroundStyle(.white)
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 4) {
                        Text("BALANCE")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.7))
                        Text("$\(String(format: "%.2f", card.balance))")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(.white)
                    }
                }

                Text(card.holderName)
                    .font(.system(size: 13, weight: .semibold))
                    .tracking(1.2)
                    .foregroundStyle(.white.opacity(0.95))
            }
            .padding(20)
        }
        .frame(height: 200)
        .shadow(color: .black.opacity(0.18), radius: 18, x: 0, y: 10)
    }

    private var cardGradient: LinearGradient {
        LinearGradient(
            colors: [accent, accent.opacity(0.55), Color.black.opacity(0.35)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    private var maskedNumber: String {
        "•••• •••• •••• \(card.last4)"
    }
}

// MARK: - Status badge

struct StatusBadge: View {
    let status: CardStatus

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: status.icon)
                .font(.system(size: 10, weight: .bold))
            Text(status.rawValue)
                .font(.system(size: 11, weight: .bold))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(
            Capsule(style: .continuous)
                .fill(.white.opacity(0.25))
        )
        .overlay(
            Capsule(style: .continuous)
                .stroke(.white.opacity(0.5), lineWidth: 0.8)
        )
        .foregroundStyle(.white)
    }
}

// MARK: - Floating action button

struct GrantAllowanceFAB: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: "plus")
                    .font(.system(size: 16, weight: .bold))
                Text("Grant New Allowance")
                    .font(.system(size: 15, weight: .semibold))
            }
            .padding(.horizontal, 18)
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
            .shadow(color: .indigo.opacity(0.45), radius: 14, x: 0, y: 8)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Preview

#Preview {
    AllowancePassHomeView()
}
