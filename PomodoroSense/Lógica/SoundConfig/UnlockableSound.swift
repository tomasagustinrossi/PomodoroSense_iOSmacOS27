import Foundation

/// Define un sonido que se desbloquea mediante un tier.
struct UnlockableSound: Identifiable, Hashable {
    let id: Int              // ID único (ej. 100, 101, 102) para no chocar con el enum
    let name: String
    let fileName: String
    let requiredTier: CurrencyTier
    
    /// Verifica si el archivo existe realmente en el bundle.
    var fileExists: Bool {
        let exts = ["m4a", "mp3", "wav"]
        return exts.contains { Bundle.main.url(forResource: fileName, withExtension: $0) != nil }
    }
}

enum SoundPolicy {
    /// Límite de canciones por tier. Si quieres permitir 2, cámbialo a 2.
    static let maxSongsPerTier = 1
}

enum UnlockableSoundCatalog {
    /// Lista de canciones nuevas. Aquí agregas las que quieras.
    static let all: [UnlockableSound] = [
        UnlockableSound(id: 100, name: "BRONZE THEME", fileName: "tier_bronze_theme", requiredTier: .bronze),
        UnlockableSound(id: 101, name: "SILVER THEME", fileName: "tier_silver_theme", requiredTier: .silver),
        UnlockableSound(id: 102, name: "GOLD THEME",   fileName: "tier_gold_theme",   requiredTier: .gold)
    ]
    
    /// Devuelve las canciones válidas aplicando la política de límite y verificando que el archivo exista.
    static func validated(for wallet: CurrencyWallet) -> [UnlockableSound] {
        var countPerTier: [CurrencyTier: Int] = [:]
        
        return all.filter { sound in
            // 1. Ocultar si el archivo no está en el bundle
            guard sound.fileExists else { return false }
            
            // 2. Validar el límite por tier (ej. max 1)
            let n = countPerTier[sound.requiredTier, default: 0]
            guard n < SoundPolicy.maxSongsPerTier else {
                print("⚠️ Tier \(sound.requiredTier) ya tiene el máximo de canciones permitidas. Se ignora '\(sound.name)'.")
                return false
            }
            countPerTier[sound.requiredTier] = n + 1
            
            // 3. Verificar si el usuario lo tiene desbloqueado
            return wallet.isUnlocked(sound.requiredTier)
        }
    }
}