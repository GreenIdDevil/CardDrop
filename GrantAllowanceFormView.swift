//
//
//  GrantAllowanceFormView.swift
//  CardDrop
//
//  Created by Rodney Smith on 7/17/26.
//

//GrantAllowanceFormView.swift
// Single-file SwiftUI sheet. Drop into any Xcode iOS 17+ project.
// Uses ChildProfile / MockData from AllowancePassHomeView.swift.

import SwiftUI

// MARK: - Models

enum TimeLimit: String, CaseIterable, Identifiable {
    case h24      = "24 Hours"
    case weekend  = "This Weekend"
    case monthEnd = "End of Month"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .h24:      return "24.circle.fill"
        case .weekend:  return "sun.max.fill"
        case .monthEnd: return "calendar"
        }
    }
}

enum MerchantCategory: String, CaseIterable, Identifiable {
    case gaming   = "Gaming Only"
    case fastFood = "Fast Food Only"
    case appStore = "App Store Only"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .gaming:   return "gamecontroller.fill"
        case .fastFood: return "fork.knife"
        case .appStore: return "app.badge.fill"
        }
    }

    var tint: Color {
        switch self {
        case .gaming:   return .purple
        case .fastFood: return .orange
        case .appStore: return .blue
        }
    }
}

// MARK: - Root view

struct GrantAllowanceFormView: View {
    @Environment(\.dismiss) private var dismiss

    private let children: [ChildProfile] = MockData.kids

    // MARK: Form state (all declarations live here, on the root view)
    @State private var selectedChildID: UUID?             = nil
    @State private var amountText: String                  = ""
    @State private var expiresAfterFirstUse: Bool           = true
    @State private var timeLimit: TimeLimit                 = .h24
    @State private var merchantFlags: Set<MerchantCategory> = []
    @State private var isGenerating: Bool                   = false

    // NEW — networking state
    @State private var generatedCard: AllowanceCard?        = nil
    @State private var generationError: String?            = nil
    @State private var didSucceed: Bool                     = false

    private let quickPicks: [Double] = [0, 10, 15, 25, 50]

    /// Invoked when the backend successfully returns a new AllowanceCard,
    /// right before the sheet dismisses. Passes the card and the recipient
    /// name back to the dashboard so it can show the success overlay.
    var onCardCreated: ((AllowanceCard, String?) -> Void)? = nil

    var body: some View {
        NavigationStack {
            ZStack {
                backgroundGradient.ignoresSafeArea()
                
                Form {
                    Section {
                        ChildPickerSection(
                            children: children,
                            selectedID: $selectedChildID
                        )
                    } header: {
                        Text("Recipient")
                    }
                    
                    Section {
                        SpendLimitSection(
                            amountText: $amountText,
                            quickPicks: quickPicks
                        )
                    } header: {
                        Text("Spend Limit")
                    } footer: {
                        Text("Funds are loaded onto a temporary virtual card. Unused balance auto-reverts when the card expires.")
                    }
                    
                    Section {
                        ExpirationRulesSection(
                            expiresAfterFirstUse: $expiresAfterFirstUse,
                            timeLimit: $timeLimit
                        )
                    } header: {
                        Text("Expiration Rules")
                    }
                    
                    Section {
                        MerchantGuardrailsSection(flags: $merchantFlags)
                    } header: {
                        Text("Merchant Guardrails")
                    } footer: {
                        Text("Card will decline transactions outside the selected categories.")
                    }
                }
                .scrollContentBackground(.hidden)
                .background(Color.clear)
                
                VStack {
                    Spacer()
                    GenerateButton(
                        isEnabled: isFormValid,
                        isLoading: isGenerating,
                        action: {
                            Task { await handleGenerate() }   // ← FIXED
                        }
                    )
                    .padding(.horizontal, 20)
                    .padding(.bottom, 16)
                }
            }
            .navigationTitle("Grant Allowance")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(.indigo)
                }
            }
            .alert("Couldn't create card",
                   isPresented: Binding(
                    get: { generationError != nil },
                    set: { if !$0 { generationError = nil } }
                   ),
                   actions: {
                Button("OK", role: .cancel) { generationError = nil }
            },
                   message: {
                Text(generationError ?? "")
            })
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(28)
        .presentationBackground(.ultraThinMaterial)
    }

    // MARK: - Logic

    private var isFormValid: Bool {
        guard selectedChildID != nil else { return false }
        guard let amount = Double(amountText), amount > 0 else { return false }
        return true
    }

    private func handleGenerate() async {
        guard isFormValid else { return }

        isGenerating = true
        generationError = nil
        didSucceed = false
        defer { isGenerating = false }

        // Resolve the selected child from the picker
        guard let childID = selectedChildID,
              let child = MockData.kids.first(where: { $0.id == childID }),
              let amountDollars = Double(amountText),
              amountDollars > 0 else {
            generationError = "Please pick a child and enter a valid amount."
            return
        }

        // Use the first selected merchant guardrail, or fall back to "Any"
        let category = merchantFlags.first?.rawValue ?? "Any"

        do {
            // Use the live Make.com webhook via CardDropAPIManager
            let token = try await CardDropAPIManager.shared.dropNewCard(
                for: child.name,
                amountInDollars: amountDollars
            )

            // Map CardDropToken → AllowanceCard so the success overlay
            // and onCardCreated callback receive the unified model.
            let expMonthInt = Int(token.expMonth) ?? 0
            let expYearInt  = Int(token.expYear)  ?? 0
            let card = AllowanceCard(
                cardToken:  token.cardToken,
                pan:        token.pan,
                cvv:        token.cvv,
                expMonth:   expMonthInt,
                expYear:    expYearInt,
                memo:       "CardDrop: \(child.name) — \(category)",
                spendLimit: Int((amountDollars * 100).rounded())
            )

            generatedCard = card
            didSucceed = true
            // Hand the card + recipient name back to the dashboard
            onCardCreated?(card, child.name)
            dismiss()
        } catch let error as CardDropAPIError {
            generationError = error.errorDescription ?? "Card creation failed."
        } catch {
            generationError = error.localizedDescription
        }
    }

    private var backgroundGradient: LinearGradient {
        LinearGradient(
            colors: [
                Color(red: 0.94, green: 0.95, blue: 1.00),
                Color(red: 0.99, green: 0.94, blue: 0.99),
                Color(red: 0.96, green: 0.99, blue: 0.95)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

// MARK: - Child picker

struct ChildPickerSection: View {
    let children: [ChildProfile]
    @Binding var selectedID: UUID?

    var body: some View {
        Picker(selection: $selectedID) {
            ForEach(children) { child in
                HStack(spacing: 10) {
                    ZStack {
                        Circle().fill(child.avatarColor)
                        Image(systemName: child.avatarSymbol)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white)
                    }
                    .frame(width: 24, height: 24)
                    Text(child.name)
                }
                .tag(Optional(child.id))
            }
        } label: {
            Label {
                Text("Child")
                    .font(.system(size: 15, weight: .semibold))
            } icon: {
                Image(systemName: "person.crop.circle")
                    .foregroundStyle(.indigo)
            }
        }
        .pickerStyle(.menu)
    }
}

// MARK: - Spend limit

struct SpendLimitSection: View {
    @Binding var amountText: String
    let quickPicks: [Double]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Text("$")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(.secondary)
                    .frame(width: 24, alignment: .leading)

                TextField("0.00", text: $amountText)
                    .keyboardType(.decimalPad)
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .submitLabel(.done)
            }
            .padding(.vertical, 6)

            HStack(spacing: 10) {
                ForEach(quickPicks, id: \.self) { amount in
                    QuickPickChip(
                        amount: amount,
                        amountText: $amountText
                    )
                }
            }
        }
        .padding(.vertical, 4)
    }
}

struct QuickPickChip: View {
    let amount: Double
    @Binding var amountText: String

    private var label: String { "$\(Int(amount))" }

    private var isActive: Bool {
        guard let current = Double(amountText) else { return false }
        return abs(current - amount) < 0.01
    }

    var body: some View {
        Button {
            amountText = String(format: "%.0f", amount)
        } label: {
            Text(label)
                .font(.system(size: 14, weight: .semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(
                    Capsule(style: .continuous)
                        .fill(isActive
                              ? AnyShapeStyle(LinearGradient(
                                  colors: [Color.indigo, Color.purple],
                                  startPoint: .leading,
                                  endPoint: .trailing))
                              : AnyShapeStyle(.ultraThinMaterial))
                )
                .overlay(
                    Capsule(style: .continuous)
                        .stroke(isActive ? Color.clear : Color.primary.opacity(0.08),
                                lineWidth: 1)
                )
                .foregroundStyle(isActive ? Color.white : Color.primary)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Expiration rules

struct ExpirationRulesSection: View {
    @Binding var expiresAfterFirstUse: Bool
    @Binding var timeLimit: TimeLimit

    var body: some View {
        Toggle(isOn: $expiresAfterFirstUse) {
            Label {
                Text("Expires After First Use")
                    .font(.system(size: 15, weight: .semibold))
            } icon: {
                Image(systemName: "1.circle.fill")
                    .foregroundStyle(.indigo)
            }
        }

        Picker(selection: $timeLimit) {
            ForEach(TimeLimit.allCases) { option in
                Label(option.rawValue, systemImage: option.icon)
                    .tag(option)
            }
        } label: {
            Label {
                Text("Time Limit")
                    .font(.system(size: 15, weight: .semibold))
            } icon: {
                Image(systemName: "clock.fill")
                    .foregroundStyle(.orange)
            }
        }
        .pickerStyle(.menu)
        .disabled(expiresAfterFirstUse)
        .opacity(expiresAfterFirstUse ? 0.45 : 1)
    }
}

// MARK: - Merchant guardrails

struct MerchantGuardrailsSection: View {
    @Binding var flags: Set<MerchantCategory>

    var body: some View {
        ForEach(MerchantCategory.allCases) { category in
            MerchantToggleRow(
                category: category,
                isOn: Binding(
                    get: { flags.contains(category) },
                    set: { isOn in
                        if isOn { flags.insert(category) }
                        else    { flags.remove(category) }
                    }
                )
            )
        }
    }
}

struct MerchantToggleRow: View {
    let category: MerchantCategory
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [category.tint, category.tint.opacity(0.65)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                    Image(systemName: category.icon)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white)
                }
                .frame(width: 30, height: 30)

                Text(category.rawValue)
                    .font(.system(size: 15, weight: .semibold))
            }
        }
        .tint(category.tint)
    }
}

// MARK: - Generate button

struct GenerateButton: View {
    let isEnabled: Bool
    let isLoading: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if isLoading {
                    ProgressView()
                        .tint(.white)
                } else {
                    Image(systemName: "sparkles")
                        .font(.system(size: 16, weight: .bold))
                }
                Text(isLoading ? "Generating Card…" : "Generate Allowance Card")
                    .font(.system(size: 16, weight: .bold))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(
                Capsule(style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: isEnabled
                                ? [Color.indigo, Color.purple]
                                : [Color.gray.opacity(0.5), Color.gray.opacity(0.4)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
            )
            .foregroundStyle(.white)
            .shadow(color: isEnabled ? .indigo.opacity(0.45) : .clear,
                    radius: 14, x: 0, y: 8)
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled || isLoading)
        .animation(.easeInOut(duration: 0.2), value: isEnabled)
    }
}

// MARK: - Preview

#Preview {
    GrantAllowanceFormView(onCardCreated: nil)
}
