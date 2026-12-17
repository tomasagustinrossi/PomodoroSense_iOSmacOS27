//
//  PomodoroSessionRecord.swift
//  PomodoroSense
//

import Foundation

// MARK: - Registro de una sesión de foco completada
nonisolated struct PomodoroSessionRecord: Codable, Identifiable, Hashable {

    // MARK: - Identidad

    let id: UUID
    var ownerDeviceId: UUID
    
    /// Sentinela para records legacy (JSON pre-sync). Determinístico.
    /// Da determinismo a `Hashable`/`Equatable` de records viejos.
    nonisolated static let legacyOwnerId = UUID(
        uuidString: "00000000-0000-0000-0000-000000000000"
    )!

    // MARK: - Tiempo

    /// Día al que pertenece el record. Es `var` para permitir que
    /// `SessionStore.reassignPresetToDate(_:to:)` mueva toda la corrida
    /// al día del cierre (cruce de medianoche).
    var dayStart: Date
    /// Duración del break del preset (en minutos). `nil` en records viejos.
    var breakMinutes: Int?
    /// Momento exacto en que se creó el record. Nunca se muta.
    let timestamp: Date

    // MARK: - Contenido de la sesión

    let presetName: String
    let focusMinutes: Int
    let sessionNumber: Int
    let totalSessions: Int
    var wasSkipped: Bool
    var wasInterrupted: Bool

    /// Calidad calculada al momento de crear el record (0–5).
    /// Si es `nil` (record viejo), se calcula on-the-fly con
    /// `SessionQuality.from(minutes:)` al leer.
    var quality: Int?

    // MARK: - Corrida del preset

    /// UUID de la corrida del preset. Todos los records creados durante
    /// el mismo preset (focus 1..N) comparten este ID. Se usa para:
    ///   - Agrupar records al momento de acreditar chips (solo al cierre).
    ///   - Invalidar toda la corrida si hubo un skip.
    ///   - Reasignar el `dayStart` de la corrida al día del cierre.
    /// `nil` en records viejos o creados fuera de un preset.
    var presetRunId: UUID?

    /// Si la corrida del preset fue invalidada (skip o STOP a mitad), todos
    /// sus records quedan marcados para no acreditar chips ni contar para
    /// el calendario. Se setea en masa vía `SessionStore.markPresetInvalidated`.
    var presetInvalidated: Bool

    /// IDs de los devices con los que este record fue compartido durante
    /// una sesión en mirror.
    ///
    /// Reglas:
    /// - Sin mirror activo: `[]`.
    /// - Master en mirror: `[mirrorPeerId]` (yo soy el dueño, se lo mandé al mirror).
    /// - Slave en mirror: `[myPeerId]` (el master me lo mandó, somos co-dueños).
    /// - Snapshot puro (recibido al conectar sin ser de una sesión compartida): `[]`.
    ///
    /// Se usa para purgar records remotos puros al desconectar sin perder
    /// los compartidos legítimos.
    var mirroredToDeviceIds: Set<UUID>

    // MARK: - CodingKeys

    enum CodingKeys: String, CodingKey {
        case id, ownerDeviceId, dayStart, timestamp, presetName
        case focusMinutes, sessionNumber, totalSessions
        case wasSkipped, wasInterrupted
        case quality
        case mirroredToDeviceIds
        case presetRunId, presetInvalidated
        case breakMinutes
    }

    // MARK: - Init desde decoder (tolerante)

    /// Decoder tolerante: si un record viejo no tiene `ownerDeviceId`,
    /// `wasSkipped`, `wasInterrupted`, `quality`, `mirroredToDeviceIds`,
    /// `presetRunId`, `presetInvalidated` o `breakMinutes`, se les asigna
    /// un default.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id             = try c.decode(UUID.self,   forKey: .id)
        ownerDeviceId = try c.decodeIfPresent(UUID.self, forKey: .ownerDeviceId)
                         ?? Self.legacyOwnerId
        dayStart       = try c.decode(Date.self,   forKey: .dayStart)
        timestamp      = try c.decode(Date.self,   forKey: .timestamp)
        presetName     = try c.decode(String.self, forKey: .presetName)
        focusMinutes   = try c.decode(Int.self,    forKey: .focusMinutes)
        sessionNumber  = try c.decode(Int.self,    forKey: .sessionNumber)
        totalSessions  = try c.decode(Int.self,    forKey: .totalSessions)
        wasSkipped     = try c.decodeIfPresent(Bool.self, forKey: .wasSkipped) ?? false
        wasInterrupted = try c.decodeIfPresent(Bool.self, forKey: .wasInterrupted) ?? false
        quality        = try c.decodeIfPresent(Int.self,  forKey: .quality)
        mirroredToDeviceIds = try c.decodeIfPresent(Set<UUID>.self, forKey: .mirroredToDeviceIds) ?? []
        presetRunId    = try c.decodeIfPresent(UUID.self, forKey: .presetRunId)
        presetInvalidated = try c.decodeIfPresent(Bool.self, forKey: .presetInvalidated) ?? false
        breakMinutes   = try c.decodeIfPresent(Int.self, forKey: .breakMinutes)
    }

    // MARK: - Init designado

    init(
        id: UUID,
        ownerDeviceId: UUID,
        dayStart: Date,
        timestamp: Date,
        presetName: String,
        focusMinutes: Int,
        sessionNumber: Int,
        totalSessions: Int,
        wasSkipped: Bool = false,
        wasInterrupted: Bool = false,
        quality: Int? = nil,
        mirroredToDeviceIds: Set<UUID> = [],
        presetRunId: UUID? = nil,
        presetInvalidated: Bool = false,
        breakMinutes: Int? = nil
    ) {
        self.id = id
        self.ownerDeviceId = ownerDeviceId
        self.dayStart = dayStart
        self.timestamp = timestamp
        self.presetName = presetName
        self.focusMinutes = focusMinutes
        self.sessionNumber = sessionNumber
        self.totalSessions = totalSessions
        self.wasSkipped = wasSkipped
        self.wasInterrupted = wasInterrupted
        self.quality = quality
        self.mirroredToDeviceIds = mirroredToDeviceIds
        self.presetRunId = presetRunId
        self.presetInvalidated = presetInvalidated
        self.breakMinutes = breakMinutes
    }

    // MARK: - Cómputos

    /// ¿Da chips? Ni salteadas, ni interrumpidas, ni corridas invalidadas.
    var qualifiesForChips: Bool {
        !wasSkipped && !wasInterrupted && !presetInvalidated
    }

    /// Calidad efectiva del record.
    /// Si el `quality` persistido es `nil` (record viejo), lo calculamos
    /// on-the-fly a partir de los minutos. Si ya está seteado, lo devolvemos.
    var effectiveQuality: Int {
        quality ?? SessionQuality.from(minutes: focusMinutes)
    }
}

// MARK: - Perfil de usuario (invisible, para futuro)
struct UserProfile: Codable, Hashable {
    let id: UUID
    var displayName: String?
    var joinedAt: Date
    var trophiesOwned: [String]

    static func makeDefault() -> UserProfile {
        UserProfile(id: UUID(),
                    displayName: nil,
                    joinedAt: Date(),
                    trophiesOwned: [])
    }
}

// MARK: - Cálculo de puntos estilo casino
//
// Sistema en tres capas:
//   1. Chips base por sesión  → curva de hockey según duración.
//   2. Decay del día           → las primeras 4 valen 100%; luego -10% por sesión.
//   3. Multiplicador de racha  → eje central. Cap 10x.
enum ScoreCalculator {

    // MARK: Configuración
    // ⚠️ Todos los parámetros viven en `ScoreBalance.swift`.
    // No editar valores acá; editar en ScoreBalance.
    static var maxSessionMinutes: Int    { ScoreBalance.maxSessionMinutes }
    static var minChipMinutes: Int       { ScoreBalance.minChipMinutes }

    // MARK: Curva por sesión
    /// 30→2 · 35→3 · 40→4 · 45→7 · 50→10 · 55→15 · 60→20
    /// Los parámetros están en `ScoreBalance.swift`.
    static func sessionChips(forMinutes minutes: Int) -> Int {
        let m = min(max(minutes, 0), maxSessionMinutes)
        guard m >= minChipMinutes else { return 0 }
        let t = Double(m - minChipMinutes) / Double(maxSessionMinutes - minChipMinutes)
        return ScoreBalance.chipCurveBase + Int((t * t * Double(ScoreBalance.chipCurveQuadratic)).rounded())
    }

    /// Chips base por duración, ya con el bonus de calidad aplicado.
    /// Ej: 60 min (base 20) * calidad 5 (1.10) = 22 chips.
    /// Ej: 60 min (base 20) * calidad 2 (1.02) = 20 chips (redondeo).
    static func sessionChipsWithQuality(forMinutes minutes: Int, quality: Int) -> Int {
        let base = Double(sessionChips(forMinutes: minutes))
        let mult = SessionQuality.chipMultiplier(for: quality)
        return Int((base * mult).rounded())
    }

    // MARK: Decay del día


    // MARK: Reward por sesión
    
    // MARK: Etiquetas (solo display)
    static func comboLabel(sessionsToday: Int, totalInPreset: Int) -> String {
        if sessionsToday <= 0 { return "" }
        if totalInPreset > 0 && sessionsToday >= totalInPreset { return "JACKPOT" }
        if sessionsToday >= 3 { return "HOT STREAK" }
        if sessionsToday == 2 { return "COMBO x2" }
        return "WARM UP"
    }
}

extension ScoreCalculator {

    // MARK: - Ganancias por tier

    /// Calcula cuánto gana el usuario en cada tier con una sesión.
    /// Devuelve un diccionario `[CurrencyTier: Int]`.
    ///
    /// Reglas:
    /// - **Bronze**: siempre otorga. Cap natural en el multiplicador de racha día 26.
    /// - **Silver**: sólo si está desbloqueado. Crece con la racha *por encima* del día 26.
    /// - **Gold**: sólo si está desbloqueado. Placeholder 1x hasta definir balanceo final.
    static func tierEarnings(
        for record: PomodoroSessionRecord,
        streakDays: Int,
        wallet: CurrencyWallet
    ) -> [CurrencyTier: Int] {
        let base = Double(
            sessionChipsWithQuality(
                forMinutes: record.focusMinutes,
                quality: record.effectiveQuality
            )
        )
        guard base > 0 else { return [:] }

        var earnings: [CurrencyTier: Int] = [:]

        // Bronze (siempre acredita, tope natural en 1000)
        let bronzeMult = bronzeMultiplier(streakDays: streakDays)
        earnings[.bronze] = Int((base * bronzeMult).rounded())

        // Silver (solo desbloqueado, más difícil)
        if wallet.isUnlocked(.silver) {
            let silverMult = silverMultiplier(streakDays: streakDays)
            let silverRaw = base * silverMult / CurrencyTier.silver.difficultyMultiplier
            let amount = Int(silverRaw.rounded())
            if amount > 0 { earnings[.silver] = amount }
        }

        // GOLD (La mecánica secreta)
        if wallet.isUnlocked(.gold) {
            // Solo se gana oro si la sesión es INTENSA (90+ minutos).
            if record.focusMinutes >= 90 {
                let goldAmount = record.focusMinutes / 90
                earnings[.gold] = goldAmount
            }
        }

        return earnings
    }

    // MARK: - Curvas por tier (ajustables)

    /// Multiplicador de racha para Bronze.
    /// Actual: `pow(1.1, days-1)` con cap 10x en día 26.
    static func bronzeMultiplier(streakDays: Int) -> Double {
        guard streakDays > 0 else { return 1.0 }
        return min(
            pow(ScoreBalance.streakBaseMultiplier, Double(streakDays - 1)),
            ScoreBalance.bronzeStreakCap
        )
    }

    /// Multiplicador de racha para Silver.
    /// Solo se activa a partir del día de unlock. Curva pensada para ~2 meses
    /// de racha mantenida hasta tocar el softCap.
    /// Los parámetros viven en `ScoreBalance.swift`.
    static func silverMultiplier(streakDays: Int) -> Double {
        guard streakDays >= ScoreBalance.silverUnlockDay else { return 0 }
        let daysInSilver = Double(streakDays - ScoreBalance.silverUnlockDay + 1)
        return min(daysInSilver / ScoreBalance.silverCurveDivisor,
                   ScoreBalance.silverMultiplierCap)
    }

    /// Multiplicador de racha para Gold.
    /// Placeholder constante (1x) hasta definir balanceo final. El gating por
    /// desbloqueo se hace en `tierEarnings` vía `wallet.isUnlocked(.gold)`.
    /// El valor vive en `ScoreBalance.swift`.
    static func goldMultiplier(streakDays: Int) -> Double {
        return ScoreBalance.goldMultiplier
    }
}
