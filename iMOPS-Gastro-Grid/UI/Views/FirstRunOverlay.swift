//
//  FirstRunOverlay.swift
//  iMOPS-Gastro-Grid
//
//  Phase 6.5.1: First-Run Overlay
//  Pulsierender Hinweis beim ersten Start nach dem Setup.
//  Zeigt dem Nutzer, wo er seine erste Aktion machen kann.
//  Verschwindet nach Tap oder automatisch nach erster Aktion.
//

import SwiftUI

@available(iOS 17.0, *)
struct FirstRunOverlay: View {
    @Binding var isVisible: Bool

    @State private var pulse = false

    var body: some View {
        if isVisible {
            ZStack {
                // Dimmed background
                Color.black.opacity(0.4)
                    .ignoresSafeArea()
                    .onTapGesture { dismissOverlay() }

                // Hint Card
                VStack(spacing: 20) {
                    // Pulsing icon
                    ZStack {
                        Circle()
                            .fill(Color(red: 0.30, green: 0.69, blue: 0.31).opacity(0.2))
                            .frame(width: 100, height: 100)
                            .scaleEffect(pulse ? 1.2 : 1.0)

                        Circle()
                            .fill(Color(red: 0.30, green: 0.69, blue: 0.31).opacity(0.4))
                            .frame(width: 70, height: 70)
                            .scaleEffect(pulse ? 1.1 : 1.0)

                        Image(systemName: "hand.tap.fill")
                            .font(.system(size: 32))
                            .foregroundStyle(.white)
                    }
                    .animation(
                        .easeInOut(duration: 1.2).repeatForever(autoreverses: true),
                        value: pulse
                    )

                    Text("Willkommen bei iMOPS!")
                        .font(.title2.bold())

                    Text("Tippe auf den grünen + Button unten rechts,\num deine erste Temperatur zu erfassen\noder eine Reinigung einzutragen.")
                        .font(.subheadline)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.secondary)

                    Button("Verstanden") {
                        dismissOverlay()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Color(red: 0.30, green: 0.69, blue: 0.31))
                }
                .padding(32)
                .background(
                    RoundedRectangle(cornerRadius: 24)
                        .fill(.regularMaterial)
                )
                .padding(.horizontal, 32)
                .transition(.scale.combined(with: .opacity))
            }
            .onAppear {
                pulse = true
            }
        }
    }

    private func dismissOverlay() {
        withAnimation(.easeOut(duration: 0.3)) {
            isVisible = false
        }
    }
}
