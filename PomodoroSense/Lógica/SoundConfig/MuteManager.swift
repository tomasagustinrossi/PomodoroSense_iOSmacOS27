//
//  MuteManager.swift
//  PomodoroSense
//
//  Created by Tomas Rossi on 17/11/2026.
//


import Foundation
import SwiftUI
import Combine

/// Fuente única de verdad del estado de mute.
/// Persiste en UserDefaults y aplica los cambios a AudioManager.
@MainActor
final class MuteManager: ObservableObject {
    static let shared = MuteManager()
    
    @Published private(set) var isMuted: Bool
    
    private let muteKey = "app.isMuted"
    
    private init() {
        self.isMuted = UserDefaults.standard.bool(forKey: muteKey)
    }
    
    func toggle() {
        setMuted(!isMuted)
    }
    
    func setMuted(_ muted: Bool) {
        guard isMuted != muted else { return }
        isMuted = muted
        UserDefaults.standard.set(muted, forKey: muteKey)
        AudioManager.shared.applyMute(muted)
    }
}

// MARK: - Botón reutilizable

struct MuteButtonView: View {
    @ObservedObject private var muteManager = MuteManager.shared
    
    var activeColor: Color
    var mutedColor: Color = Color.gray.opacity(0.35)
    var size: CGFloat = 16
    var frameSize: CGFloat = 44
    
    var body: some View {
        Button {
            Haptics.impact(.light, intensity: 0.6)
            muteManager.toggle()
        } label: {
            Image(systemName: muteManager.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                .font(.system(size: size, weight: .bold))
                .foregroundColor(muteManager.isMuted ? mutedColor : activeColor)
                .contentTransition(.symbolEffect(.replace))
                .frame(width: frameSize, height: frameSize)
                .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
        .accessibilityLabel(muteManager.isMuted ? "Unmute" : "Mute")
        .help(muteManager.isMuted ? "Unmute" : "Mute")
        .animation(.easeInOut(duration: 0.2), value: muteManager.isMuted)
    }
}
