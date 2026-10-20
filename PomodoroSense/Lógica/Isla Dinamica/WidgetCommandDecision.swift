//
//  WidgetCommandDecision.swift
//  PomodoroSense
//
//  Created by Tomas Rossi on 20/10/2026.
//


//
//  WidgetCommandDecision.swift
//  PomodoroSense
//
//  Lógica pura para decidir qué acción tomar ante un comando del widget/isla.
//  Fuera de TimerViewModel para poder testearla sin crear un VM real.
//

import Foundation

enum WidgetCommandDecision {

    // MARK: - Pausa / reanuda en TimerViewModel

    /// `userPauseTimer()` actúa solo si el timer está corriendo, no es Mirror
    /// y el preset no terminó (popup de reward abierto).
    /// Es idempotente: pausar dos veces no hace nada.
    static func shouldPause(
        isRunning: Bool,
        isMirror: Bool,
        isPresetFinished: Bool
    ) -> Bool {
        !isMirror && isRunning && !isPresetFinished
    }

    /// `userResumeTimer()` actúa solo si el timer está pausado **con una sesión
    /// activa** (no idle), no es Mirror y el preset no terminó.
    /// Es idempotente: reanudar dos veces no hace nada.
    static func shouldResume(
        isRunning: Bool,
        isActive: Bool,
        isMirror: Bool,
        isPresetFinished: Bool
    ) -> Bool {
        !isMirror && !isRunning && isActive && !isPresetFinished
    }

    // MARK: - Intención desde la isla

    /// La isla mira su propio estado y decide qué comando mandar.
    /// - `wasRunning == true`: la isla dice "estoy corriendo" → si el user toca, quiere pausar.
    /// - `wasRunning == false`: la isla dice "estoy pausada" → si el user toca, quiere reanudar.
    /// - `wasRunning == nil`: no hay Live Activity → fallback al toggle clásico.
    static func commandFor(wasRunning: Bool?) -> WidgetCommand {
        guard let wasRunning else { return .toggle }
        return wasRunning ? .pause : .resume
    }
}