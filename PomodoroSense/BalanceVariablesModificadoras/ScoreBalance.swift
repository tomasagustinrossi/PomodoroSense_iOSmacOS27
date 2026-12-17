//
//  ScoreBalance.swift
//  PomodoroSense
//
//  Created by Tomas Rossi on 12/10/2026.
//


//
//  ScoreBalance.swift
//  PomodoroSense
//
//  ⚠️ SOLO consumir desde: ScoreCalculator, SessionStore.
//     La UI NUNCA accede directo — siempre vía los servicios.
//
//  Aquí viven los parámetros del sistema de scoring y recompensas
//  por sesión. Cambiar un valor acá recalibra toda la economía.
//

// TODO (B10): decay y lucky NO fueron encontrados en los flujos de crédito
// reales de los archivos revisados:
//   · SessionStore.creditSession → ScoreCalculator.tierEarnings
//     (multiplicador por tier, sin decay ni lucky).
//   · La UI (PomodoroStatsView, SavedPresetsView, widgets) lee
//     wallet.bronze/silver/gold, no totalChips.
// Pendiente confirmar con grep completo antes de borrar:
//   rewards, dailyScore, dayDecay, isLucky, totalChips, score(on:).
// Decidir: (a) borrar como dead code, o (b) conectar decay y lucky a
// creditSession (requiere firma batch por día completo).

import Foundation

nonisolated enum ScoreBalance {

    // MARK: - Duración

    /// Duración máxima reconocida de una sesión de foco.
    /// Sesiones más largas se clampan.
    /// Ej: 90 min de foco → se cuenta como 60 para el cálculo base.
    static let maxSessionMinutes = 60

    /// Duración mínima para ganar chips (sin bonus, sin consolación).
    /// Ej: 25 min → 0 chips. 30 min → 2 chips.
    static let minChipMinutes = 30

    // MARK: - Decay diario


    // MARK: - Racha

    /// Base del multiplicador de racha diaria.
    /// Ej: base 1.1 → día 1 = 1.0x, día 2 = 1.1x, día 3 = 1.21x...
    static let streakBaseMultiplier = 1.1

    // MARK: - Lucky

    // MARK: - Curva de chips por sesión

    /// Base de la curva (chips en la duración mínima).
    /// Ej: 2 → sesión de 30 min da 2 chips.
    static let chipCurveBase = 2

    /// Factor cuadrático de la curva (crecimiento hacia duración máxima).
    /// Ej: 18 → sesión de 60 min da 20 chips (2 + 18).
    static let chipCurveQuadratic = 18

    // MARK: - Multiplicadores por tier

    /// Multiplicador de racha para bronze (curva principal).
    /// Ej: día 1 → 1.0x, día 10 → 2.36x, día 26+ → 10x (cap).
    static let bronzeStreakCap = 10.0

    /// Día del unlock de silver (a partir de este día, silver acredita).
    /// Ej: 26 → con streak 26+, silver empieza a dar chips.
    static let silverUnlockDay = 26

    /// Divisor del multiplicador de silver.
    /// Días en silver / divisor = multiplicador. Más chico = más rápido.
    /// Ej: 12 → al día 12 en silver, multiplier = 1.0.
    static let silverCurveDivisor = 12.0

    /// Cap del multiplicador de silver.
    /// Ej: 5.0 → aunque tengas 500 días de racha, silver da máx 5x.
    static let silverMultiplierCap = 5.0

    /// Multiplicador de gold (placeholder hasta definir balanceo).
    /// Ej: 1.0 → gold acredita a la velocidad de silver / 50.
    static let goldMultiplier = 1.0
}
