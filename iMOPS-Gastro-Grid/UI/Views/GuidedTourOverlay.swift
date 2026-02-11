//
//  GuidedTourOverlay.swift
//  iMOPS-Gastro-Grid
//
//  Phase E: Guided Tour durch die HACCP-Funktionen.
//  Schritt-fuer-Schritt Einfuehrung fuer neue Nutzer.
//
//  Ablauf:
//  1. Temperatur erfassen (CCP-01/CCP-02)
//  2. Reinigung dokumentieren (4-Augen-Prinzip)
//  3. Auftraege verwalten (Events + Jobs)
//  4. Audit & Integritaet pruefen
//  5. Export fuer Behoerden
//
//  Speichert Fortschritt in TheBrain: ^TOUR.STEP, ^TOUR.COMPLETED
//  Kann jederzeit aus Settings neu gestartet werden.
//

import SwiftUI

@available(iOS 17.0, *)
struct GuidedTourOverlay: View {
    @Binding var isVisible: Bool
    var onComplete: (() -> Void)?

    @State private var currentStep = 0
    @State private var pulse = false

    private let steps: [TourStep] = TourStep.allSteps

    var body: some View {
        if isVisible {
            ZStack {
                // Dimmed background
                Color.black.opacity(0.5)
                    .ignoresSafeArea()
                    .onTapGesture { } // Block taps through

                VStack(spacing: 0) {
                    // Progress bar
                    HStack(spacing: 4) {
                        ForEach(0..<steps.count, id: \.self) { i in
                            Capsule()
                                .fill(i <= currentStep ? Color(red: 0.30, green: 0.69, blue: 0.31) : Color.white.opacity(0.3))
                                .frame(height: 4)
                        }
                    }
                    .padding(.horizontal, 32)
                    .padding(.top, 20)
                    .padding(.bottom, 16)

                    // Step content
                    if currentStep < steps.count {
                        let step = steps[currentStep]

                        // Icon
                        ZStack {
                            Circle()
                                .fill(step.color.opacity(0.15))
                                .frame(width: 80, height: 80)
                                .scaleEffect(pulse ? 1.1 : 1.0)

                            Image(systemName: step.icon)
                                .font(.system(size: 32))
                                .foregroundStyle(step.color)
                        }
                        .animation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true), value: pulse)
                        .padding(.bottom, 16)

                        // Step number
                        Text("Schritt \(currentStep + 1) von \(steps.count)")
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.6))
                            .padding(.bottom, 4)

                        // Title
                        Text(step.title)
                            .font(.title3.bold())
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.center)
                            .padding(.bottom, 8)

                        // Description
                        Text(step.description)
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.8))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 32)
                            .padding(.bottom, 8)

                        // Tip
                        if let tip = step.tip {
                            HStack(spacing: 6) {
                                Image(systemName: "lightbulb.fill")
                                    .font(.caption)
                                    .foregroundStyle(.yellow)
                                Text(tip)
                                    .font(.caption)
                                    .foregroundStyle(.white.opacity(0.7))
                            }
                            .padding(.horizontal, 20)
                            .padding(.vertical, 8)
                            .background(Color.white.opacity(0.1))
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                            .padding(.bottom, 16)
                        }
                    }

                    Spacer()

                    // Navigation
                    HStack(spacing: 16) {
                        if currentStep > 0 {
                            Button {
                                withAnimation { currentStep -= 1 }
                            } label: {
                                HStack {
                                    Image(systemName: "chevron.left")
                                    Text("Zurueck")
                                }
                                .foregroundStyle(.white.opacity(0.8))
                            }
                        }

                        Spacer()

                        Button("Ueberspringen") {
                            completeTour()
                        }
                        .foregroundStyle(.white.opacity(0.5))
                        .font(.caption)

                        Spacer()

                        if currentStep < steps.count - 1 {
                            Button {
                                withAnimation { currentStep += 1 }
                            } label: {
                                HStack {
                                    Text("Weiter")
                                    Image(systemName: "chevron.right")
                                }
                                .foregroundStyle(.white)
                                .padding(.horizontal, 20)
                                .padding(.vertical, 10)
                                .background(Color(red: 0.30, green: 0.69, blue: 0.31))
                                .clipShape(Capsule())
                            }
                        } else {
                            Button {
                                completeTour()
                            } label: {
                                HStack {
                                    Text("Los geht's!")
                                    Image(systemName: "checkmark.circle.fill")
                                }
                                .foregroundStyle(.white)
                                .padding(.horizontal, 20)
                                .padding(.vertical, 10)
                                .background(Color(red: 0.30, green: 0.69, blue: 0.31))
                                .clipShape(Capsule())
                            }
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.bottom, 32)
                }
                .background(
                    RoundedRectangle(cornerRadius: 24)
                        .fill(.ultraThinMaterial)
                        .environment(\.colorScheme, .dark)
                )
                .padding(.horizontal, 20)
                .padding(.vertical, 60)
            }
            .onAppear {
                pulse = true
                // Load saved progress
                if let savedStep: String = TheBrain.shared.get("^TOUR.STEP"),
                   let step = Int(savedStep) {
                    currentStep = min(step, steps.count - 1)
                }
            }
            .onChange(of: currentStep) { _, newStep in
                TheBrain.shared.set("^TOUR.STEP", "\(newStep)", audit: false)
            }
        }
    }

    private func completeTour() {
        let brain = TheBrain.shared
        brain.set("^TOUR.COMPLETED", "true", audit: false)
        brain.kill("^TOUR.STEP", audit: false)

        brain.auditTrail?.log(
            action: "TOUR_COMPLETED",
            userId: brain.get("^NAV.ACTIVE_USER") ?? "SYSTEM",
            details: "Guided Tour abgeschlossen (Schritt \(currentStep + 1)/\(steps.count))",
            actorType: "user",
            objectType: "Tour",
            result: "OK"
        )

        withAnimation(.easeOut(duration: 0.3)) {
            isVisible = false
        }
        onComplete?()
    }
}

// MARK: - Tour Steps

struct TourStep {
    let title: String
    let description: String
    let icon: String
    let color: Color
    let tip: String?

    static let allSteps: [TourStep] = [
        TourStep(
            title: "Temperatur erfassen",
            description: "Kuehl- und Kerntemperaturen dokumentieren — das Herzsttueck von HACCP. iMOPS prueft automatisch ob die Grenzwerte eingehalten werden.",
            icon: "thermometer.medium",
            color: .blue,
            tip: "CCP-01: Kerntemperatur >= 72 C | CCP-02: Kuehlung <= 7 C"
        ),
        TourStep(
            title: "Reinigung dokumentieren",
            description: "Reinigung und Desinfektion mit 4-Augen-Prinzip: Eine Person fuehrt durch, eine zweite kontrolliert. SOP-Referenzen werden automatisch verlinkt.",
            icon: "sparkles",
            color: .cyan,
            tip: "Jede Reinigung wird im Audit-Trail unveraenderbar protokolliert."
        ),
        TourStep(
            title: "Auftraege verwalten",
            description: "Events anlegen, Auftraege zuweisen, Fortschritt tracken. Der Dispatcher verteilt, die Crew arbeitet ab.",
            icon: "list.clipboard",
            color: .orange,
            tip: "Tippe auf '+' um einen neuen Auftrag anzulegen."
        ),
        TourStep(
            title: "Audit & Integritaet",
            description: "iMOPS fuehrt eine lueckenlose Blockchain-Hash-Chain. Bei der Integritaetspruefung wird verifiziert, dass keine Daten manipuliert wurden.",
            icon: "checkmark.shield.fill",
            color: .green,
            tip: "Pruefer koennen den Seal-Hash auf jedem Export verifizieren."
        ),
        TourStep(
            title: "Export fuer Behoerden",
            description: "PDF, CSV oder JSON — alles versiegelt und ablagefaehig. Bei Kontrolle durch TUeV, DEKRA oder Veterinaeramt einfach den Tagesbericht exportieren.",
            icon: "doc.text.fill",
            color: .purple,
            tip: "Neu: PDF-Export speziell fuer Behoerden (Phase D)."
        ),
        TourStep(
            title: "Notfallplan",
            description: "iPad kaputt? Kein Problem. Drucke die Papier-Fallback-Formulare aus und fuehre die Dokumentation handschriftlich weiter. Nach Wiederherstellung ins System uebertragen.",
            icon: "exclamationmark.shield.fill",
            color: .red,
            tip: "Formulare jetzt ausdrucken und griffbereit halten!"
        ),
    ]
}
