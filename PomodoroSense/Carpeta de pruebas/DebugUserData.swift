//
//  DebugUserData.swift
//  PomodoroSense
//
//  Created by Tomas Rossi on 19/10/2026.
//


//
//  DebugUserData.swift
//  PomodoroSense
//
//  ⚠️ SOLO DEBUG. Este archivo existe para inyectar datos de prueba
//  sin tocar el código de producción ni la lógica real.
//
//  Flujo de trabajo:
//    1. Editás los valores de acá.
//    2. Compilás y corrés.
//    3. `SessionStore.load()` aplica estas overrides EN MEMORIA
//       (no se persisten a disco: cada launch vuelve al estado de acá).
//
//  Para "ver como usuario nuevo": poné debugOverrideActive = false.
//  Para "ver como usuario con plata": seteá bronze/silver/gold.
//

#if DEBUG
import Foundation

enum DebugUserData {

    /// Flag manual. `false` → se usan los datos reales persistidos en la app.
    static let debugOverrideActive: Bool = true
    
    /// Detecta si se están ejecutando tests unitarios para no alterar el entorno de pruebas.
    static var isRunningTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil || NSClassFromString("XCTestCase") != nil
    }

    /// Master switch. `false` → se usan los datos reales persistidos.
    static var isEnabled: Bool {
        guard !isRunningTests else { return false }
        return debugOverrideActive
    }

    // MARK: - Wallet

    /// nil = no toca el valor persistido.
    static let bronze: Int? = 1000
    static let silver: Int? = 500
    static let gold:   Int? = 500

    /// Tiers desbloqueados. nil = no toca.
    static let unlockedTiers: Set<CurrencyTier>? = [.bronze, .silver, .gold]
    
    /// ⚠️ NUEVO: Si es true, borra TODOS los datos guardados en UserDefaults
    /// (wallet, records, objetivos, items comprados, sesión en curso) antes de
    /// inyectar los datos de acá. Hace que cada "Play" en Xcode sea un lienzo en blanco.
    static let resetOnLaunch: Bool = true


    /// Fuerza el flag que hace visible la tienda.
    /// nil → se deriva: true si bronze+silver+gold > 0.
    static let hasEverReceivedCurrency: Bool? = nil

    // MARK: - Tienda

    /// IDs de items comprados.
    /// nil = no toca. `[]` = ningún item.
    static let purchasedItemIds: Set<String>? = [] // Ej. "bronze.bolt", "silver.eye"

    /// Atajo: si true, compra TODOS los items del catálogo (ignora purchasedItemIds).
    static let purchaseAllItems: Bool = false

    // MARK: - Records de sesiones

    /// Si true, borra los records existentes e inyecta sesiones de prueba.
    static let injectRecords: Bool = true

    /// Días hacia atrás a cubrir.
    static let recordsDaysBack: Int = 30

    /// Sesiones completadas por día (focus 30 min cada una).
    static let sessionsPerDay: Int = 2
    static var recordsPerDay: Int { sessionsPerDay }
    static let recordFocusMinutes: Int = 30

    /// Calidad promedio asignada a los records (1 a 5).
    static let averageQuality: Int = 2

    /// Probabilidad (0.0 a 1.0) de que un día tenga sesiones.
    /// 1.0 = racha perfecta todos los días. 0.8 = algún gap.
    static let dayActivityProbability: Double = 0.85

    // MARK: - Objetivos diarios

    /// Si true, genera objetivos para los días con sesiones.
    static let injectDailyGoals: Bool = true

    /// Target de minutos diarios (ej. 60 = 2 sesiones de 30).
    static let dailyGoalTargetMinutes: Int = 60

    // MARK: - Reportes mensuales

    /// Si true, compacta records viejos en un MonthlyReport simulado.
    static let injectMonthlyReports: Bool = false
}
#endif
