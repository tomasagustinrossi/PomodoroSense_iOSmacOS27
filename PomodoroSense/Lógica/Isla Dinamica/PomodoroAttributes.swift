//
//  PomodoroAttributes.swift
//  PomodoroSense
//
//  Created by Tomas Rossi on 06/10/2026.
//

import Foundation
import SwiftUI
import OSLog

/// Payload del reward al terminar una sesión. Viaja dentro de `ContentState`
/// para que el widget lo muestre sin cálculos propios.
nonisolated struct SessionRewardPayload: Codable, Hashable {
    var chipsEarned: Int          // chips ganados por ESTA sesión
    var totalChipsToday: Int      // acumulado del día incluyendo esta
    var newStreak: Int            // racha resultante
    var isLucky: Bool             // si esta sesión fue "lucky"
    var isLastSession: Bool       // si fue la última del preset
    var isJackpot: Bool           // máxima recompensa alcanzada
    // ─── breakdown por tier ───
    var bronzeEarned: Int
    var silverEarned: Int
    var goldEarned: Int
    var newlyUnlockedTier: CurrencyTier?   // si esta sesión desbloqueó un tier nuevo

    var generatedAt: Date   // para auto-expirar el panel

    /// Total de currency ganada (todos los tiers).
    var totalEarned: Int { bronzeEarned + silverEarned + goldEarned }
}

#if os(iOS)
import ActivityKit


// Logger a file scope. `nonisolated` porque el struct es `nonisolated struct`
// y el proyecto puede tener default isolation a MainActor (Swift 6). El
// logger es thread-safe internamente (Logger de OSLog lo es), así que
// no necesita actor isolation.
private nonisolated let logEffective = Logger(
    subsystem: "com.tomiirossi.PomodoroSense",
    category: "Effective"
)

nonisolated struct PomodoroAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        var isBreak: Bool
        var currentSession: Int
        var totalSessions: Int
        /// Fases pre-programadas a partir del final de la fase actual. Si la app está
        /// suspendida, el widget las usa para avanzar solo al pasar `staleDate`.
        /// `nil` = no auto-transición (pausa, reward, free mode, o preset terminado).
        var scheduledPhases: [ScheduledPhase]? = nil
        var targetDate: Date
        var noiseId: Int
        var isRunning: Bool
        var pausedSeconds: Int?
        var reward: SessionRewardPayload?
        var isFreeMode: Bool = false
    }
    var presetName: String
}

public struct ScheduledPhase: Codable, Hashable, Sendable {
    public let isBreak: Bool
    public let sessionNumber: Int
    public let endDate: Date

    public init(isBreak: Bool, sessionNumber: Int, endDate: Date) {
        self.isBreak = isBreak
        self.sessionNumber = sessionNumber
        self.endDate = endDate
    }
}

extension PomodoroAttributes.ContentState {

    /// Devuelve el estado "real" en `now`. Si la app está suspendida y hay fases
    /// pre-programadas, avanza la fase usando `scheduledPhases`. Si la fase
    /// actual todavía no terminó, devuelve `self` sin tocar nada.
    ///
    /// - Importante: usar `effective()` desde el widget Y desde el intent
    ///   (`UpdatePomodoroRunningState`), porque ambos pueden ver un estado
    ///   desactualizado respecto del schedule.
    func effective(at now: Date = Date()) -> Self {
        let result = computeEffective(at: now)

        // Log con filtro permisivo: todo render desde 2s antes del boundary
        // en adelante, más cualquier transición. Cubre el caso "render tarde
        // que no avanzó" (deltaMs > 0 + advanced=false), que es exactamente
        // el bug que queremos detectar. Si resulta ruidoso con la primera
        // captura, se acota después.
        let deltaMs = Int((now.timeIntervalSince(targetDate)) * 1000)
        let didAdvance = result.targetDate != targetDate
        let phaseCount = scheduledPhases?.count ?? -1

        if isRunning && (deltaMs > -2000 || didAdvance) {
            logEffective.notice("eff run=\(isRunning, privacy: .public) phases=\(phaseCount, privacy: .public) target=\(targetDate.timeIntervalSince1970, privacy: .public) deltaMs=\(deltaMs, privacy: .public) advanced=\(didAdvance, privacy: .public) newPhase=\(result.isBreak ? "B" : "F", privacy: .public)\(result.currentSession, privacy: .public)")
        }
        return result
    }

    /// Lógica pura de `effective(at:)`, sin side effects ni logs.
    private func computeEffective(at now: Date) -> Self {
        // Sin schedule (pausa, reward, free mode) → estado original
        guard isRunning,
              !isFreeMode,
              reward == nil,
              let schedule = scheduledPhases,
              !schedule.isEmpty,
              now >= targetDate else {
            return self
        }

        var s = self
        for phase in schedule where now < phase.endDate {
            s.isBreak = phase.isBreak
            s.currentSession = phase.sessionNumber
            s.targetDate = phase.endDate
            return s
        }

        // Todas las fases terminaron (el preset completo)
        if let last = schedule.last {
            s.isBreak = last.isBreak
            s.currentSession = last.sessionNumber
            s.targetDate = last.endDate
        }
        return s
    }
}
#endif
