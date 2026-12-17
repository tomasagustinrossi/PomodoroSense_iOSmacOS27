//
//  CreditsView.swift
//  PomodoroSense
//
//  Created by Tomas Rossi on 10/11/2026.
//


import SwiftUI

struct CreditsView: View {
    var onBack: () -> Void
    
    private let workBackground = Color(red: 0.11, green: 0.12, blue: 0.13)
    private let workAccent = Color(red: 0.95, green: 0.77, blue: 0.62)
    private let textDimmed = Color(red: 0.95, green: 0.77, blue: 0.62).opacity(0.4)
    
    @State private var appeared = false
    
    var body: some View {
        ZStack {
            workBackground.ignoresSafeArea()
            
            // Botón de volver
            VStack {
                HStack {
                    Button(action: onBack) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(textDimmed)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    Spacer()
                }
                .padding(.horizontal, 20)
                .padding(.top, 20)
                Spacer()
            }
            
            // Contenido central
            VStack(spacing: 0) {
                Spacer()
                
                VStack(spacing: 6) {
                    Text("MADE BY")
                        .font(.system(size: 10, weight: .heavy))
                        .tracking(5)
                        .foregroundColor(textDimmed.opacity(0.5))
                        .opacity(appeared ? 1 : 0)
                        .offset(y: appeared ? 0 : 10)
                    
                    Text("tomiirossi")
                        .font(.custom("Snell Roundhand", size: 54))
                        .foregroundColor(workAccent)
                        .shadow(color: workAccent.opacity(0.4), radius: 20)
                        .opacity(appeared ? 1 : 0)
                        .offset(y: appeared ? 0 : 10)
                }
                
                Spacer()
                
                // Botones inferiores (muy minimalistas)
                HStack(spacing: 50) {
                    creditsButton(icon: "link", label: "GITHUB") {
                        openURL("https://github.com/tomasagustinrossi")
                    }
                    
                    creditsButton(icon: "heart", label: "DONATE") {
                        openURL("https://buymeacoffee.com/tomasagustinrossi")
                    }
                }
                .padding(.bottom, 60)
                .opacity(appeared ? 1 : 0)
            }
        }
        .onAppear {
            withAnimation(.spring(response: 0.8, dampingFraction: 0.85).delay(0.15)) {
                appeared = true
            }
        }
        .contentShape(Rectangle()) // Asegura que el gesto funcione en toda la vista
        .gesture(
            DragGesture()
                .onEnded { value in
                    #if os(macOS)
                    // En Mac: arrastrar hacia la izquierda para volver
                    if value.translation.width < -40 && abs(value.translation.width) > abs(value.translation.height) {
                        onBack()
                    }
                    #else
                    // En iOS: arrastrar hacia la derecha para volver (como el botón "atrás")
                    if value.translation.width > 40 && abs(value.translation.width) > abs(value.translation.height) {
                        onBack()
                    }
                    #endif
                }
        )
        #if os(macOS)
        .scrollWheelNavigation(
            isEnabled: true,
            onBack: { onBack() }, // Swipe en trackpad hacia la izquierda
            onForward: nil
        )
        #endif
    }
    
    private func creditsButton(icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 22, weight: .ultraLight))
                    .foregroundColor(textDimmed)
                
                Text(label)
                    .font(.system(size: 9, weight: .bold))
                    .tracking(2)
                    .foregroundColor(textDimmed.opacity(0.6))
            }
            .frame(width: 80, height: 70)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
    
    private func openURL(_ string: String) {
        guard let url = URL(string: string) else { return }
        #if os(macOS)
        NSWorkspace.shared.open(url)
        #else
        UIApplication.shared.open(url)
        #endif
    }
}
